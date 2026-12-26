class_name BossHazards
extends RefCounted
## O que os chefes deixam no mundo (ADR-167): mísseis e quedas com o alvo marcado no chão, e minas. Quem conta o
## tempo e explode é quem tem o árbitro (a campanha ou o servidor da Caçada); os outros só desenham os avisos.

signal placed(id: int, kind: StringName, point: Vector3, delay: float, radius: float)
signal cleared(id: int)

const ARM := 0.7  ## s até a mina valer
const MINE_LIFE := 14.0
const TOUCH := 2.6  ## m do meio da moto
const MAX_MINES := 6

var items: Array[Dictionary] = []
var _next := 0


## Vai cair algo em `point` daqui a `delay` s.
func mark(point: Vector3, delay: float, radius: float, power: float, kind: StringName = &"missile") -> void:
	_put({"kind": kind, "point": point, "t": delay, "radius": radius, "power": power})


func mine(point: Vector3, radius: float, power: float) -> void:
	var mines := items.filter(func(h: Dictionary) -> bool: return h.kind == &"mine")
	if mines.size() >= MAX_MINES:
		_drop(mines[0])
	_put({"kind": &"mine", "point": point, "t": MINE_LIFE, "radius": radius, "power": power})


func _put(h: Dictionary) -> void:
	h.id = _next
	_next += 1
	items.append(h)
	placed.emit(h.id, h.kind, h.point, h.t, h.radius)


func _drop(h: Dictionary) -> void:
	items.erase(h)
	cleared.emit(h.id)


func clear() -> void:
	for h: Dictionary in items.duplicate():
		_drop(h)


func step(dt: float, referee: Object, owner: int) -> void:
	for h: Dictionary in items.duplicate():
		h.t -= dt
		if h.kind == &"mine":
			if h.t <= 0.0:
				_drop(h)  # apaga sozinha
			elif h.t < MINE_LIFE - ARM and _touched(h.point, referee, owner):
				_blow(h, referee, owner)
		elif h.t <= 0.0:
			_blow(h, referee, owner)


func _touched(point: Vector3, referee: Object, owner: int) -> bool:
	var fighters: Array = referee.get("fighters")
	for i in fighters.size():
		var sim: BikeSim = fighters[i].get("sim")
		if referee.call("allied", i, owner) or fighters[i].get("down") or sim.untouchable():
			continue
		if sim.world_position().distance_to(point) < TOUCH:
			return true
	return false


func _blow(h: Dictionary, referee: Object, owner: int) -> void:
	_drop(h)
	var up := NukeState.up((referee.get("fighters")[owner].get("sim") as BikeSim).track, h.point)
	referee.call("explode", owner, (h.point as Vector3) + up * 0.4, -1, h.power, h.radius)


## Onde `who` vai estar daqui a `t` s, no ritmo em que vai, `side` m para o lado.
static func ahead_of(who: BikeSim, t: float, side: float = 0.0) -> Vector3:
	if who.mode == BikeSim.Mode.TRACK:
		var edge := who.track.half_width - 1.5
		var s := who.track.wrap_s(who.s + who.direction * who.speed * cos(who.heading) * t)
		return who.track.to_world(s, clampf(who.x + side, -edge, edge))
	var at := who.world_position() + who.forward_vector() * who.speed * t
	return NukeState.ground(who.track, at)
