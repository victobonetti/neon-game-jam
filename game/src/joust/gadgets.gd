class_name Gadgets
extends RefCounted
## O que sai da mão e age sozinho (ADR-142): as granadas de luz no ar, a cegueira que deixam e os drones.
## O árbitro chama `step`. No cliente do online (`mirror`) é tudo desenho: quem acha alvo, cega, fere e
## derruba é o servidor, e os avisos dele entram por `burst_at`, `blind`, `launch_at`, `lock` e `fall`.

const GRAVITY := 14.0
const MIN_BLIND := 0.15  ## s: menos que isso nem conta
const LOOKING := 0.8  ## cosseno: daqui para cima está olhando para ela
const SIDE_SHARE := 0.4  ## da cegueira cheia, com ela de lado
const BOSS_SHARE := 0.5
const FLIGHT := 3.0  ## s: a granada que não bate em nada estoura no ar
const BOUNCE := 0.5  ## da velocidade que sobra depois de cada batida
const BOUNCE_RIVAL := 0.35  ## o mesmo, na conta do rival em que ela bateu: fica perto dele
const CRUISE_UP := 2.4  ## m do chão em que o drone voa
const ORBIT := 3.8  ## m em volta do alvo
const ORBIT_UP := 1.1  ## m acima do peito
const HIT_SIZE := 0.9  ## m em volta do drone que uma bala pega, no tamanho que for
const LINK_HEAL := 0.5  ## ELO VITAL: por tiro certo
const MELEE_REACH := 5.2  ## m: um golpe de quem ele persegue o derruba
const PARRY_HURT := 10.0  ## a aura devolve o tiro no próprio drone

const WELL_REACH := 26.0  ## m: POÇO DE GRAVIDADE
## ANTIMATÉRIA (ADR-152): 1 s de aviso, 3 s puxando.
const REST := 3.0  ## s em que quem voltou a enxergar não pode ser cegado (ADR-154)
const SELF_BLIND := 0.6  ## s que quem jogou fica cego se olhar de frente para o estouro
const HOLE_WARN := 1.3
const HOLE_TIME := 2.0
## Pela força do buraco (JoustRules.hole_power, ADR-158): o quanto alcança (m) e o que faz a quem cai (piloto e moto).
const HOLE_REACH: Array[float] = [11.0, 13.5, 16.0]
const HOLE_HURT: Array[float] = [60.0, 90.0, INF]  ## INF: destrói
const HOLE_CORE := 2.6  ## m: quem chega aqui caiu dentro
const HOLE_PULL := 16.0  ## m/s que ele arrasta no centro; menos longe
const HOLE_BOSS := 50.0  ## no piloto e na moto de um chefe, uma vez
const HOLE_SELF := 30.0  ## o mesmo para quem jogou

var flashes: Array[Dictionary] = []  ## {id, owner, pos, vel, left, dark, hops}
var holes: Array[Dictionary] = []  ## {owner, pos, age, hurt}
var spent := {}  ## quem já usou a antimatéria nesta luta
var drones: Array[Dictionary] = []  ## {id, owner, pos, dir, s, x, high, way, age, left, target, offset, wait, health}
var mirror := false
var _ref: Node  ## o árbitro
var _next := 0


func _init(referee: Node) -> void:
	_ref = referee


func step(delta: float) -> void:
	if _ref.over:
		flashes.clear()
		drones.clear()
		holes.clear()
	_step_flashes(delta)
	_step_holes(delta)
	_step_drones(delta)
	for f: Object in _ref.fighters:
		f.node.set("blind", f.blinded(_ref.clock))
	for i: int in _ref.fighters.size():
		_ref.fighters[i].node.set("dark_flash", dark_ready(i))


func _rules(owner: int, id: StringName) -> JoustRules:
	return _ref.fighters[owner].rules_for(id, _ref.rules)


# --- Granada de luz ------------------------------------------------------------------------------

func throw_flash(owner: int, origin: Vector3, direction: Vector3) -> void:
	var atk: Object = _ref.fighters[owner]
	if _ref.over or atk.down:
		return
	var own := _rules(owner, WeaponCatalog.FLASH)
	var sim: BikeSim = atk.sim
	_next += 1
	var dark := dark_ready(owner)
	if dark:
		spent[owner] = true
	flashes.append({"id": _next, "owner": owner, "pos": origin, "left": FLIGHT, "dark": dark, "hops": 0,
			"vel": sim.forward_vector() * sim.speed * sim.pace + direction.normalized() * own.flash_throw + sim.world_up() * 3.0})
	_ref.flash_thrown.emit(owner, origin)


func _step_flashes(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for g in flashes:
		var from: Vector3 = g.pos
		g.vel = (g.vel as Vector3) - (_ref.fighters[int(g.owner)].sim as BikeSim).world_up() * GRAVITY * delta
		var to := from + (g.vel as Vector3) * delta
		g.left = float(g.left) - delta
		if float(g.left) > 0.0:
			var hit: Array = _ref._rocket_hit(from, to, int(g.owner))
			if hit.is_empty() and _in_the_middle(to):
				hit = [to, -1]
			if hit.is_empty() or not _bounce(g, hit, from):
				g.pos = to
			alive.append(g)
		elif not mirror:
			burst(int(g.owner), from, g.dark)
			if g.dark:
				open_hole(int(g.owner), from)
	flashes = alive


## Ricocheteia e, na primeira batida, acende o pavio curto: nunca estoura na hora (ADR-158). Falso: já estava saindo.
func _bounce(g: Dictionary, hit: Array, from: Vector3) -> bool:
	var i := int(hit[1])
	var vel: Vector3 = g.vel
	var at := from
	var way: Vector3
	var carried := Vector3.ZERO  # a velocidade daquilo em que ela bateu
	if i >= 0:
		var sim: BikeSim = _ref.fighters[i].sim
		at = hit[0]
		way = (at - _ref.chest_of(i)).normalized()
		if way == Vector3.ZERO:
			way = -vel.normalized()
		carried = sim.forward_vector() * sim.speed * sim.pace
	else:
		var track: RingTrack = _ref.fighters[0].sim.track
		way = track.wall_normal(hit[0], (hit[0] as Vector3) + vel.normalized() * 0.5) if track.walled else _wall(hit[0], vel)
	var into := (vel - carried).dot(way)
	if into >= 0.0:
		return false
	g.vel = carried + (vel - carried).bounce(way) * (BOUNCE_RIVAL if i >= 0 else BOUNCE)
	g.pos = at + way * 0.1
	if int(g.hops) == 0:
		g.left = minf(float(g.left), _rules(int(g.owner), WeaponCatalog.FLASH).flash_fuse)
	g.hops = int(g.hops) + 1
	return true


## Bateu no chão do miolo da arena, para dentro da pista?
func _in_the_middle(p: Vector3) -> bool:
	var track: RingTrack = _ref.fighters[0].sim.track
	return not track.twisted and track.closed_middle() and (track.field == null or not track.field.solid(p.x, p.z)) and track.project(p).y < -track.half_width and p.y <= track.height(-track.half_width) + 0.05


## Para onde aponta o piso ou o parapeito em `p`, do lado de quem chega com `vel`.
func _wall(p: Vector3, vel: Vector3) -> Vector3:
	var track: RingTrack = _ref.fighters[0].sim.track
	var near := track.wall_point(p)
	if near.z < 0.3:
		return track.surface_normal(near.x, near.y)
	var q := track.project(p)
	var x := clampf(q.y, -track.half_width, track.half_width)
	if not track.twisted and q.y > track.half_width + 1.0:
		return (track.to_world(q.x, x - 1.0) - track.to_world(q.x, x)).slide(Vector3.UP).normalized()
	if track.field != null and q.y < -track.half_width:
		return track.field.normal(p.x, p.z)
	var up := track.surface_normal(q.x, x)
	return -up if track.twisted and vel.dot(up) > 0.0 else up


## Estoura: um clarão só. Cega os rivais que olham para ela, e por um instante quem jogou, se olhar (ADR-159).
func burst(owner: int, point: Vector3, dark: bool = false) -> void:
	var own := _rules(owner, WeaponCatalog.FLASH)
	var atk: Object = _ref.fighters[owner]
	_ref.flash_burst.emit(owner, point)
	for i: int in _ref.fighters.size():
		var f: Object = _ref.fighters[i]
		if i == owner:
			_dazzle_self(i, point, own.flash_radius)
			continue
		if f.down or f.immune(_ref.clock) or _ref.allied(i, owner):
			continue
		var d: float = _ref.chest_of(i).distance_to(point)
		if d < own.flash_touch and _sees(point, i):
			_ref._hurt(i, owner, own.flash_damage * (1.0 - 0.5 * d / own.flash_touch), 0.0, &"blast", WeaponCatalog.FLASH, point)
		var seconds := maxf(exposure(i, point, own.flash_radius), 0.5 if d < own.flash_touch else 0.0) * own.flash_time * (BOSS_SHARE if f.is_boss else 1.0)
		if seconds < MIN_BLIND or _ref.clock < f.blind_rest:
			continue
		blind(i, owner, seconds)
		f.blind_rest = f.blind_until + REST
		f.blind_bonus = own.flash_bonus
		if atk.has_perk(&"curto"):
			_ref._drag(i, 0.55, _ref.clock + 1.8)
		if atk.has_perk(&"sugador"):
			atk.heal(8.0, 8.0)
	# POÇO DE GRAVIDADE: um puxão só, também em quem não olhou. No buraco negro ele vira alcance.
	if atk.has_perk(&"poco") and not dark:
		_ref.perk_fired.emit(&"poco", point)
		for i: int in _ref.fighters.size():
			var f: Object = _ref.fighters[i]
			if f.down or _ref.allied(i, owner) or f.is_boss or f.crusher or f.sim.untouchable() or f.immune(_ref.clock) or _ref.chest_of(i).distance_to(point) > WELL_REACH:
				continue
			_ref._pull(i, point)


## O preço de olhar para a própria granada: curto, e sem mais nada. Não dá dano extra aos rivais, não cura, não
## freia e não protege da granada deles.
func _dazzle_self(i: int, point: Vector3, radius: float) -> void:
	var f: Object = _ref.fighters[i]
	var seconds := exposure(i, point, radius) * SELF_BLIND
	if f.down or f.immune(_ref.clock) or f.blinded(_ref.clock) or seconds < MIN_BLIND:
		return
	f.blind_bonus = 0.0
	blind(i, i, seconds)


## Quanto da luz entra nos olhos de `i`: 1 olhando para ela, pouco de lado, nada de costas ou longe.
func exposure(i: int, point: Vector3, radius: float) -> float:
	var f: Object = _ref.fighters[i]
	var eye: Vector3 = (f.sim as BikeSim).pose() * Vector3(0.0, 1.5, 0.0)
	var d := eye.distance_to(point)
	if d > radius or (f.sim as BikeSim).track.blocks(eye, point):
		return 0.0
	var gaze: Vector3 = f.node.call("gaze") if f.node.has_method("gaze") else (f.sim as BikeSim).forward_vector()
	var c := gaze.normalized().dot((point - eye).normalized()) if d > 0.5 else 1.0
	var seen := remap(c, 0.1, LOOKING, SIDE_SHARE, 1.0) if c > 0.1 else remap(c, -0.2, 0.1, 0.0, SIDE_SHARE)
	return clampf(seen, 0.0, 1.0) * (1.0 - 0.6 * smoothstep(0.6, 1.0, d / radius))


## `i` fica cego por `seconds`. A tela não pisca: o que já corria não encurta.
func blind(i: int, owner: int, seconds: float) -> void:
	var f: Object = _ref.fighters[i]
	var until: float = _ref.clock + seconds
	if until > f.blind_until:
		f.blind_until = until
		f.blind_total = maxf(seconds, f.blind_total if f.blinded(_ref.clock) else 0.0)
	_ref.blinded.emit(i, owner, seconds)


## Online: o servidor estourou uma granada de `owner`.
func burst_at(owner: int, point: Vector3) -> void:
	var best := -1
	for k in flashes.size():
		if int(flashes[k].owner) == owner and (best < 0 or (flashes[k].pos as Vector3).distance_to(point) < (flashes[best].pos as Vector3).distance_to(point)):
			best = k
	if best >= 0:
		flashes.remove_at(best)
	_ref.flash_burst.emit(owner, point)


# --- Antimatéria ---------------------------------------------------------------------------------

## A próxima granada de `owner` é a da antimatéria?
func dark_ready(owner: int) -> bool:
	return _ref.fighters[owner].has_perk(&"antimateria") and not spent.has(owner)


## Abre no chão embaixo do estouro, a uma altura em que uma moto cai dentro.
func open_hole(owner: int, point: Vector3) -> void:
	var track: RingTrack = _ref.fighters[owner].sim.track
	var at := NukeState.ground(track, point)
	hole_at(owner, at + NukeState.up(track, at) * 1.1, 0.0)
	_ref.perk_fired.emit(&"antimateria", at)


func hole_at(owner: int, point: Vector3, age: float) -> void:
	holes.append({"owner": owner, "pos": point, "age": age, "hurt": {}})
	spent[owner] = true
	_ref.hole_opened.emit(owner, point, _ref.clock - age)


func hole_power(owner: int) -> int:
	return clampi(_rules(owner, WeaponCatalog.FLASH).hole_power, 1, HOLE_REACH.size())


func hole_reach(owner: int) -> float:
	return HOLE_REACH[hole_power(owner) - 1] * (1.3 if _ref.fighters[owner].has_perk(&"poco") else 1.0)


func _step_holes(delta: float) -> void:
	for h: Dictionary in holes.duplicate():
		h.age = float(h.age) + delta
		if float(h.age) >= HOLE_WARN + HOLE_TIME:
			holes.erase(h)
		elif float(h.age) >= HOLE_WARN:
			for i: int in _ref.fighters.size():
				_suck(h, i, delta)


## Arrasta a moto para o centro. O boost escapa, porque quem está nele é imune. Online, cada tela arrasta só a
## própria moto, e o servidor, só os chefes; quem decide que alguém caiu é o servidor.
func _suck(h: Dictionary, i: int, delta: float) -> void:
	var owner := int(h.owner)
	var f: Object = _ref.fighters[i]
	var sim: BikeSim = f.sim
	if f.down or (i != owner and _ref.allied(i, owner)) or sim.untouchable() or f.immune(_ref.clock) or f.ghosted(_ref.clock) or not _sees(h.pos, i):
		return
	var way: Vector3 = (h.pos as Vector3) - _ref.chest_of(i)
	var d := way.length()
	var big: bool = f.is_boss or f.crusher
	var reach := hole_reach(owner)
	if d < reach and not big and (i == 0 if mirror else not (sim is ServerSim and (sim as ServerSim).recording)):
		sim.drift(way.normalized() * minf(HOLE_PULL * sqrt(1.0 - d / reach) * delta, d))
		if f.node.has_method("quake"):
			f.node.call("quake", 0.12 * (1.0 - d / reach))
	if mirror or d > HOLE_CORE + float(f.body_reach) or (h.hurt as Dictionary).has(i):
		return
	h.hurt[i] = true
	if i == owner or big:
		var hit := HOLE_SELF if i == owner else HOLE_BOSS
		_ref._hurt(i, owner, hit, hit, &"blast", WeaponCatalog.FLASH, h.pos)
		return
	var hurt := HOLE_HURT[hole_power(owner) - 1]
	if hurt < INF:
		_ref._hurt(i, owner, hurt, hurt, &"blast", WeaponCatalog.FLASH, h.pos)
		return
	f.last_hit_by = owner
	f.rider = 0.0


# --- Drone ---------------------------------------------------------------------------------------

func launch(owner: int, origin: Vector3, direction: Vector3) -> void:
	var atk: Object = _ref.fighters[owner]
	if _ref.over or atk.down:
		return
	var sim: BikeSim = atk.sim
	var track := sim.track
	var at := track.project(origin, sim.s)
	var x := clampf(at.y, -track.half_width + 1.5, track.half_width - 1.5)
	var way := 1 if direction.dot(track.tangent(at.x)) >= 0.0 else -1
	var count := _rules(owner, WeaponCatalog.DRONE).drone_count
	for k in count:
		_next += 1
		var lane := clampf(x + (k - (count - 1) * 0.5) * 3.0, -track.half_width + 1.5, track.half_width - 1.5)
		launch_at(owner, _next, at.x, lane, clampf((origin - track.to_world(at.x, x)).dot(track.surface_normal(at.x, x)), 0.6, 4.0), way, 0.0)


func launch_at(owner: int, id: int, s: float, x: float, high: float, way: int, age: float) -> void:
	var own := _rules(owner, WeaponCatalog.DRONE)
	var d := {"id": id, "owner": owner, "s": s, "x": x, "high": high, "way": way, "age": 0.0, "left": own.drone_time,
			"target": -1, "offset": Vector3.ZERO, "wait": 0.35, "health": own.drone_health, "search": own.drone_search, "turn": float(id % 2) * PI}
	_fly(d, age)
	drones.append(d)
	_ref.drone_launched.emit(owner, id, s, x, high, way)


func _step_drones(delta: float) -> void:
	for d: Dictionary in drones.duplicate():
		d.age = float(d.age) + delta
		if int(d.target) >= 0:
			_shadow(d, delta)
			if not mirror:
				_attack(d, delta)
			continue
		_fly(d, delta)
		if mirror:
			continue
		d.search = float(d.search) - delta
		var own := _rules(int(d.owner), WeaponCatalog.DRONE)
		var found := -1
		var near := own.drone_find
		for i: int in _ref.fighters.size():
			var gap: float = _ref.chest_of(i).distance_to(d.pos)
			if gap < near and _can_hunt(int(d.owner), i) and _sees(d.pos, i):
				near = gap
				found = i
		if found >= 0:
			lock(int(d.id), found)
		elif float(d.search) <= 0.0:
			fall(int(d.id))


## Voa ao longo da pista, sempre na mesma faixa: a mesma conta em todas as telas.
func _fly(d: Dictionary, delta: float) -> void:
	var track: RingTrack = _ref.fighters[int(d.owner)].sim.track
	var speed := _rules(int(d.owner), WeaponCatalog.DRONE).drone_speed
	d.s = track.wrap_s(float(d.s) + int(d.way) * speed * delta)
	d.high = move_toward(float(d.high), CRUISE_UP, 5.0 * delta)
	d.pos = track.to_world(d.s, d.x) + track.surface_normal(d.s, d.x) * float(d.high)
	d.dir = track.tangent(d.s) * int(d.way)
	d.up = track.surface_normal(d.s, d.x)


## Sem parede no meio (só na LINHA ZERO há paredes, ADR-164).
func _sees(from: Vector3, i: int) -> bool:
	var track: RingTrack = _ref.fighters[i].sim.track
	return not track.walled or not track.blocks(from, _ref.chest_of(i))


func _can_hunt(owner: int, i: int) -> bool:
	var f: Object = _ref.fighters[i]
	return not (_ref.allied(i, owner) or f.down or f.sim.untouchable() or f.ghosted(_ref.clock))


func lock(id: int, target: int) -> void:
	for d in drones:
		if int(d.id) == id:
			d.target = target
			d.offset = (d.pos as Vector3) - _ref.chest_of(target)
			_ref.drone_locked.emit(target, id)


## Colado no alvo: gira devagar em volta dele, sempre de frente para ele.
func _shadow(d: Dictionary, delta: float) -> void:
	var f: Object = _ref.fighters[int(d.target)]
	var pose: Transform3D = (f.sim as BikeSim).pose()
	d.turn = float(d.turn) + delta * 1.5
	var want: Vector3 = pose.basis * Vector3(cos(d.turn) * ORBIT, ORBIT_UP + 0.25 * sin(float(d.age) * 3.1), sin(d.turn) * ORBIT) * (1.0 + 0.5 * f.body_reach)
	d.offset = (d.offset as Vector3).lerp(want, 1.0 - exp(-4.5 * delta))
	var chest: Vector3 = _ref.chest_of(int(d.target))
	d.pos = chest + (d.offset as Vector3)
	d.dir = (chest - (d.pos as Vector3)).normalized()
	d.up = (f.sim as BikeSim).surface_up()


func _attack(d: Dictionary, delta: float) -> void:
	var owner := int(d.owner)
	var target := int(d.target)
	var f: Object = _ref.fighters[target]
	var own := _rules(owner, WeaponCatalog.DRONE)
	d.left = float(d.left) - delta
	if float(d.left) <= 0.0:
		fall(int(d.id))
		return
	if f.down:
		if _ref.fighters[owner].has_perk(&"cacador"):  # sobrou bateria: procura outro
			var at: Vector2 = f.sim.track.project(d.pos, f.sim.s)
			d.s = at.x
			d.x = clampf(at.y, -f.sim.track.half_width + 1.5, f.sim.track.half_width - 1.5)
			d.target = -1
			d.search = own.drone_search
			_ref.drone_locked.emit(-1, int(d.id))
		else:
			fall(int(d.id))
		return
	if _swung_at(f, d.pos, target):
		_ref.drone_struck.emit(target, d.pos)
		hit(d, INF)
		return
	d.wait = float(d.wait) - delta
	if float(d.wait) > 0.0 or f.immune(_ref.clock) or f.sim.untouchable():
		return
	d.wait = own.drone_rate
	if f.shield_now() > 0.0:
		_ref.drone_shot.emit(target, int(d.id), false)
		hit(d, PARRY_HURT)
		return
	_ref._hurt(target, owner, own.drone_rider, own.drone_machine, &"bullet", WeaponCatalog.DRONE, d.pos)
	_ref._gain(owner, 0.008)
	if _ref.fighters[owner].has_perk(&"elo_vital"):
		_ref.fighters[owner].heal(LINK_HEAL, LINK_HEAL)
	_ref.drone_shot.emit(target, int(d.id), true)


func _swung_at(f: Object, at: Vector3, index: int) -> bool:
	if at.distance_to(_ref.chest_of(index)) > MELEE_REACH + f.body_reach:
		return false
	return (f.sword != null and f.sword.is_active()) or f.lance.thrust_time >= 0.0


func hit(d: Dictionary, damage: float) -> void:
	d.health = float(d.health) - damage
	if float(d.health) <= 0.0:
		fall(int(d.id), true)


## Uma bala de `shooter` passou por um drone de outro time? Gasta a bala.
func shot_at(from: Vector3, to: Vector3, shooter: int, damage: float) -> bool:
	for d in drones:
		if _ref.allied(int(d.owner), shooter):
			continue
		if Geometry3D.get_closest_point_to_segment(d.pos, from, to).distance_to(d.pos) < HIT_SIZE:
			_ref.drone_struck.emit(shooter, d.pos)
			hit(d, damage)
			return true
	return false


## Explosão de `owner`: derruba os drones dos outros que estão dentro.
func blast(owner: int, point: Vector3, radius: float) -> void:
	for d: Dictionary in drones.duplicate():
		if not _ref.allied(int(d.owner), owner) and (d.pos as Vector3).distance_to(point) < radius:
			hit(d, INF)


## Acabou: sem alvo, sem bateria ou derrubado.
func fall(id: int, shot := false) -> void:
	for d in drones:
		if int(d.id) != id:
			continue
		drones.erase(d)
		_ref.drone_down.emit(int(d.owner), id, d.pos, shot)
		if not mirror and _ref.fighters[int(d.owner)].has_perk(&"rancor") and int(d.target) >= 0:
			_ref._pending_blasts.append({"t": 0.02, "owner": int(d.owner), "point": d.pos, "power": 0.3, "radius": 6.0, "weapon": WeaponCatalog.BAZOOKA})
		return
