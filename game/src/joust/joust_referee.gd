extends Node
## Árbitro da justa (ADR-17, ADR-27). A cada tick leva os pontos de cada lança para o espaço
## da outra moto e varre o movimento contra as zonas de acerto (HitZones): ONDE a ponta pegou
## decide o golpe (EncounterResolver.strike). Também cuida do choque entre as motos, do escudo,
## da quebra e da troca de lança nos escudeiros, da câmera lenta (só com o capacete na mira),
## do hit-stop e do fim. Fica por último na árvore para rodar depois das duas motos.

signal struck(attacker_is_player: bool, result: EncounterResolver.Result, world_point: Vector3)
signal collided(world_point: Vector3)
signal rearmed(is_player: bool, world_point: Vector3)
signal finished(player_won: bool)

const MAX_HEALTH := 100.0
const SLOW_MOTION_SCALE := 0.3
const HIT_STOP_SCALE := 0.03
const HIT_STOP_MS := 60
const END_SLOW_MS := 1600
const PREDICT_STEP := 0.05  ## s entre amostras da previsão do golpe
const RACK_X_MARGIN := 0.8  ## m do muro externo até o escudeiro

var rules: JoustRules
var player_bike: Node3D  ## bike.gd (sim, lance_state)
var player_input: Node  ## player_input.gd
var rival: Node3D  ## rival_bike.gd (sim, lance_state)

var player_rider := MAX_HEALTH
var player_machine := MAX_HEALTH
var rival_rider := MAX_HEALTH
var rival_machine := MAX_HEALTH
var over := false
var player_won := false
## Previsão: a ponta do jogador vai pegar o capacete do rival (brilho dourado) e vice-versa.
var player_helmet_line := false
var rival_helmet_line := false

var _prev := {}  ## "p"/"r" → PackedVector3Array dos pontos da lança no espaço do outro
var _struck := {"p": false, "r": false}
var _collided := false
var _hit_stop_until := 0
var _end_slow_until := 0
var _time_scale := 1.0
var _last_usec := 0


func player_sim() -> BikeSim:
	return player_bike.get("sim")


func rival_sim() -> BikeSim:
	return rival.get("sim")


func player_lance() -> LanceState:
	return player_bike.get("lance_state")


func rival_lance() -> LanceState:
	return rival.get("lance_state")


## Distância ao rival à frente do jogador (positiva = à frente), só quando de frente.
func approach_distance() -> float:
	if player_sim().direction == rival_sim().direction:
		return INF
	var d := RivalBrain.along_distance(player_sim(), rival_sim())
	return d if d > 0.0 else INF


## Distância lateral do rival medida para a esquerda do jogador.
func lateral_left() -> float:
	return (rival_sim().x - player_sim().x) * -player_sim().direction


func closing_speed() -> float:
	return player_sim().speed + rival_sim().speed


func in_warning_window() -> bool:
	var d := approach_distance()
	return d != INF and rules.in_warning(d, closing_speed())


## Posição (s) de cada escudeiro no anel; ficam junto ao muro externo.
func rack_positions(track: RingTrack) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in rules.rack_count:
		out.append(track.length() * (i + 0.25) / rules.rack_count)
	return out


func rack_x(track: RingTrack) -> float:
	return track.half_width - RACK_X_MARGIN


func _ready() -> void:
	process_priority = 100
	_last_usec = Time.get_ticks_usec()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(delta: float) -> void:
	if player_bike == null or rival == null:
		return
	var p := player_sim()
	var r := rival_sim()
	if not over:
		# Muro: raspar em velocidade danifica a moto (ADR-17: vida dupla).
		if p.hit_wall and p.speed > 15.0:
			player_machine -= rules.wall_damage_per_second * delta
		if r.hit_wall and r.speed > 15.0:
			rival_machine -= rules.wall_damage_per_second * delta
	var head_on := p.direction != r.direction
	var along := RivalBrain.along_distance(p, r)
	if not head_on or absf(along) > 30.0:
		# Fora de um encontro: libera um novo golpe de cada lado.
		_struck["p"] = false
		_struck["r"] = false
		_collided = false
	# Os dois golpes do mesmo tick são decididos antes de aplicar qualquer efeito: o tranco
	# de um não muda o golpe do outro.
	var pending: Array[Dictionary] = []
	player_helmet_line = _check_lance("p", player_lance(), p, r, rival_lance(), true, pending)
	rival_helmet_line = _check_lance("r", rival_lance(), r, p, player_lance(), false, pending)
	for hit: Dictionary in pending:
		_apply_strike(hit.result, hit.attacker_is_player, hit.lance, hit.atk, hit.def)
		struck.emit(hit.attacker_is_player, hit.result, hit.point)
		_hit_stop()
	if not over and head_on and not _collided and absf(along) < 1.4 and absf(p.x - r.x) < rules.collision_distance:
		_collide(p, r)
	_check_racks(player_lance(), p, true)
	_check_racks(rival_lance(), r, false)
	_push_health()
	_check_end()


## Varre a lança do atacante contra o defensor; um toque entra em `pending`.
## Devolve se a ponta vai pegar o capacete (câmera lenta).
func _check_lance(key: String, lance: LanceState, atk: BikeSim, def: BikeSim, def_lance: LanceState,
		attacker_is_player: bool, pending: Array[Dictionary]) -> bool:
	var ratio := atk.speed / atk.stats.max_speed
	var atk_pose := atk.pose()
	var def_pose := def.pose()
	var local := to_defender_space(lance.sample_points(rules, ratio), atk_pose, def_pose)
	var prev: PackedVector3Array = _prev.get(key, PackedVector3Array())
	_prev[key] = local
	if over or atk.direction == def.direction or local[0].length() > 40.0:
		return false
	if not _struck[key] and prev.size() == local.size():
		var hit := sweep(prev, local)
		if hit[0] != HitZones.Zone.NONE:
			_struck[key] = true
			var index: int = hit[1]
			var world_point: Vector3 = def_pose * prev[index].lerp(local[index], hit[2])
			var result := EncounterResolver.strike(hit[0], not lance.is_tip_sample(index, rules), ratio,
					def_lance.shield_time, rules)
			pending.append({"result": result, "attacker_is_player": attacker_is_player, "lance": lance,
					"atk": atk, "def": def, "point": world_point})
			return false
	if _struck[key] or lance.broken or lance.lowered <= 0.05 or def_lance.shielding:
		return false
	return predicts_helmet(lance, ratio, atk, def)


## Leva pontos do espaço da moto atacante para o espaço da defensora.
static func to_defender_space(points: PackedVector3Array, atk_pose: Transform3D, def_pose: Transform3D) -> PackedVector3Array:
	var to_def := def_pose.affine_inverse() * atk_pose
	var out := PackedVector3Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = to_def * points[i]
	return out


## Primeira zona tocada por qualquer ponto da lança entre dois ticks. [zona, índice, t].
## No empate vale o ponto mais perto da ponta.
static func sweep(prev: PackedVector3Array, now: PackedVector3Array) -> Array:
	var best := [HitZones.Zone.NONE, -1, INF]
	for i in mini(prev.size(), now.size()):
		var hit := HitZones.first_hit(prev[i], now[i])
		if hit[0] != HitZones.Zone.NONE and float(hit[1]) < float(best[2]) - 0.0001:
			best = [hit[0], i, hit[1]]
	return best


## Prevê, com os comandos mantidos e as motos seguindo como estão, se a ponta pega o capacete
## em até `slow_motion_lookahead` s.
func predicts_helmet(lance: LanceState, ratio: float, atk: BikeSim, def: BikeSim) -> bool:
	var ghost := lance.clone()
	var last := def.pose().affine_inverse() * atk.pose() * ghost.sample_points(rules, ratio)[0]
	var t := 0.0
	while t < rules.slow_motion_lookahead:
		t += PREDICT_STEP
		ghost.step(ghost.attack_held, ghost.shielding, PREDICT_STEP, rules)
		var tip := def.pose_ahead(t).affine_inverse() * atk.pose_ahead(t) * ghost.sample_points(rules, ratio)[0]
		var hit := HitZones.first_hit(last, tip)
		if hit[0] != HitZones.Zone.NONE:
			return hit[0] == HitZones.Zone.HELMET
		last = tip
	return false


func _apply_strike(result: EncounterResolver.Result, attacker_is_player: bool, lance: LanceState,
		atk: BikeSim, def: BikeSim) -> void:
	_apply_effect(result.attacker, atk, def, attacker_is_player)
	_apply_effect(result.defender, def, atk, not attacker_is_player)
	if result.attacker.lance_breaks:
		lance.break_lance()


func _collide(p: BikeSim, r: BikeSim) -> void:
	_collided = true
	var result := EncounterResolver.collision(p.speed / p.stats.max_speed, r.speed / r.stats.max_speed, rules)
	_apply_effect(result.attacker, p, r, true)
	_apply_effect(result.defender, r, p, false)
	collided.emit((player_bike.global_position + rival.global_position) * 0.5 + Vector3.UP * 0.8)
	_hit_stop()


## Dano, empurrão para longe do outro e aviso ao visual de quem sofreu.
func _apply_effect(e: EncounterResolver.Effect, me: BikeSim, other: BikeSim, is_player: bool) -> void:
	if is_player:
		player_rider -= e.rider_damage
		player_machine -= e.bike_damage
	else:
		rival_rider -= e.rider_damage
		rival_machine -= e.bike_damage
	var away := signf(me.x - other.x)
	if away == 0.0:
		away = 1.0 if is_player else -1.0
	me.apply_impact(away * e.push, e.wobble, e.stagger, e.speed_keep)
	var node: Node = player_bike if is_player else rival
	if node.has_method("on_impact"):
		node.call("on_impact", e)


## Lança quebrada: passar rente ao escudeiro (muro externo) pega uma nova.
func _check_racks(lance: LanceState, sim: BikeSim, is_player: bool) -> void:
	if not lance.broken or over:
		return
	if sim.x < rack_x(sim.track) - rules.rack_lane:
		return
	for s: float in rack_positions(sim.track):
		var d := absf(wrapf(s - sim.s, -sim.track.length() * 0.5, sim.track.length() * 0.5))
		if d < rules.rack_reach:
			lance.rearm()
			rearmed.emit(is_player, sim.track.to_world(s, rack_x(sim.track)) + Vector3.UP * 1.2)
			return


func _push_health() -> void:
	if player_bike.has_method("set_health"):
		player_bike.call("set_health", maxf(0.0, player_rider) / MAX_HEALTH, maxf(0.0, player_machine) / MAX_HEALTH)
	if rival.has_method("set_health"):
		rival.call("set_health", maxf(0.0, rival_rider) / MAX_HEALTH, maxf(0.0, rival_machine) / MAX_HEALTH)


func _check_end() -> void:
	if over:
		return
	var player_down := player_rider <= 0.0 or player_machine <= 0.0
	var rival_down := rival_rider <= 0.0 or rival_machine <= 0.0
	if not (player_down or rival_down):
		return
	over = true
	player_won = rival_down and not player_down
	# O fim é físico: quem perdeu cai, em câmera lenta.
	if rival_down:
		rival.set("eliminated", true)
	if player_down:
		player_bike.call("fall")
	_end_slow_until = Time.get_ticks_msec() + END_SLOW_MS
	finished.emit(player_won)


func _hit_stop() -> void:
	_hit_stop_until = Time.get_ticks_msec() + HIT_STOP_MS


## Escala de tempo em tempo real: hit-stop > fim > capacete na mira > normal.
func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_dt := clampf((now_usec - _last_usec) / 1e6, 0.0, 0.1)
	_last_usec = now_usec
	var now := Time.get_ticks_msec()
	if now < _hit_stop_until:
		Engine.time_scale = HIT_STOP_SCALE
		return
	var target := 1.0
	if now < _end_slow_until:
		target = SLOW_MOTION_SCALE
	elif not over and (player_helmet_line or rival_helmet_line):
		target = SLOW_MOTION_SCALE
	var rate := 10.0 if target < _time_scale else 4.0
	_time_scale = lerpf(_time_scale, target, 1.0 - exp(-rate * real_dt))
	Engine.time_scale = _time_scale
