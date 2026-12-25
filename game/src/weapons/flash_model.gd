class_name FlashModel
extends Node3D
## A granada de luz (ADR-151): uma esfera de aço em duas metades de placas parafusadas, com um fecho no topo e
## sulcos por onde a luz corre. Chega à mão apagada e entreaberta; a mão aperta, as metades travam e ela acende.
## `level` (1 a 5, quantas cartas dela há) muda só a cor e o desenho das linhas: o metal é sempre o mesmo.
## `loaded` falso: a mão está vazia. `flying`: já acesa e mais forte.

const RADIUS := 0.048
const MUZZLE := Vector3(0.0, 0.03, -0.04)
const TOP := 5
const LIGHTS: Array[Color] = [Color(1.0, 0.72, 0.24), Color(0.36, 1.0, 0.5), Color(0.2, 0.82, 1.0), Color(1.0, 0.24, 0.55), Color(0.62, 0.3, 1.0)]
const LINE := preload("res://src/fx/arming_line.gdshader")

const PRESS_AT := 0.48  ## s depois de pegar: a mão começa a apertar
const SQUEEZE_AT := 0.62  ## as metades travam e ela acende
const SWEEP := 0.16  ## s para a luz correr por todas as linhas
const AWAY := 0.75  ## s até a próxima chegar à mão
const OPEN := 0.0036  ## m entre cada metade e o meio, antes de apertar
const TILT := Vector3(0.02, 0.35, -0.34)  ## o cinto e o fecho à vista de quem olha de cima

signal pressed
signal lit_up

var loaded := true
var flying := false
var level := 1:
	set(value):
		value = clampi(value, 1, TOP)
		if value != level:
			level = value
			if _ball != null:
				_draw_lines()
				_show()
var dark := false:  ## carregada de antimatéria (ADR-152): luz violeta e um anel que gira em volta
	set(value):
		if value != dark:
			dark = value
			if _ball != null:
				_draw_lines()
				_show()
var lit := 0.0  ## 0 a 1: as linhas
var _ball: Node3D
var _halves: Array[Node3D] = []
var _lines: MeshInstance3D
var _mist: MeshInstance3D
var _wave: MeshInstance3D  ## o anel de luz que escapa quando ela arma
var _line_mat: ShaderMaterial
var _halo: ShaderMaterial
var _wave_mat: ShaderMaterial
var _t := 0.0  ## s com ela na mão
var _away := 0.0
var _clock := 0.0


func _ready() -> void:
	_ball = Node3D.new()
	_ball.rotation = TILT
	add_child(_ball)
	# O miolo escuro que aparece nas frestas.
	LowPoly.part(_ball, _globe(RADIUS * 0.9), AkiraKit.rubber())
	LowPoly.fuse(_ball)
	for way: float in [1.0, -1.0]:
		_halves.append(_half(way))
	_line_mat = ShaderMaterial.new()
	_line_mat.shader = LINE
	_line_mat.set_shader_parameter("radius", RADIUS)
	_halo = AkiraKit.halo(Color.WHITE)
	_wave_mat = AkiraKit.halo(Color.WHITE)
	_lines = AkiraKit.light(_ball, null, _line_mat)
	_mist = AkiraKit.light(_ball, null, _halo)
	_wave = AkiraKit.light(_ball, AkiraKit.tubes([_ring(0.0, 1.06)], 0.005), _wave_mat)
	_draw_lines()
	_show()


static func color_of(p_level: int) -> Color:
	return LIGHTS[clampi(p_level, 1, TOP) - 1]


## 0 a 1: quanto a mão aperta agora.
func squeeze() -> float:
	return smoothstep(PRESS_AT, SQUEEZE_AT, _t) * (1.0 - 0.75 * smoothstep(SQUEEZE_AT + 0.05, SQUEEZE_AT + 0.35, _t))


## 0 a 1: o tranco de quando ela acende.
func surge() -> float:
	return exp(-(_t - SQUEEZE_AT) * 8.0) if _t >= SQUEEZE_AT and not flying else 0.0


## A mão já tem uma?
func here() -> bool:
	return loaded and _away <= 0.0


func kick() -> void:
	_away = AWAY
	_t = 0.0
	_show()


func _process(delta: float) -> void:
	advance(delta, is_visible_in_tree())


## `held`: está na mão, à vista. Guardada, a ativação recomeça do zero.
func advance(delta: float, held: bool) -> void:
	_away = maxf(0.0, _away - delta)
	_clock += delta
	var was := _t
	_t = _t + delta if held and here() else 0.0
	if not flying:
		if was < PRESS_AT and _t >= PRESS_AT:
			pressed.emit()
		if was < SQUEEZE_AT and _t >= SQUEEZE_AT:
			lit_up.emit()
	_show()


func _show() -> void:
	if _ball == null:
		return
	_ball.visible = flying or here()
	if not _ball.visible:
		return
	var since := _t - SQUEEZE_AT
	var sweep := 1.0 if flying else clampf(since / SWEEP, 0.0, 1.0)
	lit = 1.5 if flying else sweep * (1.0 + 0.9 * exp(-maxf(0.0, since) * 4.5) + 0.12 * sin(_clock * 5.0))
	_line_mat.set_shader_parameter("sweep", sweep)
	_line_mat.set_shader_parameter("level", maxf(lit, 0.9))
	_halo.set_shader_parameter("level", lit * 0.85)
	_mist.visible = lit > 0.01
	# As metades fecham no aperto, e a luz as empurra um fio para fora.
	var gap := 0.0012 if flying else OPEN * (1.0 - smoothstep(PRESS_AT, SQUEEZE_AT - 0.03, _t)) + 0.0032 * surge()
	for i in 2:
		_halves[i].position.y = gap * (1.0 if i == 0 else -1.0)
	var wave := since / 0.32
	_wave.visible = not flying and wave > 0.0 and wave < 1.0
	if _wave.visible:
		_wave.scale = Vector3.ONE * (1.0 + 1.5 * sqrt(wave))
		_wave_mat.set_shader_parameter("level", 1.8 * (1.0 - wave))
		_wave.rotation = Vector3.ZERO
	elif dark and lit > 0.01:
		_wave.visible = true
		_wave.scale = Vector3.ONE * (1.22 + 0.04 * sin(_clock * 7.0))
		_wave.rotation = Vector3(0.5 + 0.35 * sin(_clock * 1.7), _clock * 2.0, 0.4)
		_wave_mat.set_shader_parameter("level", 1.5)


## Mais cartas: outra cor e mais linhas. 1: o cinto. 2 e 3: os meridianos. 4: os dois anéis. 5: o fecho também.
func _draw_lines() -> void:
	var r := 0.962
	var thin := [_ring(0.0, r)]
	if level >= 2:
		thin.append_array(_meridians(Vector3.BACK, r))
	if level >= 3:
		thin.append_array(_meridians(Vector3.RIGHT, r))
	if level >= 4:
		thin.append(_ring(deg_to_rad(CAP - 2.0), r))
		thin.append(_ring(-deg_to_rad(CAP - 2.0), r))
	if level >= 5:
		for way: float in [1.0, -1.0]:
			var seat := Vector3.UP * way * RADIUS * 1.045
			thin.append(AkiraKit.ring(seat, Vector3.RIGHT * 0.0125, Vector3.BACK * 0.0125, 20))
	_lines.mesh = AkiraKit.tubes(thin, 0.0021)
	_mist.mesh = AkiraKit.tubes(thin, 0.0085)
	for m: ShaderMaterial in [_line_mat, _halo, _wave_mat]:
		m.set_shader_parameter("tint", color_of(TOP if dark else level))


## Anel em volta da esfera: na latitude `lat`, ou no plano de `x` e `y`. `r`: × o raio.
static func _ring(lat: float, r: float, x: Vector3 = Vector3.RIGHT, y: Vector3 = Vector3.BACK) -> PackedVector3Array:
	return AkiraKit.ring(Vector3.UP * sin(lat) * RADIUS * r, x * cos(lat) * RADIUS * r, y * cos(lat) * RADIUS * r, 36)


## Os dois lados de um meridiano, de um fecho ao outro.
static func _meridians(side: Vector3, r: float) -> Array:
	var out := []
	for way: float in [1.0, -1.0]:
		var arc := PackedVector3Array()
		for k in 15:
			var a := deg_to_rad(lerpf(-CAP + 2.0, CAP - 2.0, k / 14.0))
			arc.append((Vector3.UP * sin(a) + side * way * cos(a)) * RADIUS * r)
		out.append(arc)
	return out


const SEAM := 3.6  ## graus de cada lado de um sulco
const CAP := 57.0  ## latitude em que as placas acabam e o fecho começa


## Meia esfera: quatro placas com moldura, rebaixo, parafusos e frisos, e o fecho no polo.
func _half(way: float) -> Node3D:
	var half := Node3D.new()
	_ball.add_child(half)
	var steel := LowPoly.material(Color(0.6, 0.62, 0.67), 0.55)
	var dark := LowPoly.material(Color(0.24, 0.25, 0.29), 0.5)
	var brass := LowPoly.material(Color(0.78, 0.6, 0.3), 0.5)
	for k in 4:
		var a := 90.0 * k + SEAM
		var b := 90.0 * (k + 1) - SEAM
		var mid := (a + b) * 0.5
		LowPoly.part(half, _slab(way, SEAM, CAP - 4.5, a, b, 0.9, 1.0), steel)
		# Moldura por cima da placa, e no meio um painel escuro de frisos.
		if k % 2 == 0:
			LowPoly.part(half, _slab(way, 16.0, 41.0, mid - 25.0, mid + 25.0, 0.99, 1.022), dark)
			for j in 3:
				LowPoly.part(half, _slab(way, 20.0 + 7.0 * j, 23.5 + 7.0 * j, mid - 19.0, mid + 19.0, 1.01, 1.04), steel)
		else:
			LowPoly.part(half, _slab(way, 12.0, 44.0, mid - 30.0, mid + 30.0, 0.99, 1.026), steel)
			LowPoly.part(half, _slab(way, 19.0, 37.0, mid - 17.0, mid + 17.0, 1.01, 1.034), dark)
			var hub := _dir(way * 28.0, mid)
			LowPoly.part(half, LowPoly.lathe(hub * RADIUS * 1.02, hub, PackedVector2Array([Vector2(0, 0.0072), Vector2(0.0022, 0.0072), Vector2(0.0022, 0.0048), Vector2(0.001, 0.0044), Vector2(0.001, 0.0)]), 12), brass)
		for lat: float in [9.0, 48.0]:
			for lon: float in [a + 5.5, b - 5.5] if lat < 20.0 else [a + 8.0, b - 8.0]:
				var n := _dir(way * lat, lon)
				LowPoly.part(half, LowPoly.bolt(n * RADIUS * 0.995, n, 0.0021, 0.0016), brass if k % 2 == 0 else dark)
	# O fecho: colar de aço, anel serrilhado e o botão rebaixado.
	var y := Vector3.UP * way
	var from := sin(deg_to_rad(CAP + 1.0)) * RADIUS
	var wide := cos(deg_to_rad(CAP + 1.0)) * RADIUS
	LowPoly.part(half, LowPoly.lathe(y * from * 0.93, y, PackedVector2Array([Vector2(0, wide * 1.02), Vector2(0.0042, wide), Vector2(0.0066, wide * 0.86), Vector2(0.0066, wide * 0.68), Vector2(0.0045, wide * 0.64), Vector2(0.0045, 0.0)]), 24), steel)
	for k in 12:
		var out := _dir(0.0, 30.0 * k + 15.0)
		LowPoly.part(half, LowPoly.box(y * (from * 0.93 + 0.0058) + out * wide * 0.83, Vector3(0.0024, 0.003, 0.0052), Basis(out.cross(y), y, -out * way)), dark)
	LowPoly.part(half, LowPoly.lathe(y * (from * 0.93 + 0.0045), y, PackedVector2Array([Vector2(0, 0.0104), Vector2(0.0028, 0.0104), Vector2(0.0036, 0.0088), Vector2(0.0024, 0.006), Vector2(0.0024, 0.0)]), 16), brass)
	LowPoly.fuse(half, [], AkiraKit.INK)
	return half


static func _dir(lat: float, lon: float) -> Vector3:
	var a := deg_to_rad(lat)
	var b := deg_to_rad(lon)
	return Vector3(cos(a) * cos(b), sin(a), cos(a) * sin(b))


static func _globe(r: float) -> ArrayMesh:
	var arc := PackedVector2Array()
	for k in 11:
		var a := PI * k / 10.0
		arc.append(Vector2(-cos(a) * r, sin(a) * r))
	return LowPoly.lathe(Vector3.ZERO, Vector3.RIGHT, arc, 18)


static var _slabs := {}


## Placa curva entre duas latitudes e duas longitudes (graus), de `low` a `high` (× o raio), com a borda chanfrada.
static func _slab(way: float, lat0: float, lat1: float, lon0: float, lon1: float, low: float, high: float) -> ArrayMesh:
	var key := [way, lat0, lat1, lon0, lon1, low, high]
	if _slabs.has(key):
		return _slabs[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var rows := maxi(1, ceili((lat1 - lat0) / 9.0))
	var cols := maxi(1, ceili((lon1 - lon0) / 9.0))
	var bevel := minf(1.5, (lat1 - lat0) * 0.2)
	var at := func(u: float, v: float, inset: float, r: float) -> Vector3:
		var lat := lerpf(lat0 + inset, lat1 - inset, v)
		var tight := inset / maxf(cos(deg_to_rad(lat)), 0.3)  # perto do polo um grau é mais curto
		return _dir(way * lat, lerpf(lon0 + tight, lon1 - tight, u)) * RADIUS * r
	var quad := func(p: Array, smooth: bool, out: Vector3) -> void:
		var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		var flip := n.dot(out) > 0.0
		if n.dot(out) < 0.0:
			n = -n
		for i: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
			st.set_normal((p[i] as Vector3).normalized() if smooth else n)
			st.add_vertex(p[i])
	for i in cols:
		for j in rows:
			var u0 := float(i) / cols
			var u1 := float(i + 1) / cols
			var v0 := float(j) / rows
			var v1 := float(j + 1) / rows
			var c: Vector3 = at.call((u0 + u1) * 0.5, (v0 + v1) * 0.5, 0.0, 1.0)
			quad.call([at.call(u0, v0, bevel, high), at.call(u1, v0, bevel, high), at.call(u1, v1, bevel, high), at.call(u0, v1, bevel, high)], true, c)
	var heart: Vector3 = at.call(0.5, 0.5, 0.0, 1.0)
	var chamfer := high - minf(0.02, (high - low) * 0.5)
	for side in 4:
		var n := cols if side < 2 else rows
		for i in n:
			var a := float(i) / n
			var b := float(i + 1) / n
			var e := float(side % 2)
			var p0 := Vector2(a, e) if side < 2 else Vector2(e, a)
			var p1 := Vector2(b, e) if side < 2 else Vector2(e, b)
			var edge: Vector3 = at.call((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5, 0.0, 1.0)
			var out := (edge - heart).normalized()
			for step: Array in [[bevel, high, 0.0, chamfer], [0.0, chamfer, 0.0, low]]:
				quad.call([at.call(p0.x, p0.y, step[0], step[1]), at.call(p1.x, p1.y, step[0], step[1]), at.call(p1.x, p1.y, step[2], step[3]), at.call(p0.x, p0.y, step[2], step[3])],
						false, out + edge.normalized() * 0.3)
	_slabs[key] = st.commit()
	return _slabs[key]
