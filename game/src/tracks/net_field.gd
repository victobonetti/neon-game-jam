class_name NetField
extends SerraField
## Caminhos por dentro da pista (ADR-166): salas redondas e corredores que ligam bocas na borda de dentro. É o
## miolo da LINHA ZERO (túneis, com parede) e do Brejo (a passarela, sem parede: quem sai dela cai na água).

const OVERLAP := 2.5  ## m que o corredor entra na pista, para não haver fresta na boca

var nodes: Array[Vector2] = []
var rooms := PackedFloat32Array()  ## raio de cada nó; 0 = boca
var links: Array[Vector2i] = []
var pillars: Array[Vector2] = []
var pillar_r := 0.0
var half := 4.0  ## m: meia largura do corredor
var flare := 0.0  ## m a mais de cada lado na boca
var flare_run := 1.0
var _from := PackedVector2Array()  ## por corredor: começo, direção, comprimento e que pontas são bocas
var _way := PackedVector2Array()
var _long := PackedFloat32Array()
var _ends := PackedInt32Array()


func _init(p_track: RingTrack) -> void:
	super(p_track)
	banks = false


func _link(p_nodes: Array, p_links: Array) -> void:
	for n: Array in p_nodes:
		nodes.append(n[0])
		rooms.append(n[1])
	for l: Vector2i in p_links:
		links.append(l)
		var a := nodes[l.x]
		var b := nodes[l.y]
		_from.append(a)
		_way.append((b - a).normalized())
		_long.append(a.distance_to(b))
		_ends.append((1 if rooms[l.x] <= 0.0 else 0) | (2 if rooms[l.y] <= 0.0 else 0))


func mouths() -> Array[int]:
	var out: Array[int] = []
	for i in nodes.size():
		if rooms[i] <= 0.0:
			out.append(i)
	return out


func at3(node: int) -> Vector3:
	return Vector3(nodes[node].x, 0.0, nodes[node].y)


## `s` do meio da boca.
func mouth_s(node: int) -> float:
	return track.project(at3(node)).x


func neighbours(node: int) -> Array[int]:
	var out: Array[int] = []
	for l in links:
		if l.x == node:
			out.append(l.y)
		elif l.y == node:
			out.append(l.x)
	return out


## Próximo nó no caminho mais curto de `a` a `b`.
func next_hop(a: int, b: int) -> int:
	if a == b:
		return b
	var seen := {b: b}
	var queue: Array[int] = [b]
	while not queue.is_empty():
		var n: int = queue.pop_front()
		for m in neighbours(n):
			if m == a:
				return n
			if not seen.has(m):
				seen[m] = n
				queue.append(m)
	return b


func half_at(link: int, along: float) -> float:
	var out := half
	if flare > 0.0:
		var d := INF
		if _ends[link] & 1:
			d = along
		if _ends[link] & 2:
			d = minf(d, _long[link] - along)
		var k := clampf(1.0 - d / flare_run, 0.0, 1.0)
		out += flare * k * k
	return out


## Quanto falta até a parede mais perto (m); negativo = fora do caminho.
func room_at(p: Vector2) -> float:
	var best := -INF
	for i in nodes.size():
		if rooms[i] > 0.0:
			best = maxf(best, rooms[i] - p.distance_to(nodes[i]))
	for i in _long.size():
		var off := p - _from[i]
		var along := off.dot(_way[i])
		if along < -OVERLAP or along > _long[i] + OVERLAP:
			continue
		best = maxf(best, half_at(i, clampf(along, 0.0, _long[i])) - absf(off.cross(_way[i])))
	for q in pillars:
		best = minf(best, p.distance_to(q) - pillar_r)
	return best


func is_open(x: float, z: float, margin: float) -> bool:
	return room_at(Vector2(x, z)) >= margin


## O corredor mais perto do ponto.
func link_at(p: Vector2) -> int:
	var best := 0
	var best_d := INF
	for i in _long.size():
		var along := clampf((p - _from[i]).dot(_way[i]), 0.0, _long[i])
		var d := p.distance_to(_from[i] + _way[i] * along) - half_at(i, along)
		if d < best_d:
			best_d = d
			best = i
	return best


## A sala em que o ponto está; −1 = nenhuma.
func room_of(p: Vector2, extra: float = 0.0) -> int:
	for i in nodes.size():
		if rooms[i] > 0.0 and p.distance_to(nodes[i]) < rooms[i] + extra:
			return i
	return -1


## O ponto livre mais perto de `p`, a `margin` m das paredes e das colunas.
func confine(p: Vector3, margin: float) -> Vector3:
	var flat := Vector2(p.x, p.z)
	for q in pillars:
		var from := flat - q
		if from.length() < pillar_r + margin:
			flat = q + (from.normalized() if from.length() > 0.01 else Vector2.RIGHT) * (pillar_r + margin)
	var best := flat
	var best_d := INF
	for i in nodes.size():
		if rooms[i] <= 0.0:
			continue
		var from := flat - nodes[i]
		var q := nodes[i] + from.limit_length(rooms[i] - margin)
		if q.distance_squared_to(flat) < best_d:
			best_d = q.distance_squared_to(flat)
			best = q
	for i in _long.size():
		var off := flat - _from[i]
		var along := clampf(off.dot(_way[i]), -OVERLAP, _long[i] + OVERLAP)
		var room := half_at(i, clampf(along, 0.0, _long[i])) - margin
		var q := _from[i] + _way[i] * along - _way[i].orthogonal() * clampf(off.dot(-_way[i].orthogonal()), -room, room)
		if q.distance_squared_to(flat) < best_d:
			best_d = q.distance_squared_to(flat)
			best = q
	return Vector3(best.x, p.y, best.y)


func guarded(s: float) -> bool:
	var p := track.to_world(s, inner)
	return not is_open(p.x, p.z, 0.8)


func top_speed() -> float:
	return INF


# --- Nada de neve, crista ou fenda ---------------------------------------------------------------

func solid(_x: float, _z: float) -> bool:
	return true


func height(_x: float, _z: float) -> float:
	return 0.0


func normal(_x: float, _z: float) -> Vector3:
	return Vector3.UP


func gap_distance(_x: float, _z: float) -> float:
	return INF


func gap_ahead(_p: Vector3, _dir: Vector3) -> float:
	return INF


func kick(_x: float, _z: float) -> float:
	return 0.0
