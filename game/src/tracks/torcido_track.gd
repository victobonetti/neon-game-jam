class_name TorcidoTrack
extends RingTrack
## Universo Torcido (ADR-103): uma fita fechada no ar, entre os prédios, que sobe, desce, vira parede e
## teto e passa por cima dela mesma. A mesma interface do RingTrack (`s` ao longo, `x` lateral), só que
## tangente, lado e "para cima" são de três dimensões: a gravidade é a do asfalto, não a do mundo.
##
## Trechos, com `direction = +1`:
## - NORMAL: a reta de baixo do espelho, em pé;
## - PAREDE: a curva do velódromo; o chão vira parede e, na saída, teto;
## - TETO: a curva e a reta de cabeça para baixo, por cima da reta NORMAL (o ESPELHO);
## - MERGULHO: meio looping para baixo, do teto para o andar de baixo;
## - SUBIDA: passa por baixo de tudo e volta para a reta.
##
## O traçado sai de pontos de controle (`_plan`) por uma B-spline cúbica (curva sem quinas) e fica
## guardado em amostras de `STEP` m, as mesmas da malha do piso: o que se vê é onde a roda anda.

const STEP := 2.0  ## m entre amostras
const GAP := 12.0  ## m entre pontos de controle
const BASE := 60.0  ## m da reta NORMAL
const MIRROR := 15.0  ## m entre o chão e o teto no espelho
const TURN := 42.0  ## m de raio das curvas
const DIVE := 27.0  ## m de raio do mergulho
const REACH := 55.0  ## m das retas para cada lado do meio
const PULL := 10.0  ## m/s²: o que sobra da gravidade de verdade ao longo da rua
const ZONES := {&"normal": "NORMAL", &"parede": "PAREDE", &"teto": "TETO", &"mergulho": "MERGULHO", &"subida": "SUBIDA"}

var points := PackedVector3Array()  ## linha central
var tangents := PackedVector3Array()
var rights := PackedVector3Array()
var ups := PackedVector3Array()
var zones: Array = []  ## [começo em s, id], em ordem
var _length := 0.0
var _step := STEP

static var _baked: Array = []  ## o traçado é sempre o mesmo: conta feita uma vez


func _init() -> void:
	super(TURN, 10.0, 10.0, 0.0)
	twisted = true
	if _baked.is_empty():
		_bake()
		_baked = [points, tangents, rights, ups, _length, _step, zones]
	else:
		points = _baked[0]
		tangents = _baked[1]
		rights = _baked[2]
		ups = _baked[3]
		_length = _baked[4]
		_step = _baked[5]
		zones = _baked[6]


# --- Traçado -------------------------------------------------------------------------------------

## Pontos de controle: [posição, para cima].
static func _plan() -> Array:
	var out := []
	var top := BASE + MIRROR
	# Reta NORMAL, para −z.
	_line(out, Vector3(0, BASE, REACH), Vector3(0, BASE, -REACH), Vector3.UP, Vector3.UP)
	for p: Array in out:  # um vale no meio da reta
		p[0].y -= 5.0 * pow(cos((p[0] as Vector3).z / REACH * PI * 0.5), 2.0)
	# PAREDE: meia-volta para a direita, subindo; o "para cima" tomba para o centro da curva.
	var n := roundi(PI * TURN / GAP)
	for i in range(1, n + 1):
		var k := float(i) / n
		var a := PI * k
		var out_dir := Vector3(-cos(a), 0.0, -sin(a))
		var roll := PI * 0.5 * smoothstep(0.2, 0.62, k)
		out.append([Vector3(TURN, BASE + 20.0 * smoothstep(0.25, 1.0, k), -REACH) + out_dir * TURN, Vector3.UP * cos(roll) - out_dir * sin(roll)])
	# Da parede para o TETO, de volta para +z.
	var m := roundi(2.0 * REACH / GAP)
	for i in range(1, m + 1):
		var k := float(i) / m
		var roll := PI * 0.5 * (1.0 + smoothstep(0.1, 0.95, k))
		out.append([Vector3(2.0 * TURN, lerpf(BASE + 20.0, top + 9.0, k), lerpf(-REACH, REACH, k)), Vector3.UP * cos(roll) + Vector3.LEFT * sin(roll)])
	# TETO: a curva de cabeça para baixo.
	for i in range(1, n + 1):
		var k := float(i) / n
		var a := PI * k
		out.append([Vector3(TURN + cos(a) * TURN, top + 9.0 * (1.0 - smoothstep(0.0, 1.0, k)), REACH + sin(a) * TURN), Vector3.DOWN])
	# ESPELHO: por cima da reta NORMAL, até passar do começo da parede.
	var end := -REACH - 22.0
	_line(out, Vector3(0, top, REACH), Vector3(-12.0, top, end), Vector3.DOWN, Vector3.DOWN, true)
	# MERGULHO: meio looping para baixo.
	var d := roundi(PI * DIVE / GAP)
	for i in range(1, d + 1):
		var a := PI * i / d
		var center := Vector3(-12.0, top - DIVE, end)
		var spoke := Vector3(0.0, cos(a), -sin(a))
		out.append([center + spoke * DIVE, -spoke])
	# SUBIDA: por baixo de tudo, abrindo para fora, e a última curva.
	var low := top - 2.0 * DIVE
	var side := 30.0
	var far := Vector3(-2.0 * side, 0.0, REACH)
	var p := roundi((REACH - end) / GAP)
	for i in range(1, p + 1):
		var k := float(i) / p
		var w := smoothstep(0.0, 1.0, k)
		out.append([Vector3(lerpf(-12.0, far.x, w), lerpf(low, BASE - 9.0, w), lerpf(end, REACH, k)), (Vector3.UP + Vector3.RIGHT * 0.25 * sin(PI * w)).normalized()])
	var q := roundi(PI * side / GAP)
	for i in range(1, q):
		var k := float(i) / q
		var a := PI * k
		var out_dir := Vector3(-cos(a), 0.0, sin(a))
		out.append([Vector3(-side, lerpf(BASE - 9.0, BASE, smoothstep(0.0, 1.0, k)), REACH) + out_dir * side, (Vector3.UP - out_dir * 0.55 * sin(a)).normalized()])
	return out


static func _line(out: Array, a: Vector3, b: Vector3, up_a: Vector3, up_b: Vector3, skip_first: bool = false) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / GAP))
	for i in range(1 if skip_first else 0, n + 1):
		var k := float(i) / n
		out.append([a.lerp(b, k), up_a.lerp(up_b, k).normalized()])


func _bake() -> void:
	var plan := _plan()
	var n := plan.size()
	const FINE := 24
	var pos := PackedVector3Array()
	var up := PackedVector3Array()
	for i in n:
		for j in FINE:
			var t := float(j) / FINE
			var w := [pow(1.0 - t, 3.0) / 6.0, (3.0 * t * t * t - 6.0 * t * t + 4.0) / 6.0, (-3.0 * t * t * t + 3.0 * t * t + 3.0 * t + 1.0) / 6.0, t * t * t / 6.0]
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			for k in 4:
				a += (plan[(i + k) % n][0] as Vector3) * float(w[k])
				b += (plan[(i + k) % n][1] as Vector3) * float(w[k])
			pos.append(a)
			up.append(b)
	var total := 0.0
	var at := PackedFloat32Array([0.0])
	for i in pos.size():
		total += pos[i].distance_to(pos[(i + 1) % pos.size()])
		at.append(total)
	_length = total
	var count := roundi(total / STEP)
	_step = total / count
	var j := 0
	for i in count:
		var want := i * _step
		while at[j + 1] < want:
			j += 1
		var k := (want - at[j]) / maxf(at[j + 1] - at[j], 0.0001)
		points.append(pos[j].lerp(pos[(j + 1) % pos.size()], k))
		ups.append(up[j].lerp(up[(j + 1) % pos.size()], k))
	for i in count:
		var t := (points[(i + 1) % count] - points[posmod(i - 1, count)]).normalized()
		var r := t.cross(ups[i]).normalized()
		tangents.append(t)
		rights.append(r)
		ups[i] = r.cross(t).normalized()
	_find_zones()


## Os nomes dos trechos saem da própria fita: para onde ela aponta e quanto sobe.
func _find_zones() -> void:
	var last := &""
	for i in points.size():
		var id := _zone_of(i)
		if id != last:
			zones.append([i * _step, id])
			last = id
	if zones.size() > 1 and zones[0][1] == last:
		zones[0][0] = float(zones[-1][0]) - _length
		zones.pop_back()


func _zone_of(i: int) -> StringName:
	var climb := tangents[i].y
	if climb < -0.35:
		return &"mergulho"
	var up := ups[i].y
	if up < -0.55:
		return &"teto"
	if up < 0.62:
		return &"parede" if i * _step < _length * 0.6 else &"mergulho"
	return &"subida" if i * _step > _length * 0.6 and i * _step < _length - 40.0 else &"normal"


func zone_at(s: float) -> StringName:
	var u := wrap_s(s)
	var out: StringName = zones[-1][1]
	for z: Array in zones:
		if u >= float(z[0]):
			out = z[1]
	return out


# --- Interface da pista --------------------------------------------------------------------------

func length() -> float:
	return _length


func height(_x: float) -> float:
	return 0.0


func slope(_x: float) -> float:
	return 0.0


func _at(list: PackedVector3Array, s: float) -> Vector3:
	var u := wrap_s(s) / _step
	var i := int(u)
	var n := points.size()
	return list[i % n].lerp(list[(i + 1) % n], u - i)


func angle_at(s: float) -> float:
	var t := tangent(s)
	return atan2(t.x, -t.z)


func flat_to_world(s: float, x: float) -> Vector3:
	var u := wrap_s(s) / _step
	var i := int(u)
	var n := points.size()
	var a := i % n
	var b := (i + 1) % n
	return (points[a] + rights[a] * x).lerp(points[b] + rights[b] * x, u - i)


func tangent(s: float) -> Vector3:
	return _at(tangents, s).normalized()


func outward(s: float) -> Vector3:
	return _at(rights, s).normalized()


func surface_normal(s: float, _x: float) -> Vector3:
	return _at(ups, s).normalized()


func up_at(s: float) -> Vector3:
	return _at(ups, s).normalized()


## O que sobra da gravidade do mundo na rua: (ao longo de +s, para +x), em m/s².
func pull_at(s: float) -> Vector2:
	return Vector2(-tangent(s).y, -outward(s).y) * PULL


## Ponto do mundo → (s, x). Onde a fita passa por cima dela mesma há mais de uma resposta: `near`
## (o `s` de antes) diz em qual andar procurar; sem ele, vale o andar mais perto.
func project(p: Vector3, near: float = -1.0) -> Vector2:
	var n := points.size()
	var best := 0
	var best_d := INF
	if near >= 0.0:
		var middle := int(wrap_s(near) / _step)
		for k in range(-14, 15):
			var i := posmod(middle + k, n)
			var d := points[i].distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = i
	else:
		for i in range(0, n, 3):
			var d := points[i].distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = i
		var middle := best
		for k in range(-2, 3):
			var i := posmod(middle + k, n)
			var d := points[i].distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = i
	var s := wrap_s(best * _step + clampf((p - points[best]).dot(tangents[best]), -_step, _step))
	return Vector2(s, (p - _at(points, s)).dot(outward(s)))


## Altura de `p` sobre o asfalto do andar `s`.
func over(p: Vector3, s: float) -> float:
	return (p - _at(points, s)).dot(up_at(s))


## O caminho de `from` a `to` atravessa um piso? (balas e foguetes)
func blocks(from: Vector3, to: Vector3) -> bool:
	var a := project(from)
	var b := project(to, a.x)
	if absf(b.y) > half_width + 0.5:
		return false
	return over(from, a.x) * over(to, b.x) <= 0.0 and absf(over(from, a.x)) < from.distance_to(to) + 0.5
