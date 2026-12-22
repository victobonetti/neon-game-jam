extends Node
## Árbitro da justa (ADR-17, ADR-27, ADR-29). Vários lutadores no anel, todos contra todos,
## último de pé vence (ADR-16). A cada tick leva os pontos de cada lança para o espaço de cada
## moto que vem de frente e varre o movimento contra as zonas de acerto (HitZones): ONDE a ponta
## pegou decide o golpe. Também cuida dos choques, do escudo, da quebra e da troca de lança nos
## escudeiros, da câmera lenta do jogador (gasta energia, ganha acertando), do hit-stop e do fim.
## Fica por último na árvore para rodar depois das motos.

signal struck(attacker: int, defender: int, result: EncounterResolver.Result, world_point: Vector3)
signal collided(a: int, b: int, world_point: Vector3)
signal boost_changed(index: int, on: bool)  ## ADR-48
signal rammed(a: int, b: int, world_point: Vector3)  ## a, de boost, atropelou b
signal rearmed(index: int, world_point: Vector3)
signal eliminated(index: int)
signal finished(player_won: bool)
## Armas de fogo (ADR-46).
signal shot_fired(owner: int, origin: Vector3, direction: Vector3)
signal shot_hit(owner: int, target: int, result: EncounterResolver.Result, world_point: Vector3)
signal shot_parried(owner: int, target: int, perfect: bool, world_point: Vector3)
## Rastro de fogo (ADR-51).
signal burned(owner: int, target: int, world_point: Vector3)  ## contato com a chama de `owner`
signal extinguished(index: int, world_point: Vector3)  ## aura, boost, gelo ou água apagaram
signal flame_changed(index: int, on: bool)
## Salto da represa (ADR-52). `kind`: &"land", &"hard_land", &"crooked_land", &"smash".
signal launched(index: int, world_point: Vector3)
signal landed(index: int, kind: StringName, world_point: Vector3)
signal fell(index: int, world_point: Vector3)  ## caiu do mapa (ADR-62)
signal respawned(index: int, world_point: Vector3)  ## voltou à pista depois da queda
## Bazuca (ADR-55): foguete disparado, explosão e cada um que ela pegou.
signal rocket_fired(owner: int, origin: Vector3, direction: Vector3)
signal exploded(owner: int, world_point: Vector3)
signal blasted(owner: int, target: int, strength: float, world_point: Vector3)
## Espada de neon (ADR-63)
signal slashed(owner: int, target: int, result: EncounterResolver.Result, world_point: Vector3)
signal slash_parried(owner: int, target: int, perfect: bool, world_point: Vector3)
signal bullet_cut(owner: int, world_point: Vector3)  ## `owner` cortou uma bala com a lâmina
## Blindado (ADR-68): `a` passou por cima de `b`.
signal crushed(a: int, b: int, world_point: Vector3)

const MAX_HEALTH := 100.0
const HIT_STOP_SCALE := 0.03
const HIT_STOP_MS := 60
const END_SLOW_MS := 1600
const PREDICT_STEP := 0.05  ## s entre amostras da previsão do golpe
const RACK_X_MARGIN := 0.8  ## m do muro externo até o escudeiro
const COLLISION_COOLDOWN := 1.0  ## s entre dois choques do mesmo par


## Um piloto no anel: o nó (bike.gd ou rival_bike.gd), a simulação, a lança e a vida dupla.
class Fighter:
	var node: Node3D
	var sim: BikeSim
	var lance: LanceState
	var sword: SwordState  ## null para quem não tem espada (ADR-63)
	## Veículos maiores (ADR-68): as zonas de acerto (HitZones) crescem por `hit_scale`, o choque
	## pega `body_reach` m mais longe, `crusher` passa por cima e `bullet_damage` escala as balas.
	var hit_scale := Vector3.ONE
	var body_reach := 0.0
	var crusher := false
	var bullet_damage := 1.0
	var team: Color
	var rider := MAX_HEALTH
	var machine := MAX_HEALTH
	var down := false
	var unseated := false  ## arrancado da moto por um golpe (ADR-35)
	var fall_push := Vector3.ZERO  ## m/s no mundo: para onde o corpo voa ao cair
	## Campanha (ADR-45): vida máxima própria e modificadores de melhorias e chefes.
	var max_rider := MAX_HEALTH
	var max_machine := MAX_HEALTH
	var dmg_out := 1.0  ## multiplica todo dano que este lutador causa
	var rider_dmg_out := 1.0  ## multiplica só o dano no piloto adversário
	var dmg_in := 1.0  ## multiplica todo dano que este lutador recebe
	var parry_bonus := 0.0  ## s a mais na janela da aparada perfeita
	## Ajuda do celular (ADR-57), à parte dos modificadores da campanha.
	var assist_in := 1.0
	var assist_out := 1.0
	var assist_parry := 0.0
	var assist_unseat := 1.0
	var assist_reach := 0.0  ## m que as zonas do adversário crescem para a lança deste lutador (ADR-58)
	var assist_shot_reach := 0.0  ## m que crescem para as balas e foguetes dele
	var thorns := 0.0  ## dano no piloto de quem bate na aura deste lutador
	var counter_time := 0.0  ## s de golpes com dano dobrado depois de uma aparada perfeita
	var counter_until := -1.0
	var adrenaline := false  ## +30% de dano com menos de 30% de vida no piloto
	var titanium := false  ## metade das quebras de lança não acontece
	var boost_until := -1.0  ## s de relógio do árbitro até o fim do boost (ADR-48)
	## Rastro de fogo (ADR-51): tanque, se está soltando agora e a queimadura.
	var fire_owned := false
	var fuel := 1.0
	var flaming := false
	var fire_idle := 0.0
	var burn_until := -1.0
	var burn_owner := -1
	var next_touch := -1.0

	func boosted(clock: float) -> bool:
		return clock < boost_until

	func burning(clock: float) -> bool:
		return clock < burn_until

	## Multiplicador do dano causado agora (`clock`: s de jogo do árbitro).
	func out_mult(clock: float) -> float:
		var m := dmg_out
		if clock <= counter_until:
			m *= 2.0
		if adrenaline and rider < max_rider * 0.3:
			m *= 1.3
		return m

	func _init(p_node: Node3D, p_team: Color) -> void:
		node = p_node
		team = p_team
		sim = p_node.get("sim")
		lance = p_node.get("lance_state")
		sword = p_node.get("sword")
		var hs: Variant = p_node.get("hit_scale")
		if hs is Vector3:
			hit_scale = hs
		body_reach = float(p_node.get("body_reach")) if p_node.get("body_reach") != null else 0.0
		crusher = bool(p_node.get("crusher")) if p_node.get("crusher") != null else false
		bullet_damage = float(p_node.get("bullet_damage")) if p_node.get("bullet_damage") != null else 1.0

	## Ponto do espaço da moto deste lutador para o espaço das HitZones (veículo maior, ADR-68).
	func zone_space(p: Vector3) -> Vector3:
		return p / hit_scale


var rules: JoustRules
var fighters: Array[Fighter] = []  ## 0 = jogador
var over := false
var endless := false  ## sandbox (ADR-66): a luta nunca termina
var player_won := false
## A ponta do jogador vai pegar o capacete de alguém (brilho dourado).
var player_helmet_line := false
var player_spray_hit := false  ## o jato do jogador está pegando alguém agora (ADR-60)
## Losango de alvo (ADR-31): rival de frente, ponto (mundo) onde a ponta vai bater ou, sem
## acerto previsto, a zona escolhida; zona prevista (NONE = não acerta).
var player_aim_target: Fighter = null
var player_aim_point := Vector3.ZERO
var player_aim_zone: int = HitZones.Zone.NONE
## Câmera lenta do jogador (ADR-29): energia 0 a 1, ganha acertando, gasta enquanto ativa.
var energy := 0.5
var slow_active := false
## Melhorias de câmera lenta do jogador (ADR-45).
var focus_drain_scale := 1.0
var focus_hit_refill := 0.0  ## energia devolvida por golpe dado com a câmera lenta ligada
var clock := 0.0  ## s de jogo desde o início
var _rng := RandomNumberGenerator.new()
## Balas em voo: {pos, vel, owner, traveled, reflected}. Mundo, m e m/s.
var bullets: Array[Dictionary] = []
## Foguetes da bazuca em voo (ADR-55): {pos, vel, owner, traveled}.
var rockets: Array[Dictionary] = []
var _fire_trails: FireTrails  ## chamas no chão (ADR-51); criado no primeiro uso

var _prev := {}  ## "a>d" → PackedVector3Array: lança de a no espaço de d no tick anterior
var _struck := {}  ## "a>d" → já golpeou neste encontro
var _collision_cooldown := {}  ## "a<b" → s
var _hit_stop_until := 0
var _end_slow_until := 0
var _time_scale := 1.0
var _last_usec := 0


func add_fighter(node: Node3D, team: Color) -> int:
	fighters.append(Fighter.new(node, team))
	return fighters.size() - 1


## Põe um lutador novo no lugar de `index` (sandbox, ADR-66: o boneco caído renasce).
func replace_fighter(index: int, node: Node3D, team: Color) -> void:
	fighters[index] = Fighter.new(node, team)


## Vida máxima própria (campanha, ADR-45). `fill`: começa cheio.
func set_max_health(index: int, rider: float, machine: float, fill: bool = true) -> void:
	var f := fighters[index]
	f.max_rider = rider
	f.max_machine = machine
	if fill:
		f.rider = rider
		f.machine = machine


func player() -> Fighter:
	return fighters[0]


func player_sim() -> BikeSim:
	return fighters[0].sim


func player_lance() -> LanceState:
	return fighters[0].lance


func alive_rivals() -> Array[Fighter]:
	var out: Array[Fighter] = []
	for i in range(1, fighters.size()):
		if not fighters[i].down:
			out.append(fighters[i])
	return out


## Distância de `to` à frente de `from` (positiva = à frente), só quando vêm de frente.
static func approach(from: BikeSim, to: BikeSim) -> float:
	if from.direction == to.direction:
		return INF
	var d := RivalBrain.along_distance(from, to)
	return d if d > 0.0 else INF


## Rival vivo mais próximo vindo de frente para o jogador (ou null).
func next_opponent() -> Fighter:
	var best: Fighter = null
	var best_d := INF
	for f: Fighter in alive_rivals():
		var d := approach(player_sim(), f.sim)
		if d < best_d:
			best_d = d
			best = f
	return best


## Quem o lutador `index` deve enfrentar: o mais próximo vindo de frente; senão, o mais
## próximo no anel (para dar meia-volta até ele). Todos contra todos, sem preferência.
func choose_target(index: int) -> Fighter:
	var me := fighters[index].sim
	var best: Fighter = null
	var best_score := INF
	for i in fighters.size():
		var f := fighters[i]
		if i == index or f.down:
			continue
		var d := approach(me, f.sim)
		var score := d if d != INF else 1000.0 + absf(RivalBrain.along_distance(me, f.sim))
		if score < best_score:
			best_score = score
			best = f
	return best


## Distância lateral, para a esquerda de `from`, em que `to` vai passar.
static func lateral_left_of(from: BikeSim, to: BikeSim) -> float:
	return (to.x - from.x) * -from.direction


func rack_positions(track: RingTrack) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in rules.rack_count:
		out.append(track.length() * (i + 0.25) / rules.rack_count)
	return out


func rack_x(track: RingTrack) -> float:
	return track.half_width - RACK_X_MARGIN


## Liga/desliga a câmera lenta do jogador; só liga com energia mínima.
func toggle_slow() -> void:
	if over:
		return
	if slow_active:
		slow_active = false
	elif energy >= rules.focus_min_to_start:
		slow_active = true


func _ready() -> void:
	process_priority = 100
	_last_usec = Time.get_ticks_usec()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(delta: float) -> void:
	if fighters.size() < 2:
		return
	clock += delta
	if not over:
		if not slow_active:
			energy = minf(1.0, energy + rules.focus_passive_gain * delta / maxf(Engine.time_scale, 0.01))
		for f: Fighter in fighters:
			# Muro: raspar em velocidade danifica a moto (ADR-17: vida dupla).
			if not f.down and f.sim.hit_wall and f.sim.speed > 15.0 and not f.boosted(clock):
				f.machine -= rules.wall_damage_per_second * delta
	# Os golpes do mesmo tick são decididos antes de aplicar qualquer efeito.
	var pending: Array[Dictionary] = []
	for a in fighters.size():
		for d in fighters.size():
			if a != d:
				_check_lance(a, d, pending)
	_predict_player()
	for hit: Dictionary in pending:
		_apply_strike(hit.a, hit.d, hit.result, float(hit.ratio))
		struck.emit(hit.a, hit.d, hit.result, hit.point)
		_hit_stop()
	_step_swords()
	_check_collisions(delta)
	_step_bullets(delta)
	_step_rockets(delta)
	_step_jump_events()
	_step_fire(delta)
	_step_boosts()
	for i in fighters.size():
		_check_racks(i)
	_push_health()
	_check_end()


## Boost (ADR-48): velocidade extra, imortal, choque que machuca quem leva; sem armas.
func grant_boost(index: int) -> void:
	var f := fighters[index]
	if f.down or over:
		return
	var was := f.boosted(clock)
	f.boost_until = clock + rules.boost_time
	f.sim.boost_speed = f.sim.stats.max_speed * rules.boost_speed_factor
	f.sim.boost_accel = rules.boost_accel
	f.node.set("boosting", true)
	if not was:
		boost_changed.emit(index, true)


func _step_boosts() -> void:
	for i in fighters.size():
		var f := fighters[i]
		if f.boost_until > 0.0 and (not f.boosted(clock) or f.down or over):
			f.boost_until = -1.0
			f.sim.boost_speed = 0.0
			f.node.set("boosting", false)
			boost_changed.emit(i, false)


## Dispara uma bala de `owner` (ADR-46). `direction` no mundo, normalizada.
## `damage` escala o dano desta bala (metralhadora, ADR-72).
func fire(owner: int, origin: Vector3, direction: Vector3, damage: float = 1.0) -> void:
	if over or fighters[owner].down:
		return
	bullets.append({"pos": origin, "vel": direction.normalized() * rules.bullet_speed, "owner": owner,
			"traveled": 0.0, "reflected": false, "damage": damage})
	shot_fired.emit(owner, origin, direction.normalized())


## Peito de um lutador no mundo (alvo das balas devolvidas e da mira automática).
func chest_of(index: int) -> Vector3:
	return fighters[index].sim.pose() * Vector3(0.0, LanceState.CHEST_HEIGHT, 0.0)


## Move as balas e testa cada passo contra as zonas de acerto de todos (menos de quem atirou).
func _step_bullets(delta: float) -> void:
	if over:
		bullets.clear()
		return
	var alive: Array[Dictionary] = []
	for b: Dictionary in bullets:
		var from: Vector3 = b.pos
		var to: Vector3 = from + (b.vel as Vector3) * delta
		var best_t := INF
		var best_i := -1
		var best_zone: int = HitZones.Zone.NONE
		for i in fighters.size():
			var f := fighters[i]
			if i == b.owner or f.down:
				continue
			var inv := f.sim.pose().affine_inverse()
			var hit := HitZones.first_hit(f.zone_space(inv * from), f.zone_space(inv * to), fighters[b.owner].assist_shot_reach)
			if hit[0] != HitZones.Zone.NONE and float(hit[1]) < best_t:
				best_t = hit[1]
				best_i = i
				best_zone = hit[0]
		if best_i < 0:
			b.pos = to
			b.traveled += (to - from).length()
			if b.traveled < rules.bullet_range:
				alive.append(b)
			continue
		var point := from.lerp(to, best_t)
		var def := fighters[best_i]
		if def.sword != null and def.sword.is_active() and (def.sim.pose().affine_inverse() * point).x < 0.1:
			bullet_cut.emit(best_i, point)  # a lâmina descendo pela esquerda corta a bala (ADR-63)
			continue
		if def.boosted(clock):
			shot_parried.emit(b.owner, best_i, false, point)  # imortal no boost: a bala resvala
			continue
		var shield_time := def.lance.shield_time
		if shield_time > 0.0 and def.parry_bonus + def.assist_parry > 0.0:
			shield_time = maxf(0.0001, shield_time - def.parry_bonus - def.assist_parry)
		var result := EncounterResolver.shot(best_zone, shield_time, rules, b.reflected)
		var outcome := result.defender.outcome
		if outcome == EncounterResolver.Outcome.PARRIED or outcome == EncounterResolver.Outcome.PERFECT_PARRY:
			var perfect := outcome == EncounterResolver.Outcome.PERFECT_PARRY
			if best_i == 0:
				energy = minf(1.0, energy + float(rules.focus_gain_defend.get(outcome, 0.0)) * 0.5)
			shot_parried.emit(b.owner, best_i, perfect, point)
			if perfect and not fighters[b.owner].down:
				# Aparada perfeita devolve a bala para o peito de quem atirou.
				var back := (chest_of(b.owner) - point).normalized()
				alive.append({"pos": point + back * 0.4, "vel": back * rules.bullet_speed * 1.2, "owner": best_i,
						"traveled": 0.0, "reflected": true})
			continue
		var scale: float = fighters[b.owner].bullet_damage * float(b.get("damage", 1.0))
		if scale != 1.0:
			result.defender.rider_damage *= scale
			result.defender.bike_damage *= scale
		_apply_effect(result.defender, best_i, b.owner)
		if b.owner == 0:
			energy = minf(1.0, energy + 0.04)
		shot_hit.emit(b.owner, best_i, result, point)
	bullets = alive


## Varre a lança de `a` contra `d`; um toque entra em `pending`.
func _check_lance(a: int, d: int, pending: Array[Dictionary]) -> void:
	var atk := fighters[a]
	var def := fighters[d]
	var key := "%d>%d" % [a, d]
	if atk.down or def.down or atk.sim.direction == def.sim.direction or atk.lance.holstered or def.boosted(clock) \
			or atk.sim.untouchable() or def.sim.untouchable():
		_prev.erase(key)
		_struck.erase(key)
		return
	var along := RivalBrain.along_distance(atk.sim, def.sim)
	if absf(along) > 30.0:
		_prev.erase(key)
		_struck.erase(key)
		return
	var ratio := atk.sim.speed / atk.sim.stats.max_speed
	var def_pose := def.sim.pose()
	var local := to_defender_space(atk.lance.sample_points(rules, ratio), atk.sim.pose(), def_pose)
	if def.hit_scale != Vector3.ONE:
		for i in local.size():
			local[i] = def.zone_space(local[i])
	var prev: PackedVector3Array = _prev.get(key, PackedVector3Array())
	_prev[key] = local
	if over or _struck.get(key, false):
		return
	if prev.size() == local.size():
		var hit := sweep(prev, local, atk.assist_reach)
		if hit[0] != HitZones.Zone.NONE:
			_struck[key] = true
			var index: int = hit[1]
			# Reflexo (ADR-45): a janela perfeita fica maior para quem tem `parry_bonus`.
			var shield_time := def.lance.shield_time
			if shield_time > 0.0 and def.parry_bonus + def.assist_parry > 0.0:
				shield_time = maxf(0.0001, shield_time - def.parry_bonus - def.assist_parry)
			var result := EncounterResolver.strike(hit[0], not atk.lance.is_tip_sample(index, rules), ratio,
					shield_time, rules)
			pending.append({"a": a, "d": d, "result": result, "ratio": ratio,
					"point": def_pose * (prev[index].lerp(local[index], hit[2]) * def.hit_scale)})
			return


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
static func sweep(prev: PackedVector3Array, now: PackedVector3Array, grow: float = 0.0) -> Array:
	var best := [HitZones.Zone.NONE, -1, INF]
	for i in mini(prev.size(), now.size()):
		var hit := HitZones.first_hit(prev[i], now[i], grow)
		if hit[0] != HitZones.Zone.NONE and float(hit[1]) < float(best[2]) - 0.0001:
			best = [hit[0], i, hit[1]]
	return best


## Prevê, com os comandos mantidos e as motos seguindo como estão, se a ponta pega o capacete
## em até `slow_motion_lookahead` s (brilho dourado da lança).
func predicts_helmet(lance: LanceState, ratio: float, atk: BikeSim, def: BikeSim) -> bool:
	return predict_hit(lance, ratio, atk, def, rules.slow_motion_lookahead)[0] == HitZones.Zone.HELMET


## Primeira zona que a ponta atravessa em até `horizon` s: [zona, ponto no espaço do defensor, t].
func predict_hit(lance: LanceState, ratio: float, atk: BikeSim, def: BikeSim, horizon: float, grow: float = 0.0) -> Array:
	var ghost := lance.clone()
	var last := def.pose().affine_inverse() * atk.pose() * ghost.sample_points(rules, ratio)[0]
	var t := 0.0
	while t < horizon:
		t += PREDICT_STEP
		ghost.step(ghost.attack_held, ghost.shielding, PREDICT_STEP, rules)
		var tip := def.pose_ahead(t).affine_inverse() * atk.pose_ahead(t) * ghost.sample_points(rules, ratio)[0]
		var hit := HitZones.first_hit(last, tip, grow)
		if hit[0] != HitZones.Zone.NONE:
			return [hit[0], last.lerp(tip, float(hit[1])), t]
		last = tip
	return [HitZones.Zone.NONE, Vector3.ZERO, INF]


## Losango de alvo e brilho dourado do jogador (ADR-31): só para o rival de frente mais próximo,
## na aproximação.
func _predict_player() -> void:
	player_helmet_line = false
	player_aim_target = null
	player_aim_zone = HitZones.Zone.NONE
	if over or fighters.size() < 2:
		return
	var me := fighters[0]
	var opp := next_opponent()
	if me.down or me.lance.broken or opp == null:
		return
	var d := approach(me.sim, opp.sim)
	if d == INF or not rules.in_warning(d, me.sim.speed + opp.sim.speed):
		return
	if _struck.get("0>%d" % fighters.find(opp), false):
		return
	player_aim_target = opp
	var choice: float = float(me.node.get("aim_choice")) if "aim_choice" in me.node else 0.0
	player_aim_point = opp.sim.pose() * Vector3(0.0, LanceState.target_height(choice, rules), 0.0)
	if me.lance.lowered <= 0.05:
		return
	var ratio := me.sim.speed / me.sim.stats.max_speed
	var pred := predict_hit(me.lance, ratio, me.sim, opp.sim, rules.aim_preview_time, me.assist_reach)
	if pred[0] == HitZones.Zone.NONE:
		return
	player_aim_zone = pred[0]
	player_aim_point = opp.sim.pose() * (pred[1] as Vector3)
	player_helmet_line = pred[0] == HitZones.Zone.HELMET and float(pred[2]) <= rules.slow_motion_lookahead \
			and not opp.lance.shielding


func _apply_strike(a: int, d: int, result: EncounterResolver.Result, ratio: float = 1.0) -> void:
	_apply_effect(result.attacker, a, d)
	_apply_effect(result.defender, d, a)
	# Golpe forte arranca o piloto da moto (ADR-35): o corpo voa no sentido do golpe.
	var def := fighters[d]
	var atk := fighters[a]
	var impact := EncounterResolver.unseat_impact(result.defender.knockback, ratio, maxf(0.0, def.rider) / def.max_rider, rules)
	impact *= def.assist_unseat
	if impact >= rules.unseat_threshold and not def.down and not def.boosted(clock) and not def.crusher:
		def.unseated = true  # o Blindado não tem sela para perder (ADR-68)
	var blow := atk.sim.forward_vector() * (2.0 + 7.0 * ratio) * maxf(result.defender.knockback, 0.3)
	def.fall_push = def.sim.forward_vector() * def.sim.speed * 0.6 + blow + Vector3.UP * (2.0 + 2.5 * result.defender.knockback)
	if result.attacker.lance_breaks and not (atk.titanium and _rng.randf() < 0.5):
		fighters[a].lance.break_lance()
	var parried := result.defender.outcome == EncounterResolver.Outcome.PARRIED \
			or result.defender.outcome == EncounterResolver.Outcome.PERFECT_PARRY
	if parried and def.thorns > 0.0:
		atk.rider -= def.thorns  # aura espinhosa
	if result.defender.outcome == EncounterResolver.Outcome.PERFECT_PARRY and def.counter_time > 0.0:
		def.counter_until = clock + def.counter_time  # contragolpe
	if a == 0 and slow_active and result.defender.rider_damage + result.defender.bike_damage > 0.0:
		energy = minf(1.0, energy + focus_hit_refill)  # tempo faminto
	# Energia da câmera lenta: acertar (e aparar) enche (ADR-29).
	if a == 0:
		energy = minf(1.0, energy + float(rules.focus_gain_attack.get(result.attacker.outcome, 0.0)))
	elif d == 0:
		energy = minf(1.0, energy + float(rules.focus_gain_defend.get(result.defender.outcome, 0.0)))


func _check_collisions(delta: float) -> void:
	for a in fighters.size():
		for b in range(a + 1, fighters.size()):
			var key := "%d<%d" % [a, b]
			var cool: float = maxf(0.0, float(_collision_cooldown.get(key, 0.0)) - delta)
			_collision_cooldown[key] = cool
			var fa := fighters[a]
			var fb := fighters[b]
			if over or cool > 0.0 or fa.down or fb.down or fa.sim.untouchable() or fb.sim.untouchable():
				continue
			var ram_a := fa.boosted(clock)
			var ram_b := fb.boosted(clock)
			var reach := rules.collision_distance * (rules.boost_collision_scale if ram_a or ram_b else 1.0) + fa.body_reach + fb.body_reach
			var long_reach := 1.4 * (rules.boost_collision_scale if ram_a or ram_b else 1.0) + 2.0 * (fa.body_reach + fb.body_reach)
			if absf(RivalBrain.along_distance(fa.sim, fb.sim)) < long_reach and absf(fa.sim.x - fb.sim.x) < reach:
				_collision_cooldown[key] = COLLISION_COOLDOWN
				var point := (fa.sim.world_position() + fb.sim.world_position()) * 0.5 + Vector3.UP * 0.8
				if fa.crusher != fb.crusher:
					_crush(a if fa.crusher else b, b if fa.crusher else a, point)
					continue
				if ram_a != ram_b:
					_ram(a if ram_a else b, b if ram_a else a, point)
					continue
				var result := EncounterResolver.collision(fa.sim.speed / fa.sim.stats.max_speed,
						fb.sim.speed / fb.sim.stats.max_speed, rules)
				_apply_effect(result.attacker, a, b)
				_apply_effect(result.defender, b, a)
				collided.emit(a, b, (fa.node.global_position + fb.node.global_position) * 0.5 + Vector3.UP * 0.8)
				_hit_stop()


## Choque de quem está de boost (ADR-48): só quem leva sofre, e sofre muito, no piloto e na moto.
func _ram(a: int, b: int, point: Vector3) -> void:
	var atk := fighters[a]
	var e := EncounterResolver.Effect.new()
	e.outcome = EncounterResolver.Outcome.COLLISION
	e.bike_damage = rules.boost_ram_bike
	e.rider_damage = rules.boost_ram_rider
	e.push = rules.boost_ram_push
	e.wobble = 0.6
	e.stagger = 1.2
	e.speed_keep = 0.4
	e.knockback = 1.0
	_apply_effect(e, b, a)
	var def := fighters[b]
	def.fall_push = def.sim.forward_vector() * def.sim.speed * 0.4 + atk.sim.forward_vector() * atk.sim.speed * 0.5 + Vector3.UP * 4.0
	var impact := EncounterResolver.unseat_impact(1.0, atk.sim.speed / atk.sim.stats.max_speed, maxf(0.0, def.rider) / def.max_rider, rules)
	if impact >= rules.unseat_threshold and not def.crusher:
		def.unseated = true
	if a == 0:
		energy = minf(1.0, energy + 0.1)
	collided.emit(a, b, point)
	rammed.emit(a, b, point)
	_hit_stop()


## Blindado (ADR-68): passa por cima. Quem leva sofre muito (espinhos e o peso), é jogado para
## o lado e pode cair da moto; o blindado nem freia. Boost não protege de ser atropelado, mas
## quem está de boost não cai.
func _crush(a: int, b: int, point: Vector3) -> void:
	var atk := fighters[a]
	var def := fighters[b]
	var e := EncounterResolver.Effect.new()
	e.outcome = EncounterResolver.Outcome.COLLISION
	e.bike_damage = rules.crush_bike
	e.rider_damage = rules.crush_rider
	e.push = rules.crush_push
	e.wobble = 0.7
	e.stagger = 0.9  # ADR-72: 1,4 → 0,9
	e.speed_keep = 0.5
	e.knockback = 1.0
	if def.boosted(clock):
		var mult := atk.out_mult(clock) * atk.assist_out * def.dmg_in * def.assist_in
		def.rider -= e.rider_damage * 0.5 * mult
		def.machine -= e.bike_damage * 0.5 * mult
	else:
		_apply_effect(e, b, a)
		# Só derruba quem já está no fim: o atropelo dói, mas não acaba a luta de uma vez.
		if maxf(0.0, def.rider) / def.max_rider < 0.3:
			def.unseated = true
	def.fall_push = def.sim.forward_vector() * def.sim.speed * 0.3 + atk.sim.forward_vector() * atk.sim.speed * 0.6 + Vector3.UP * 6.0
	if atk.node.has_method("run_over"):
		atk.node.call("run_over")
	collided.emit(a, b, point)
	crushed.emit(a, b, point)
	_hit_stop()


# --- Rastro de fogo (ADR-51) --------------------------------------------------------------------

func fires() -> FireTrails:
	if _fire_trails == null:
		_fire_trails = FireTrails.new(rules)
	return _fire_trails


## Tanque, chamas novas atrás de quem segura o comando, contato e queimadura.
## Exceções: o dono nunca se queima; no ar não sai fogo (nem queima: a chama fica embaixo);
## a aura acesa no contato e o boost não deixam pegar fogo e apagam; o gelo e a água apagam.
func _step_fire(delta: float) -> void:
	var trails := fires()
	trails.step(clock)
	if over:
		for f: Fighter in fighters:
			f.flaming = false
			f.burn_until = -1.0
		return
	for i in fighters.size():
		var f := fighters[i]
		var on_surface := f.sim.mode == BikeSim.Mode.TRACK or f.sim.mode == BikeSim.Mode.FIELD
		var want := not f.down and f.fire_owned and bool(f.node.get("flame_wanted")) and not f.boosted(clock) and on_surface
		if want and f.fuel > 0.0 and (f.flaming or f.fuel >= rules.fire_min_fuel):
			f.fuel = maxf(0.0, f.fuel - delta / rules.fire_fuel_time)
			var pos := f.sim.world_position() - f.sim.forward_vector() * 1.1 + Vector3.UP * 0.05
			if f.node.has_method("flame_ground"):
				pos = f.node.call("flame_ground")  # lança-chamas na mão (ADR-54)
			trails.lay(i, pos, f.sim.speed, clock, f.sim.s, f.sim.x, f.sim.mode == BikeSim.Mode.TRACK)
			if not f.flaming:
				flame_changed.emit(i, true)
			f.flaming = true
			f.fire_idle = 0.0
		else:
			if f.flaming:
				flame_changed.emit(i, false)
				trails.release(i)
			f.flaming = false
			f.fire_idle += delta
			if want:
				f.fire_idle = 0.0  # segurando com o tanque vazio não enche: solte para recarregar (ADR-60)
			if f.fire_idle >= rules.fire_regen_delay:
				f.fuel = minf(1.0, f.fuel + rules.fire_regen * delta)
		if "flame_on" in f.node:
			f.node.set("flame_on", f.flaming)
		if "fire_fuel" in f.node:
			f.node.set("fire_fuel", f.fuel)
		if i == 0:
			player_spray_hit = false
		if f.flaming:
			_spray(i)
		if f.down:
			f.burn_until = -1.0
			continue
		var body := f.sim.world_position()
		var src := trails.touching(body, i, clock)
		var protected := f.boosted(clock) or f.lance.shielding
		if src >= 0:
			if protected:
				if f.burning(clock):
					_extinguish(i)
				continue
			if clock >= f.next_touch:
				f.next_touch = clock + rules.fire_touch_cooldown
				_fire_damage(i, src, rules.fire_touch_rider, rules.fire_touch_machine)
				burned.emit(src, i, body + Vector3.UP)
			f.burn_until = clock + rules.fire_burn_time
			f.burn_owner = src
		elif f.burning(clock):
			var iced := f.sim.mode == BikeSim.Mode.TRACK and f.sim.grip < 1.0
			if protected or iced or f.sim.mode == BikeSim.Mode.FALLEN:
				_extinguish(i)
				continue
		if f.burning(clock):
			_fire_damage(i, f.burn_owner, rules.fire_burn_rider * delta, rules.fire_burn_machine * delta)


## Jato do pós-combustor (ADR-60, para trás no ADR-72): queima quem vem no cone ATRÁS de `i`.
func _spray(i: int) -> void:
	var f := fighters[i]
	var back := -f.sim.forward_vector()
	var origin := f.sim.world_position() + back * 1.0 + f.sim.surface_up() * 1.0
	for j in fighters.size():
		var other := fighters[j]
		if j == i or other.down or other.sim.untouchable():
			continue
		var target := other.sim.world_position() + other.sim.surface_up() * 1.0
		if not in_spray(origin, back, target, rules):
			continue
		if i == 0:
			player_spray_hit = true
		if other.boosted(clock) or other.lance.shielding:
			continue  # a aura e o boost seguram o fogo
		if clock >= other.next_touch:
			other.next_touch = clock + rules.fire_spray_cooldown
			_fire_damage(j, i, rules.fire_spray_rider, rules.fire_spray_machine)
			burned.emit(i, j, target)
		other.burn_until = clock + rules.fire_burn_time
		other.burn_owner = i


## Se `target` está no cone do jato que sai de `origin` para `forward`.
static func in_spray(origin: Vector3, forward: Vector3, target: Vector3, rules: JoustRules) -> bool:
	var to := target - origin
	var along := to.dot(forward)
	if along < 0.0 or along > rules.fire_spray_range:
		return false
	var side := (to - forward * along).length()
	return side <= rules.fire_spray_width + along * tan(deg_to_rad(rules.fire_spray_angle))


func _extinguish(index: int) -> void:
	var f := fighters[index]
	f.burn_until = -1.0
	extinguished.emit(index, f.sim.world_position() + Vector3.UP)


func _fire_damage(index: int, owner: int, rider_damage: float, machine_damage: float) -> void:
	var me := fighters[index]
	var mult := me.dmg_in * me.assist_in
	var rider_mult := 1.0
	if owner >= 0 and owner < fighters.size():
		mult *= fighters[owner].out_mult(clock) * fighters[owner].assist_out
		rider_mult = fighters[owner].rider_dmg_out
	me.rider -= rider_damage * mult * rider_mult
	me.machine -= machine_damage * mult


# --- Espada de neon (ADR-63) ------------------------------------------------------------------

## Corte ativo: quem estiver na faixa à esquerda leva (uma vez por golpe). A zona sai do momento
## do corte (alto → capacete, meio → peito, fim → moto). A aura apara e trava o atacante.
func _step_swords() -> void:
	if over:
		return
	for a in fighters.size():
		var atk := fighters[a]
		if atk.sword == null or not atk.sword.is_active() or atk.down or atk.sim.untouchable():
			continue
		var inv := atk.sim.pose().affine_inverse()
		for d in fighters.size():
			var def := fighters[d]
			if d == a or def.down or def.sim.untouchable() or atk.sword.struck.has(d):
				continue
			var local := inv * def.sim.world_position()
			if not SwordState.in_reach(local, rules, atk.assist_reach + def.body_reach):
				continue
			atk.sword.struck.append(d)
			var ratio := atk.sword.active_ratio(rules)
			var zone := SwordState.zone_for(ratio)
			var height := 1.55 if zone == HitZones.Zone.HELMET else (1.2 if zone == HitZones.Zone.CHEST else 0.7)
			var point := def.sim.world_position() + def.sim.surface_up() * height
			if def.boosted(clock):
				slash_parried.emit(a, d, false, point)
				continue
			var shield_time := def.lance.shield_time
			if shield_time > 0.0 and def.parry_bonus + def.assist_parry > 0.0:
				shield_time = maxf(0.0001, shield_time - def.parry_bonus - def.assist_parry)
			var result := slash_result(zone, shield_time, atk.sword.damage_mult(rules), rules)
			var outcome := result.defender.outcome
			if outcome == EncounterResolver.Outcome.PARRIED or outcome == EncounterResolver.Outcome.PERFECT_PARRY:
				var perfect := outcome == EncounterResolver.Outcome.PERFECT_PARRY
				atk.sword.parry(rules)
				_apply_effect(result.attacker, a, d)
				if def.thorns > 0.0:
					atk.rider -= def.thorns
				if perfect and def.counter_time > 0.0:
					def.counter_until = clock + def.counter_time
				if d == 0:
					energy = minf(1.0, energy + float(rules.focus_gain_defend.get(outcome, 0.0)))
				slash_parried.emit(a, d, perfect, point)
				break  # aparado: o golpe acabou
			_apply_effect(result.defender, d, a)
			if a == 0:
				energy = minf(1.0, energy + float(rules.focus_gain_attack.get(result.attacker.outcome, 0.0)))
			slashed.emit(a, d, result, point)
			_hit_stop()


## Resultado de um corte de espada na `zone`, com a aura do defensor e o multiplicador da carga.
static func slash_result(zone: int, shield_time: float, mult: float, rules: JoustRules) -> EncounterResolver.Result:
	var r := EncounterResolver.Result.new()
	if shield_time > 0.0:
		var perfect := shield_time <= rules.perfect_parry_window
		r.defender.outcome = EncounterResolver.Outcome.PERFECT_PARRY if perfect else EncounterResolver.Outcome.PARRIED
		r.attacker.outcome = r.defender.outcome
		# Quem bateu na aura balança e perde o controle por um instante (mais na perfeita).
		r.attacker.wobble = 0.2 if perfect else 0.1
		r.attacker.stagger = 0.6 if perfect else 0.3
		r.attacker.push = 3.0
		r.attacker.knockback = 0.5 if perfect else 0.3
		return r
	match zone:
		HitZones.Zone.HELMET:
			r.attacker.outcome = EncounterResolver.Outcome.CRIT
			r.defender.rider_damage = rules.sword_helmet_rider * mult
			r.defender.wobble = 0.22
			r.defender.knockback = 0.8
			r.defender.stagger = 0.4
		HitZones.Zone.CHEST:
			r.attacker.outcome = EncounterResolver.Outcome.CHEST
			r.defender.rider_damage = rules.sword_chest_rider * mult
			r.defender.bike_damage = rules.sword_chest_machine * mult
			r.defender.wobble = 0.16
			r.defender.knockback = 0.6
			r.defender.stagger = 0.3
		_:
			r.attacker.outcome = EncounterResolver.Outcome.BIKE
			r.defender.bike_damage = rules.sword_bike_machine * mult
			r.defender.wobble = 0.25
			r.defender.stagger = 0.5
	r.defender.push = rules.sword_push
	r.defender.outcome = r.attacker.outcome
	return r


# --- Bazuca (ADR-55) ----------------------------------------------------------------------------

## Dispara um foguete de `owner`. Lento (dá para ver e desviar) e explode no que tocar.
func fire_rocket(owner: int, origin: Vector3, direction: Vector3) -> void:
	if over or fighters[owner].down:
		return
	rockets.append({"pos": origin, "vel": direction.normalized() * rules.rocket_speed, "owner": owner, "traveled": 0.0})
	rocket_fired.emit(owner, origin, direction.normalized())


func _step_rockets(delta: float) -> void:
	if over:
		rockets.clear()
	if rockets.is_empty():
		return
	var alive: Array[Dictionary] = []
	for r: Dictionary in rockets:
		var from: Vector3 = r.pos
		var to: Vector3 = from + (r.vel as Vector3) * delta
		var hit := _rocket_hit(from, to, int(r.owner))
		if hit.size() > 0:
			explode(int(r.owner), hit[0], int(hit[1]))
			continue
		r.pos = to
		r.traveled = float(r.traveled) + (to - from).length()
		if float(r.traveled) >= rules.rocket_range:
			explode(int(r.owner), to, -1)
			continue
		alive.append(r)
	rockets = alive


## [ponto, quem levou em cheio (-1 = chão/muro)] ou [] se passou livre.
func _rocket_hit(from: Vector3, to: Vector3, owner: int) -> Array:
	for i in fighters.size():
		var f := fighters[i]
		if i == owner or f.down or f.sim.untouchable():
			continue
		var inv := f.sim.pose().affine_inverse()
		var reach := fighters[owner].assist_shot_reach if owner >= 0 and owner < fighters.size() else 0.0
		var zone_hit := HitZones.first_hit(f.zone_space(inv * from), f.zone_space(inv * to), reach)
		if zone_hit[0] != HitZones.Zone.NONE:
			return [from.lerp(to, float(zone_hit[1])), i]
		var center := f.sim.world_position() + f.sim.surface_up() * 0.9
		if Geometry3D.get_closest_point_to_segment(center, from, to).distance_to(center) < 1.1 + f.body_reach + reach:
			return [Geometry3D.get_closest_point_to_segment(center, from, to), i]
	var track := fighters[0].sim.track
	var t := track.project(to)
	if absf(t.y) <= track.half_width + 1.0 and to.y <= track.height(clampf(t.y, -track.half_width, track.half_width)) + 0.05:
		return [to, -1]  # chão
	if t.y > track.half_width + 1.0 and to.y <= track.bank_height + 1.2:
		return [to, -1]  # parapeito de fora
	var field := track.field
	if field != null and t.y < -track.half_width and field.solid(to.x, to.z) and to.y <= field.height(to.x, to.z) + 0.05:
		return [to, -1]  # neve do platô (ADR-62)
	return []


## Explosão: quem estiver a até `blast_radius` leva dano (mais perto, mais) e voa. Quem atirou
## não se machuca; quem está no boost é imortal (ADR-48).
func explode(owner: int, point: Vector3, direct: int = -1) -> void:
	exploded.emit(owner, point)
	for i in fighters.size():
		var f := fighters[i]
		if i == owner or f.down or f.sim.untouchable() or f.boosted(clock):
			continue
		var center := f.sim.world_position() + f.sim.surface_up() * 0.9
		var d := center.distance_to(point)
		if d > rules.blast_radius and i != direct:
			continue
		var k := 1.0 - clampf(d / rules.blast_radius, 0.0, 1.0)
		if i == direct:
			k = rules.blast_direct
		k = maxf(k, 0.15)
		_fire_damage(i, owner, rules.blast_rider * k, rules.blast_machine * k)
		# Para longe do ponto e para cima. O lado conta menos (a moto não sai da pista voando).
		var away := center - point
		away.y = 0.0
		if away.length() < 0.2:
			away = f.sim.forward_vector()
		away = away.normalized()
		var push := away * rules.blast_push * minf(k, 1.0)
		if f.sim.mode == BikeSim.Mode.TRACK:
			var side := f.sim.track.outward(f.sim.s)
			push -= side * push.dot(side) * 0.65
		push += Vector3.UP * rules.blast_lift * clampf(k, 0.5, 1.0)
		f.sim.blast(push)
		f.fall_push = push * 1.4 + f.sim.forward_vector() * f.sim.speed * 0.5 + Vector3.UP * 5.0
		blasted.emit(owner, i, k, point)


# --- Salto da fenda e queda do mapa (ADR-52, ADR-62) ---------------------------------------------

## Lê o que aconteceu com cada moto neste passo (saltos, pousos, quedas do mapa) e cobra o dano.
func _step_jump_events() -> void:
	for i in fighters.size():
		var f := fighters[i]
		if f.sim.events.is_empty():
			continue
		var at := f.sim.world_position() + Vector3.UP * 0.5
		var safe := f.boosted(clock) or f.down
		for ev: StringName in f.sim.events:
			match ev:
				&"launch":
					launched.emit(i, at)
				&"fall":
					if not safe:
						_fire_damage(i, -1, rules.fall_rider, rules.fall_machine)
					if f.burning(clock):
						f.burn_until = -1.0
					fell.emit(i, f.sim.fall_point)
				&"respawn":
					respawned.emit(i, f.sim.world_position())
				&"hard_land", &"crooked_land", &"smash", &"land":
					if not safe:
						match ev:
							&"hard_land":
								_fire_damage(i, -1, 0.0, rules.hard_land_machine)
							&"crooked_land":
								_fire_damage(i, -1, rules.crooked_land_rider, rules.crooked_land_machine)
							&"smash":
								_fire_damage(i, -1, 0.0, rules.smash_machine)
					landed.emit(i, ev, at)


## Dano, empurrão para longe do outro e aviso ao visual de quem sofreu.
func _apply_effect(e: EncounterResolver.Effect, me_index: int, other_index: int) -> void:
	var me := fighters[me_index]
	var other := fighters[other_index]
	if me.boosted(clock):
		return  # imortal no boost (ADR-48)
	var mult := other.out_mult(clock) * other.assist_out * me.dmg_in * me.assist_in
	me.rider -= e.rider_damage * mult * other.rider_dmg_out
	me.machine -= e.bike_damage * mult
	var away := signf(me.sim.x - other.sim.x)
	if away == 0.0:
		away = 1.0 if me_index < other_index else -1.0
	me.sim.apply_impact(away * e.push, e.wobble, e.stagger, e.speed_keep)
	if me.node.has_method("on_impact"):
		me.node.call("on_impact", e, other.node.global_position + Vector3.UP if other.node.is_inside_tree() else Vector3.ZERO)


## Lança quebrada: passar rente ao escudeiro (muro externo) pega uma nova.
func _check_racks(index: int) -> void:
	var f := fighters[index]
	if not f.lance.broken or f.down or over:
		return
	var sim := f.sim
	if sim.x < rack_x(sim.track) - rules.rack_lane:
		return
	for s: float in rack_positions(sim.track):
		var d := absf(wrapf(s - sim.s, -sim.track.length() * 0.5, sim.track.length() * 0.5))
		if d < rules.rack_reach:
			f.lance.rearm()
			rearmed.emit(index, sim.track.to_world(s, rack_x(sim.track)) + Vector3.UP * 1.2)
			return


func _push_health() -> void:
	for f: Fighter in fighters:
		if f.node.has_method("set_health"):
			f.node.call("set_health", maxf(0.0, f.rider) / f.max_rider, maxf(0.0, f.machine) / f.max_machine)


func _check_end() -> void:
	if over:
		return
	for i in fighters.size():
		var f := fighters[i]
		if not f.down and (f.unseated or f.rider <= 0.0 or f.machine <= 0.0):
			f.down = true
			if f.fall_push == Vector3.ZERO:
				f.fall_push = f.sim.forward_vector() * f.sim.speed * 0.6 + Vector3.UP * 2.0
			# O fim de cada um é físico: o piloto voa da moto e a moto desliza ou rodopia (ADR-35).
			if i == 0:
				f.node.call("fall", f.fall_push)
			else:
				f.node.set("eliminated", true)
				if f.node.has_method("throw_rider"):
					f.node.call("throw_rider", f.fall_push)
			eliminated.emit(i)
	if endless:
		return
	var player_down := fighters[0].down
	if not player_down and not alive_rivals().is_empty():
		return
	over = true
	slow_active = false
	player_won = not player_down
	_end_slow_until = Time.get_ticks_msec() + END_SLOW_MS
	finished.emit(player_won)


func _hit_stop() -> void:
	_hit_stop_until = Time.get_ticks_msec() + HIT_STOP_MS


## Escala de tempo em tempo real: hit-stop > fim > câmera lenta do jogador > normal.
func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_dt := clampf((now_usec - _last_usec) / 1e6, 0.0, 0.1)
	_last_usec = now_usec
	if slow_active:
		energy = maxf(0.0, energy - rules.focus_drain_per_second * focus_drain_scale * real_dt)
		if energy <= 0.0:
			slow_active = false
	var now := Time.get_ticks_msec()
	if now < _hit_stop_until:
		Engine.time_scale = HIT_STOP_SCALE
		return
	var target := 1.0
	if now < _end_slow_until or slow_active:
		target = rules.focus_time_scale
	var rate := 10.0 if target < _time_scale else 4.0
	_time_scale = lerpf(_time_scale, target, 1.0 - exp(-rate * real_dt))
	Engine.time_scale = _time_scale
