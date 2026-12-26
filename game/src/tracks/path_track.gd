class_name PathTrack
extends RingTrack
## Pista plana de traçado livre (ADR-166): um polígono de cantos arredondados. A mesma interface do RingTrack
## (`s` ao longo, `x` lateral, + = fora), com curvas para os dois lados. As contas são feitas uma vez por
## traçado e ficam guardadas.

const STEP := 1.0  ## m entre amostras
const CELL := 4.0  ## m da grade que acha o trecho mais perto de um ponto

## [pontos, tangentes, curvatura, comprimento, passo, retas, grade] de cada traçado.
static var _plans := {}

var points := PackedVector2Array()
var ways := PackedVector2Array()
var bends := PackedFloat32Array()  ## 1/m, + = curva para dentro (o centro fica do lado de dentro)
var straights: Array[Vector2] = []  ## [começo, fim] em s
var _length := 0.0
var _step := STEP
var _near: Dictionary


## `corners`: Vector3(x, z, raio) em ordem; `start`: canto depois do qual fica o s = 0, a `ahead` m do fim da curva.
func _init(corners: PackedVector3Array, start: int, ahead: float, p_half_width: float, p_bank_start: float, p_bank_height: float) -> void:
	super(corners[0].z, p_half_width, p_bank_start, p_bank_height)
	var key := hash([corners, start, ahead])
	if not _plans.has(key):
		_plans[key] = _bake(corners, start, ahead)
	var plan: Array = _plans[key]
	points = plan[0]
	ways = plan[1]
	bends = plan[2]
	_length = plan[3]
	_step = plan[4]
	straights.assign(plan[5])
	_near = plan[6]


static func _bake(corners: PackedVector3Array, start: int, ahead: float) -> Array:
	# Anda com o lado de fora à direita: a volta é contra o relógio vista de cima (−z para cima).
	var c := Array(corners)
	var area := 0.0
	for i in c.size():
		var b: Vector3 = c[(i + 1) % c.size()]
		area += c[i].x * b.y - b.x * c[i].y
	if area > 0.0:
		c.reverse()
		start = c.size() - 1 - start
	var parts := []  # [comprimento, ponto, direção, curvatura]
	for k in c.size():
		var i := (start + k) % c.size()
		var at := Vector2(c[i].x, c[i].y)
		var before := Vector2(c[i - 1].x, c[i - 1].y)
		var after := Vector2(c[(i + 1) % c.size()].x, c[(i + 1) % c.size()].y)
		var way_in := (at - before).normalized()
		var way_out := (after - at).normalized()
		var turn := way_in.angle_to(way_out)
		var cut: float = c[i].z * tan(absf(turn) * 0.5)
		var next: Vector3 = c[(i + 1) % c.size()]
		var beyond: Vector3 = c[(i + 2) % c.size()]
		var next_cut := next.z * tan(absf(way_out.angle_to((Vector2(beyond.x, beyond.y) - after).normalized())) * 0.5)
		var line := at.distance_to(after) - cut - next_cut
		assert(line > 0.0, "curva não cabe no canto %d" % i)
		parts.append([c[i].z * absf(turn), at - way_in * cut, way_in, -signf(turn) / c[i].z])
		parts.append([line, at + way_out * cut, way_out, 0.0])
	var total := 0.0
	for p: Array in parts:
		total += p[0]
	var shift: float = parts[0][0] + ahead
	var count := roundi(total / STEP)
	var step := total / count
	var pts := PackedVector2Array()
	var dirs := PackedVector2Array()
	var curve := PackedFloat32Array()
	for i in count:
		var u := fposmod(i * step + shift, total)
		var j := 0
		while u >= float(parts[j][0]) and j < parts.size() - 1:
			u -= parts[j][0]
			j += 1
		var k: float = parts[j][3]
		var dir: Vector2 = parts[j][2]
		var p: Vector2 = parts[j][1]
		if k == 0.0:
			pts.append(p + dir * u)
			dirs.append(dir)
		else:
			var a := -k * u
			pts.append(p + (dir * sin(absf(a)) + dir.orthogonal() * -signf(a) * (1.0 - cos(a))) / absf(k))
			dirs.append(dir.rotated(a))
		curve.append(k)
	var lines: Array[Vector2] = []
	var from := -shift
	for p: Array in parts:
		if p[3] == 0.0:
			var a := fposmod(from, total)
			lines.append(Vector2(a, a + float(p[0])))
		from += p[0]
	lines.sort()
	return [pts, dirs, curve, total, step, lines, {}]


func length() -> float:
	return _length


func _frame(s: float) -> Array:
	var u := wrap_s(s) / _step
	var i := int(u)
	var n := points.size()
	var a := i % n
	var b := (i + 1) % n
	return [points[a].lerp(points[b], u - i), ways[a].lerp(ways[b], u - i).normalized()]


func angle_at(s: float) -> float:
	var t: Vector2 = _frame(s)[1]
	return atan2(t.x, -t.y)


func flat_to_world(s: float, x: float) -> Vector3:
	var f := _frame(s)
	var t: Vector2 = f[1]
	var p: Vector2 = f[0]
	return Vector3(p.x - t.y * x, height(x), p.y + t.x * x)


func tangent(s: float) -> Vector3:
	var t: Vector2 = _frame(s)[1]
	return Vector3(t.x, 0.0, t.y)


func outward(s: float) -> Vector3:
	var t: Vector2 = _frame(s)[1]
	return Vector3(-t.y, 0.0, t.x)


func bend_at(s: float) -> float:
	var u := wrap_s(s) / _step
	var i := int(u)
	return lerpf(bends[i % bends.size()], bends[(i + 1) % bends.size()], u - i)


func project(p: Vector3, _from: float = -1.0) -> Vector2:
	var at := Vector2(p.x, p.z)
	var cell := Vector2i((at / CELL).floor())
	var i: int = _near.get(cell, -1)
	if i < 0:
		i = _nearest((Vector2(cell) + Vector2(0.5, 0.5)) * CELL)
		_near[cell] = i
	var s := i * _step
	var f := _frame(s)
	for k in 4:
		var off: Vector2 = at - (f[0] as Vector2)
		var t: Vector2 = f[1]
		var along := off.dot(t)
		if absf(along) < 0.004:
			break
		s += clampf(along / maxf(1.0 + bend_at(s) * (off.y * t.x - off.x * t.y), 0.35), -6.0, 6.0)
		f = _frame(s)
	var way: Vector2 = f[1]
	var side: Vector2 = at - (f[0] as Vector2)
	return Vector2(wrap_s(s), side.y * way.x - side.x * way.y)


func _nearest(at: Vector2) -> int:
	var best := 0
	var best_d := INF
	for i in points.size():
		var d := points[i].distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = i
	return best


## A reta que tem `s`, ou o trecho reto mais perto dele.
func straight_near(s: float) -> Vector2:
	var best := straights[0]
	var best_d := INF
	for r in straights:
		var d := absf(wrapf((r.x + r.y) * 0.5 - s, -_length * 0.5, _length * 0.5)) - (r.y - r.x) * 0.5
		if d < best_d:
			best_d = d
			best = r
	return best
