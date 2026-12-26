class_name FireTrails
extends RefCounted
## Rastro de fogo (ADR-51): as chamas no chão, em lógica pura (o árbitro decide o dano).
## Cada chama é um ponto do mundo (vale na pista, no desvio e no aterro da Serra) com dono,
## hora de nascer e, se foi posta na pista, o (s, x) para a IA desviar. Uma grade de 4 m
## acelera a busca de contato.

const CELL := 4.0

class Flame:
	var pos: Vector3
	var born: float
	var owner: int
	var s: float
	var x: float
	var on_track: bool
	var up := Vector3.UP  ## normal do piso, para a faixa em brasa
	var linked := false  ## continua o rastro da anterior, que ficou em `from` (visual, ADR-100)
	var from: Vector3
	var rules: JoustRules  ## do dono (melhorias mudam duração e raio, ADR-73)

	func _init(p_pos: Vector3, p_born: float, p_owner: int, p_s: float, p_x: float, p_on_track: bool, p_rules: JoustRules) -> void:
		pos = p_pos
		born = p_born
		owner = p_owner
		s = p_s
		x = p_x
		on_track = p_on_track
		rules = p_rules


var rules: JoustRules
var flames: Array[Flame] = []
var _last_pos := {}  ## dono → onde pôs a última chama
var _last := {}  ## dono → a última chama do rastro que ele está fazendo
var _grid := {}
var _dirty := true


func _init(p_rules: JoustRules) -> void:
	rules = p_rules


## O dono está soltando fogo em `pos`: põe uma chama se andou o espaçamento desde a última.
## Devolve true se pôs. `own`: regras do dono (melhorias); sem elas, as da luta.
func lay(owner: int, pos: Vector3, speed: float, clock: float, s: float, x: float, on_track: bool, own: JoustRules = null, up: Vector3 = Vector3.UP) -> bool:
	var spacing := maxf(rules.fire_spacing, speed * rules.fire_spacing_time)
	if _last_pos.has(owner) and (_last_pos[owner] as Vector3).distance_to(pos) < spacing:
		return false
	_last_pos[owner] = pos
	var f := Flame.new(pos, clock, owner, s, x, on_track, own if own != null else rules)
	f.up = up
	var before := last_of(owner)
	f.linked = before != null
	f.from = before.pos if before != null else pos
	_last[owner] = f
	flames.append(f)
	_dirty = true
	return true


## Círculo de chamas na pista em volta de `center` (TERRA ARRASADA, ADR-73).
func scatter(owner: int, center: Vector3, radius: float, clock: float, track: RingTrack, own: JoustRules) -> void:
	for ring: Array in [[0.0, 1], [0.45, 6], [0.9, 11]]:
		for k: int in ring[1]:
			var a := TAU * k / float(ring[1])
			var at := center + Vector3(cos(a), 0.0, sin(a)) * radius * float(ring[0])
			if track.twisted:
				at = NukeState.around(track, center, a, radius * float(ring[0]))
			var t := track.project(at)
			if absf(t.y) > track.half_width or track.walled and track.blocks(center + Vector3.UP * 0.5, at + Vector3.UP * 0.5):
				continue
			var up := track.up_at(t.x)
			flames.append(Flame.new(track.to_world(t.x, t.y) + up * 0.05, clock, owner, t.x, t.y, true, own))
			flames[-1].up = up
	_dirty = true


## Parou de soltar: a próxima chama começa um rastro novo (sem ligar com o antigo).
func release(owner: int) -> void:
	_last_pos.erase(owner)
	_last.erase(owner)


## A última chama do rastro que `owner` está fazendo, ou null.
func last_of(owner: int) -> Flame:
	return _last.get(owner)


## Tira as chamas apagadas.
func step(clock: float) -> void:
	var before := flames.size()
	flames = flames.filter(func(f: Flame) -> bool: return clock - f.born < f.rules.fire_life)
	if flames.size() != before:
		_dirty = true


func clear() -> void:
	flames.clear()
	_last_pos.clear()
	_last.clear()
	_dirty = true


## 0 a 1: quanto a chama ainda arde (para o visual; encolhe no último segundo).
func strength(f: Flame, clock: float) -> float:
	var age := clock - f.born
	return clampf(minf(age / maxf(rules.fire_arm, 0.01), (f.rules.fire_life - age) / 1.0), 0.0, 1.0)


## Dono da chama acesa que encosta em `pos` (ignorando as de `skip`), ou −1.
func touching(pos: Vector3, skip: int, clock: float) -> int:
	_rebuild()
	var c := _cell(pos)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var bucket: Array = _grid.get(Vector2i(c.x + dx, c.y + dz), [])
			for i: int in bucket:
				var f := flames[i]
				var age := clock - f.born
				if f.owner == skip or age < rules.fire_arm or age >= f.rules.fire_life:
					continue
				if absf(f.pos.y - pos.y) > 1.2:
					continue  # passou por cima (no ar) ou por baixo
				var d := Vector2(f.pos.x - pos.x, f.pos.z - pos.z)
				if d.length() <= f.rules.fire_radius:
					return f.owner
	return -1


## Para a IA (ADR-51): x da chama mais perto no caminho de `sim` (até `lookahead` m à frente,
## a menos de `lane` m da linha dela), ou NAN se o caminho está livre. Ignora as próprias.
func blocking_x(sim: BikeSim, skip: int, lookahead: float, lane: float) -> float:
	var best := INF
	var best_x := NAN
	var length := sim.track.length()
	for f in flames:
		if f.owner == skip or not f.on_track:
			continue
		var ahead := wrapf(f.s - sim.s, -length * 0.5, length * 0.5) * sim.direction
		if ahead < 0.0 or ahead > lookahead or absf(f.x - sim.x) > lane:
			continue
		if ahead < best:
			best = ahead
			best_x = f.x
	return best_x


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _rebuild() -> void:
	if not _dirty:
		return
	_grid.clear()
	for i in flames.size():
		var c := _cell(flames[i].pos)
		if not _grid.has(c):
			_grid[c] = []
		(_grid[c] as Array).append(i)
	_dirty = false
