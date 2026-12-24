extends Node3D
## O BLINDADO (ADR-68, refeito no ADR-116): picape-cunha de aço escovado virada carro de guerra. O casco são
## planos dobrados (`STATIONS`), e tudo o mais fica por cima: aríete em V com listras, viseira de elmo no lugar
## da grade, chapas aparafusadas que CAEM conforme ele apanha, molas e eixos à mostra, cubos com lâmina de
## biga, chaminés e a TORRE de dois canos, no lugar em que a zona do "capacete" cai (`truck_boss.gd`).
## Mesma interface que o RivalModel usa no rival_bike.gd (show_lance, knock, flash, set_damage...).
## Origem no chão, −Z à frente.

const INK := Color(0.12, 0.02, 0.02)  ## contorno visto de longe
## Seções do casco, da frente para trás: z e quatro pontos (x, y) do lado direito, de baixo para cima:
## soleira, cintura, ombro e beira do teto.
const STATIONS := [
	[-3.0, Vector2(0.92, 0.78), Vector2(1.0, 1.02), Vector2(0.95, 1.13), Vector2(0.88, 1.16)],
	[-2.72, Vector2(1.08, 0.62), Vector2(1.18, 1.05), Vector2(1.08, 1.25), Vector2(0.97, 1.29)],
	[-1.5, Vector2(1.1, 0.6), Vector2(1.2, 1.15), Vector2(1.09, 1.45), Vector2(0.93, 1.66)],
	[-0.45, Vector2(1.1, 0.6), Vector2(1.2, 1.2), Vector2(1.06, 1.62), Vector2(0.8, 2.08)],
	[0.95, Vector2(1.1, 0.6), Vector2(1.2, 1.22), Vector2(1.07, 1.56), Vector2(0.86, 1.92)],
	[2.85, Vector2(1.06, 0.7), Vector2(1.16, 1.25), Vector2(1.06, 1.46), Vector2(0.94, 1.62)],
	[3.05, Vector2(0.98, 0.82), Vector2(1.1, 1.2), Vector2(1.0, 1.4), Vector2(0.9, 1.52)],
]
const WHEEL := 0.56  ## raio
const WHEEL_X := 1.13
const WHEEL_Z := 1.95
const TURRET_AT := Vector3(0.0, 2.02, 0.05)
const TURRET_SIZE := 1.25
const MUZZLE := Vector3(0.0, 0.28, -1.2)  ## no espaço da torre
const PLATE_LOSS: Array[float] = [0.2, 0.34, 0.48, 0.62, 0.76]  ## vida perdida em que cada chapa cai

static var _panels := {}
static var _flash_shader: Shader

var palette := {"white": Color(0.62, 0.64, 0.66), "blue": Color(0.9, 0.12, 0.1), "navy": Color(0.08, 0.08, 0.09), "gold": Color(1.0, 0.3, 0.2)}
var style: StringName = &"blindado"
var sim: BikeSim
var motion := TruckMotion.new()
var lance_pivot := Node3D.new()  ## a interface do rival espera uma; o blindado não tem lança
var turret: Node3D
var plates: Array[Node3D] = []  ## as que ainda estão no lugar, na ordem em que caem
var _chassis := Node3D.new()
var _body: Node3D
var _wheels: Array[Node3D] = []  ## frente esquerda, frente direita, trás esquerda, trás direita
var _antennas: Array[Node3D] = []
var _spike_mat: ShaderMaterial
var _stack_mat: ShaderMaterial
var _eye: StandardMaterial3D
var _flash_mat: ShaderMaterial
var _flash := 0.0
var _hop := 0.0  ## 0 a 1: passando por cima de alguém
var _knock := 0.0
var _muzzle_flash: MuzzleFlash
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _steam: Array[CPUParticles3D] = []
var _time := 0.0
var _overdrive := false
var _whip := Vector2.ZERO  ## antenas: ângulo e velocidade
var _steel: Material
var _gun: Material  ## aço escuro
var _dark: Material
var _glass: Material
var _chrome: Material
var _red: Material


func _ready() -> void:
	_steel = LowPoly.material(palette.white, 0.35, 0.0, LowPoly.Finish.PAINT)
	_gun = LowPoly.material((palette.white as Color) * Color(0.42, 0.42, 0.46), 0.6)
	_dark = LowPoly.material(palette.navy, 0.4)
	_glass = LowPoly.material(Color(0.04, 0.05, 0.08), 0.9)
	_chrome = LowPoly.material(Color(0.6, 0.61, 0.66), 0.9)
	_red = LowPoly.material(palette.blue, 0.0, 2.6)
	_spike_mat = LowPoly.hot(Color(0.8, 0.82, 0.85), 0.95)
	_stack_mat = LowPoly.hot(Color(0.3, 0.29, 0.3), 0.8)
	add_child(lance_pivot)
	add_child(_chassis)
	_body = Node3D.new()
	_chassis.add_child(_body)
	_build_under()
	_build_hull()
	_build_front()
	_build_cabin()
	_build_sides()
	_build_bed()
	_build_rear()
	_build_plates()
	_build_turret()
	_smoke = ImpactFx.smoke(self, Vector3(0, 1.5, -1.8))
	_sparks = ImpactFx.sparks(self, Vector3(0, 0.9, 1.5))
	LowPoly.fuse(_body, [], INK)
	LowPoly.fuse(turret, [], INK)
	for p in plates:
		LowPoly.fuse(p, [], INK)
	_add_flash_overlay(self)
	GroundShadow.attach(self, Vector2(3.3, 7.6), Color(1.0, 0.25, 0.15))


# --- Construção ----------------------------------------------------------------------------------

## Ponto da lataria: `z` ao longo do carro e `row` de 0 (soleira) a 3 (beira do teto), do lado `side`.
static func skin(side: float, z: float, row: float) -> Vector3:
	var i := 0
	while i < STATIONS.size() - 2 and z > float(STATIONS[i + 1][0]):
		i += 1
	var k := inverse_lerp(float(STATIONS[i][0]), float(STATIONS[i + 1][0]), z)
	var r := clampi(int(row), 0, 2)
	var a := (STATIONS[i][1 + r] as Vector2).lerp(STATIONS[i][2 + r], row - r)
	var b := (STATIONS[i + 1][1 + r] as Vector2).lerp(STATIONS[i + 1][2 + r], row - r)
	var p := a.lerp(b, k)
	return Vector3(side * p.x, p.y, z)


## Chapa com espessura sobre a lataria: `outline` em (z, fileira).
func _patch(on: Node3D, side: float, outline: Array, mat: Material, lift: float = 0.02, thick: float = 0.03) -> void:
	var pts := PackedVector3Array()
	for p: Vector2 in outline:
		pts.append(skin(side, p.x, p.y))
	LowPoly.part(on, _panel(pts, Vector3(side, 0.2, 0.0), lift, thick), mat)


## Polígono no espaço, com a borda chanfrada: a face sai `lift` m para o lado de `out`.
static func _panel(pts: PackedVector3Array, out: Vector3, lift: float, thick: float) -> ArrayMesh:
	var key := [pts, out, lift, thick]
	if _panels.has(key):
		return _panels[key]
	var n := pts.size()
	var normal := Vector3.ZERO
	var mid := Vector3.ZERO
	for i in n:
		normal += pts[i].cross(pts[(i + 1) % n])
		mid += pts[i] / n
	normal = normal.normalized()
	if normal.dot(out) < 0.0:
		normal = -normal
	var st := _begin()
	var bevel := minf(0.018, thick * 0.6)
	var top := PackedVector3Array()
	var rim := PackedVector3Array()
	var low := PackedVector3Array()
	for p in pts:
		var inward := (mid - p).normalized() * bevel
		top.append(p + inward + normal * lift)
		rim.append(p + normal * (lift - bevel * 0.7))
		low.append(p + normal * (lift - thick))
	for i in n:
		var j := (i + 1) % n
		_face(st, top[i], top[j], mid + normal * lift, normal)
		var away := ((pts[i] + pts[j]) * 0.5 - mid).normalized()
		_quad(st, top[i], top[j], rim[j], rim[i], (away + normal).normalized())
		_quad(st, rim[i], rim[j], low[j], low[i], away)
	st.generate_normals()
	st.index()  # `fuse` só junta malhas indexadas
	_panels[key] = st.commit()
	return _panels[key]


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	st.set_smooth_group(-1)  # chapa dobrada: cada face com o seu brilho
	return st


## Triângulo com a frente para `out`, seja qual for a ordem dos pontos.
static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if Plane(a, b, c).normal.dot(out) < 0.0:
		var keep := b
		b = c
		c = keep
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	_face(st, a, b, c, out)
	_face(st, a, c, d, out)


## Eixos, diferenciais, molas, amortecedores e o assoalho.
func _build_under() -> void:
	var under := Node3D.new()
	_chassis.add_child(under)
	for z: float in [-WHEEL_Z, WHEEL_Z]:
		LowPoly.part(under, LowPoly.frustum(Vector3(-WHEEL_X, WHEEL, z), Vector3(WHEEL_X, WHEEL, z), 0.075, 0.075, 8), _dark)
		LowPoly.part(under, LowPoly.lathe(Vector3(-0.2, WHEEL, z), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0.08), Vector2(0.08, 0.2), Vector2(0.32, 0.2), Vector2(0.4, 0.08)]), 14), _gun)
		for side: float in [-1.0, 1.0]:
			LowPoly.part(under, LowPoly.coil(Vector3(side * 0.74, WHEEL + 0.05, z), Vector3(side * 0.7, 1.12, z), 0.095, 0.018, 5.0), _red_paint())
			LowPoly.part(under, LowPoly.frustum(Vector3(side * 0.74, WHEEL, z + 0.24), Vector3(side * 0.62, 1.15, z + 0.12), 0.045, 0.035, 8), _chrome)
			LowPoly.part(under, LowPoly.frustum(Vector3(side * 0.72, WHEEL - 0.04, z), Vector3(side * 0.5, 0.66, z * 0.45), 0.04, 0.05, 6), _gun)  # braço
			var wheel := Node3D.new()
			wheel.position = Vector3(side * WHEEL_X, WHEEL, z)
			_chassis.add_child(wheel)
			var tyre := Node3D.new()
			wheel.add_child(tyre)
			_wheel(tyre, side)
			_wheels.append(wheel)
	LowPoly.fuse(under, [], INK)


func _red_paint() -> Material:
	return LowPoly.material((palette.blue as Color).darkened(0.35), 0.3)


## Pneu de lama com garras, aro fundo, porcas e a lâmina de biga no cubo.
func _wheel(wheel: Node3D, side: float) -> void:
	var rubber := LowPoly.material(Color(0.05, 0.05, 0.06))
	var tyre := LowPoly.material(Color(0.055, 0.055, 0.06), 0.0, 0.0, LowPoly.Finish.TYRE)
	var r := WHEEL
	LowPoly.part(wheel, LowPoly.lathe(Vector3.ZERO, Vector3.RIGHT, PackedVector2Array([Vector2(-0.18, r - 0.22), Vector2(-0.205, r - 0.13), Vector2(-0.19, r - 0.05), Vector2(-0.14, r - 0.02), Vector2(0.14, r - 0.02), Vector2(0.19, r - 0.05), Vector2(0.205, r - 0.13), Vector2(0.18, r - 0.22)]), 28), tyre)
	for k in 16:
		var b := Basis(Vector3.RIGHT, TAU * k / 16.0)
		for half: float in [-1.0, 1.0]:
			LowPoly.part(wheel, LowPoly.box(b * Vector3(half * 0.1, r - 0.012, half * 0.04), Vector3(0.19, 0.04, 0.09), b * Basis(Vector3.UP, 0.45 * half)), rubber)
	LowPoly.part(wheel, LowPoly.lathe(Vector3.ZERO, Vector3(side, 0, 0), PackedVector2Array([Vector2(0.18, r - 0.21), Vector2(0.195, r - 0.22), Vector2(0.195, r - 0.25), Vector2(0.1, r - 0.28), Vector2(0.09, 0.13), Vector2(0.15, 0.12), Vector2(0.16, 0.1), Vector2(0.16, 0)]), 24), _dark)
	for k in 6:
		var a := TAU * k / 6.0
		LowPoly.part(wheel, LowPoly.bolt(Vector3(side * 0.155, sin(a) * 0.085, cos(a) * 0.085), Vector3(side, 0, 0), 0.02, 0.035), _chrome)
		LowPoly.part(wheel, LowPoly.box(Vector3(side * 0.145, sin(a) * 0.21, cos(a) * 0.21), Vector3(0.06, 0.07, 0.18), Basis(Vector3.RIGHT, -a)), _steel)
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		LowPoly.part(wheel, LowPoly.bolt(Vector3(side * 0.192, sin(a) * (r - 0.235), cos(a) * (r - 0.235)), Vector3(side, 0, 0), 0.014, 0.014), _chrome)
	LowPoly.part(wheel, LowPoly.lathe(Vector3(side * 0.16, 0, 0), Vector3(side, 0, 0), PackedVector2Array([Vector2(0, 0.075), Vector2(0.06, 0.07), Vector2(0.09, 0.05), Vector2(0.3, 0.0)]), 8), _chrome)
	for k in 3:
		var b := Basis(Vector3.RIGHT, TAU * k / 3.0)
		LowPoly.part(wheel, LowPoly.plate(PackedVector2Array([Vector2(0.0, -0.03), Vector2(0.17, 0.0), Vector2(0.0, 0.03)]), 0.012, 0.004, Transform3D(b * LowPoly.SIDE, Vector3(side * 0.24, 0, 0) + b * Vector3(0, 0.0, 0.04))), _chrome)
	LowPoly.fuse(wheel, [], INK)


## O casco: planos entre as seções, espelhados.
func _build_hull() -> void:
	LowPoly.part(_body, _hull(), _steel)


static func _hull() -> ArrayMesh:
	var key := [&"hull"]
	if not _panels.has(key):
		var st := _begin()
		for i in STATIONS.size() - 1:
			for side: float in [-1.0, 1.0]:
				for r in range(1, 4):
					var a := _corner(i, r, side)
					var b := _corner(i + 1, r, side)
					_quad(st, a, b, _corner(i + 1, r + 1, side), _corner(i, r + 1, side), Vector3(side, 0.4, 0.0))
			_quad(st, _corner(i, 4, -1.0), _corner(i, 4, 1.0), _corner(i + 1, 4, 1.0), _corner(i + 1, 4, -1.0), Vector3.UP)
			_quad(st, _corner(i, 1, -1.0), _corner(i, 1, 1.0), _corner(i + 1, 1, 1.0), _corner(i + 1, 1, -1.0), Vector3.DOWN)
		for end: int in [0, STATIONS.size() - 1]:
			var out := Vector3.FORWARD if end == 0 else Vector3.BACK
			for r in range(1, 4):
				_quad(st, _corner(end, r, -1.0), _corner(end, r, 1.0), _corner(end, r + 1, 1.0), _corner(end, r + 1, -1.0), out)
		st.generate_normals()
		st.index()  # `fuse` só junta malhas indexadas
		_panels[key] = st.commit()
	return _panels[key]


static func _corner(i: int, r: int, side: float) -> Vector3:
	var p: Vector2 = STATIONS[i][r]
	return Vector3(side * p.x, p.y, STATIONS[i][0])


## Aríete em V com listras e espinhos, viseira de elmo, guincho e faróis em cacho.
func _build_front() -> void:
	var yellow := LowPoly.material(Color(0.8, 0.55, 0.08), 0.15)
	for side: float in [-1.0, 1.0]:
		# Lâmina do aríete: do bico, no meio, para trás.
		var tip := Vector3(0, 0.62, -3.86)
		var end := Vector3(side * 1.36, 0.62, -3.18)
		var along := end - tip
		var out := Vector3(side * 0.45, 0.1, -1.0).normalized()
		var tall := Vector3(0, 0.34, 0.1)
		LowPoly.part(_body, _panel(PackedVector3Array([tip - tall, end - tall, end + tall * 0.8, tip + tall]), out, 0.05, 0.1), _gun)
		LowPoly.part(_body, _panel(PackedVector3Array([tip + tall * 0.86, end + tall * 0.66, end + tall * 0.9, tip + tall * 1.12]), out, 0.08, 0.1), _steel)
		LowPoly.part(_body, _panel(PackedVector3Array([tip - tall * 1.1, end - tall * 1.1, end - tall * 0.84, tip - tall * 0.84]), out, 0.08, 0.1), _steel)
		for k in 4:  # listras de aviso
			var a := tip + along * (0.14 + k * 0.22)
			var b := a + along * 0.1
			var skew := along * 0.09
			LowPoly.part(_body, _panel(PackedVector3Array([a - tall * 0.78, b - tall * 0.78, b + tall * 0.62 + skew, a + tall * 0.62 + skew]), out, 0.062, 0.02), yellow)
		for k in 5:  # espinhos e parafusos
			var p := tip + along * (0.08 + k * 0.215) + tall * 0.96 + out * 0.06
			LowPoly.part(_body, LowPoly.frustum(p, p + out * 0.36 + Vector3(0, 0.04, 0), 0.062, 0.0, 6), _spike_mat)
			LowPoly.part(_body, LowPoly.bolt(tip + along * (0.18 + k * 0.19) - tall * 0.97 + out * 0.085, out, 0.024, 0.02), _chrome)
		LowPoly.part(_body, LowPoly.frustum(Vector3(side * 0.62, 0.66, -2.85), Vector3(side * 0.7, 0.62, -3.42), 0.07, 0.06, 8), _dark)  # longarinas
		LowPoly.part(_body, LowPoly.frustum(Vector3(side * 0.98, 0.9, -2.8), Vector3(side * 1.1, 0.74, -3.2), 0.045, 0.045, 8), _dark)
		# Faróis: dois redondos fundos por lado, com aro e grade.
		for k in 2:
			var at := Vector3(side * (0.5 + k * 0.27), 1.045, -3.02)
			LowPoly.part(_body, LowPoly.lathe(at, Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.12), Vector2(0.07, 0.12), Vector2(0.075, 0.1), Vector2(0.03, 0.09), Vector2(0.03, 0)]), 18), _dark)
			LowPoly.part(_body, LowPoly.lathe(at + Vector3(0, 0, -0.032), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.086), Vector2(0.008, 0.07), Vector2(0.014, 0)]), 16), _lamp())
			for g: float in [-0.04, 0.04]:
				LowPoly.part(_body, LowPoly.box(at + Vector3(g, 0, -0.075), Vector3(0.012, 0.2, 0.012)), _dark)
		LowPoly.part(_body, LowPoly.lathe(Vector3(side * 0.9, 0.86, -3.0), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.05), Vector2(0.03, 0.05), Vector2(0.03, 0)]), 12), _red)
	# Viseira de elmo: a fresta acesa no capô e os respiros em pé embaixo.
	var hood := func(x: float, z: float) -> Vector3:
		return Vector3(x, lerpf(1.29, 1.66, inverse_lerp(-2.72, -1.5, z)), z)
	LowPoly.part(_body, _panel(PackedVector3Array([hood.call(-0.86, -2.66), hood.call(0.86, -2.66), hood.call(0.84, -2.3), hood.call(-0.84, -2.3)]), Vector3.UP, 0.012, 0.02), _dark)
	_eye = LowPoly.material(Color(1.0, 0.98, 0.92), 0.0, 4.0)
	LowPoly.part(_body, LowPoly.box(Vector3(0, 1.235, -2.87), Vector3(1.86, 0.05, 0.06), Basis(Vector3.RIGHT, 0.44)), _eye)
	LowPoly.part(_body, LowPoly.box(Vector3(0, 1.3, -2.83), Vector3(1.98, 0.035, 0.16), Basis(Vector3.RIGHT, 0.44)), _gun)
	for k in 9:
		LowPoly.part(_body, LowPoly.box(hood.call(-0.72 + k * 0.18, -2.48) + Vector3(0, 0.02, 0), Vector3(0.05, 0.035, 0.3), Basis(Vector3.RIGHT, -0.3)), _gun)
	LowPoly.part(_body, _panel(PackedVector3Array([Vector3(-0.34, 0.92, -3.0), Vector3(0.34, 0.92, -3.0), Vector3(0.26, 1.13, -3.0), Vector3(-0.26, 1.13, -3.0)]), Vector3.FORWARD, 0.02, 0.03), _dark)
	for k in 5:
		LowPoly.part(_body, LowPoly.box(Vector3(-0.2 + k * 0.1, 1.02, -3.03), Vector3(0.035, 0.17, 0.03)), _steel)
	# Guincho com cabo e ganchos.
	LowPoly.part(_body, LowPoly.lathe(Vector3(-0.3, 0.8, -3.14), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0.11), Vector2(0.04, 0.11), Vector2(0.05, 0.075), Vector2(0.55, 0.075), Vector2(0.56, 0.11), Vector2(0.6, 0.11)]), 14), _dark)
	LowPoly.part(_body, LowPoly.coil(Vector3(-0.24, 0.8, -3.14), Vector3(0.24, 0.8, -3.14), 0.085, 0.012, 14.0), _chrome)


func _lamp() -> Material:
	if _lamp_mat == null:
		_lamp_mat = LowPoly.material(Color(1.0, 0.95, 0.82), 0.0, 3.0)
	return _lamp_mat


var _lamp_mat: Material


## Para-brisa atrás de persianas de aço, janelas de fresta, barra de faróis, escotilha e antenas.
func _build_cabin() -> void:
	var glass := func(x: float, z: float) -> Vector3:
		return Vector3(x, lerpf(1.66, 2.08, inverse_lerp(-1.5, -0.45, z)), z)
	LowPoly.part(_body, _panel(PackedVector3Array([glass.call(-0.84, -1.42), glass.call(0.84, -1.42), glass.call(0.74, -0.55), glass.call(-0.74, -0.55)]), Vector3(0, 1, -0.4), 0.012, 0.02), _glass)
	var tilt := Basis(Vector3.RIGHT, -atan2(0.42, 1.05))
	for k in 5:
		LowPoly.part(_body, LowPoly.box(glass.call(0.0, -1.34 + k * 0.18) + Vector3(0, 0.055, 0), Vector3(1.72 - k * 0.045, 0.022, 0.13), tilt * Basis(Vector3.RIGHT, 0.8)), _steel if k % 2 == 0 else _gun)
	LowPoly.part(_body, LowPoly.box(glass.call(0.0, -1.0) + Vector3(0, 0.03, 0), Vector3(1.2, 0.012, 0.02), tilt), _red)  # alguém olhando lá dentro
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_body, LowPoly.box(glass.call(side * 0.83, -0.98) + Vector3(0, 0.05, 0), Vector3(0.09, 0.07, 0.98), tilt * Basis(Vector3.UP, side * 0.09)), _gun)
		# Janela de fresta, com a pálpebra de aço.
		_patch(_body, side, [Vector2(-1.05, 2.15), Vector2(0.55, 2.15), Vector2(0.45, 2.82), Vector2(-0.52, 2.82)], _glass, 0.01, 0.02)
		_patch(_body, side, [Vector2(-1.12, 2.1), Vector2(0.62, 2.1), Vector2(0.62, 2.32), Vector2(-0.98, 2.32)], _gun, 0.05, 0.05)
		_patch(_body, side, [Vector2(-0.72, 2.62), Vector2(0.56, 2.62), Vector2(0.52, 2.9), Vector2(-0.52, 2.9)], _gun, 0.05, 0.05)
		_patch(_body, side, [Vector2(-0.24, 2.1), Vector2(-0.12, 2.1), Vector2(-0.12, 2.9), Vector2(-0.24, 2.9)], _steel, 0.06, 0.06)
		# Espelho.
		LowPoly.part(_body, LowPoly.frustum(skin(side, -1.2, 2.0), skin(side, -1.24, 2.0) + Vector3(side * 0.26, 0.1, 0), 0.018, 0.018, 6), _dark)
		LowPoly.part(_body, LowPoly.box(skin(side, -1.24, 2.0) + Vector3(side * 0.32, 0.14, 0.02), Vector3(0.18, 0.24, 0.06), Basis(Vector3.UP, side * 0.2)), _gun)
		# Antena, que chicoteia.
		var whip := Node3D.new()
		whip.position = Vector3(side * 0.7, 1.86, 1.0)
		_body.add_child(whip)
		LowPoly.part(whip, LowPoly.coil(Vector3.ZERO, Vector3(0, 0.14, 0), 0.022, 0.008, 5.0), _dark)
		LowPoly.part(whip, LowPoly.frustum(Vector3(0, 0.12, 0), Vector3(0, 1.15, 0), 0.01, 0.005, 5), _dark)
		LowPoly.part(whip, LowPoly.box(Vector3(0, 1.17, 0), Vector3.ONE * 0.035), _red)
		_antennas.append(whip)
	# Faróis do teto.
	LowPoly.part(_body, LowPoly.box(Vector3(0, 2.14, -0.5), Vector3(1.5, 0.05, 0.12)), _dark)
	for k in 4:
		var at := Vector3(-0.54 + k * 0.36, 2.23, -0.52)
		LowPoly.part(_body, LowPoly.lathe(at, Vector3.FORWARD, PackedVector2Array([Vector2(-0.1, 0.0), Vector2(-0.08, 0.06), Vector2(0.03, 0.09), Vector2(0.05, 0.09), Vector2(0.05, 0.075), Vector2(0.035, 0.07)]), 14), _dark)
		LowPoly.part(_body, LowPoly.lathe(at + Vector3(0, 0, -0.03), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.075), Vector2(0.01, 0)]), 14), _lamp())
	# Trilhos do teto.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_body, LowPoly.box(Vector3(side * 0.74, 2.04, 0.28), Vector3(0.06, 0.07, 1.25), Basis(Vector3.RIGHT, 0.115)), _dark)


## Caixas de roda, para-lamas angulosos, emendas, saias com espinhos, estribo e a faixa vermelha.
func _build_sides() -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-WHEEL_Z, WHEEL_Z]:
			# O vão da roda é uma chapa preta em meio octógono; o para-lama são cinco dobras em volta.
			var well: Array = []
			var arch: Array[Vector2] = []
			for k in 6:
				var a := lerpf(-0.12, PI + 0.12, k / 5.0)
				arch.append(Vector2(z + cos(a) * 0.76, WHEEL + sin(a) * 0.72))
				well.append(Vector3(side * 1.19, arch[k].y, arch[k].x))
			LowPoly.part(_body, _panel(PackedVector3Array(well), Vector3(side, 0, 0), 0.02, 0.05), LowPoly.material(Color(0.02, 0.02, 0.025)))
			for k in 5:
				var p := arch[k]
				var q := arch[k + 1]
				var mid := (p + q) * 0.5
				var ang := atan2(q.y - p.y, q.x - p.x)
				LowPoly.part(_body, LowPoly.box(Vector3(side * 1.27, mid.y + 0.02, mid.x), Vector3(0.24, 0.05, p.distance_to(q) + 0.05), Basis(Vector3.RIGHT, -ang)), _gun)
				LowPoly.part(_body, LowPoly.bolt(Vector3(side * 1.392, mid.y + 0.015, mid.x), Vector3(side, 0, 0), 0.02, 0.014), _chrome)
		# Emendas das portas e do bagageiro.
		for seam: float in [-1.12, 0.02, 1.08]:
			_patch(_body, side, [Vector2(seam, 0.1), Vector2(seam + 0.022, 0.1), Vector2(seam + 0.022, 1.95), Vector2(seam, 1.95)], _dark, 0.004, 0.02)
		# Vinco escuro e faixa acesa: um pedaço por dobra da lataria.
		for i in range(1, STATIONS.size() - 2):
			var a := float(STATIONS[i][0])
			var b := float(STATIONS[i + 1][0])
			_patch(_body, side, [Vector2(a, 1.88), Vector2(b, 1.88), Vector2(b, 1.98), Vector2(a, 1.98)], _dark, 0.012, 0.03)
			_patch(_body, side, [Vector2(a, 1.12), Vector2(b, 1.12), Vector2(b, 1.24), Vector2(a, 1.24)], _red, 0.014, 0.03)
		for z: float in [-0.3, 0.8]:  # maçanetas
			LowPoly.part(_body, LowPoly.box(skin(side, z, 1.5) + Vector3(side * 0.03, 0, 0), Vector3(0.04, 0.04, 0.2)), _dark)
		# Saia sob as portas, com rebites e espinhos.
		LowPoly.part(_body, _panel(PackedVector3Array([Vector3(side * 1.2, 0.86, -1.15), Vector3(side * 1.2, 0.86, 1.15), Vector3(side * 1.28, 0.44, 1.02), Vector3(side * 1.28, 0.44, -1.02)]), Vector3(side, 0.1, 0), 0.03, 0.06), _gun)
		for k in 7:
			var z := -0.93 + k * 0.31
			LowPoly.part(_body, LowPoly.bolt(Vector3(side * 1.262, 0.79, z), Vector3(side, 0, 0), 0.02, 0.016), _chrome)
			var base := Vector3(side * 1.29, 0.56, z)
			LowPoly.part(_body, LowPoly.frustum(base, base + Vector3(side * 0.34, 0.0, 0.06), 0.07, 0.0, 6), _spike_mat)
		LowPoly.part(_body, LowPoly.frustum(Vector3(side * 1.1, 0.46, -1.1), Vector3(side * 1.1, 0.46, 1.1), 0.055, 0.055, 8), _dark)
		# Brasão: escudo com a torre.
		var crest := Transform3D(LowPoly.SIDE, Vector3(side * 1.215, 1.32, 1.95))
		LowPoly.part(_body, LowPoly.plate(PackedVector2Array([Vector2(-0.17, 0.14), Vector2(0.17, 0.14), Vector2(0.17, -0.04), Vector2(0.0, -0.22), Vector2(-0.17, -0.04)]), 0.05, 0.012, crest), _red_paint())
		LowPoly.part(_body, LowPoly.plate(PackedVector2Array([Vector2(-0.08, 0.09), Vector2(-0.08, 0.04), Vector2(-0.03, 0.04), Vector2(-0.03, 0.09), Vector2(0.03, 0.09), Vector2(0.03, 0.04), Vector2(0.08, 0.04), Vector2(0.08, 0.09), Vector2(0.11, 0.09), Vector2(0.11, 0.0), Vector2(0.07, -0.03), Vector2(0.07, -0.12), Vector2(-0.07, -0.12), Vector2(-0.07, -0.03), Vector2(-0.11, 0.0), Vector2(-0.11, 0.09)]), 0.07, 0.006, crest), _steel)


## Caçamba: estepe deitado, caixas de munição, galões, correntes e as chaminés.
func _build_bed() -> void:
	var olive := LowPoly.material(Color(0.2, 0.21, 0.15), 0.1)
	var rubber := LowPoly.material(Color(0.055, 0.055, 0.06), 0.0, 0.0, LowPoly.Finish.TYRE)
	var slope := Basis(Vector3.RIGHT, 0.157)
	var bed := func(x: float, z: float, up: float) -> Vector3:
		return Vector3(x, lerpf(1.92, 1.62, inverse_lerp(0.95, 2.85, z)) + up, z)
	LowPoly.part(_body, _panel(PackedVector3Array([bed.call(-0.8, 1.1, 0.0), bed.call(0.8, 1.1, 0.0), bed.call(0.86, 2.75, 0.0), bed.call(-0.86, 2.75, 0.0)]), Vector3.UP, 0.01, 0.02), _dark)
	LowPoly.part(_body, LowPoly.lathe(bed.call(0.0, 2.2, 0.03), slope * Vector3.UP, PackedVector2Array([Vector2(0, 0.24), Vector2(0.0, 0.42), Vector2(0.04, 0.47), Vector2(0.2, 0.47), Vector2(0.24, 0.42), Vector2(0.24, 0.24), Vector2(0.12, 0.2), Vector2(0.12, 0)]), 22), rubber)
	LowPoly.part(_body, LowPoly.box(bed.call(0.0, 2.2, 0.17), Vector3(1.3, 0.04, 0.09), slope), _dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_body, LowPoly.box(bed.call(side * 0.68, 1.72, 0.13), Vector3(0.28, 0.24, 0.46), slope), olive)
		LowPoly.part(_body, LowPoly.box(bed.call(side * 0.68, 1.72, 0.26), Vector3(0.3, 0.03, 0.48), slope), _dark)
		for k in 2:
			LowPoly.part(_body, LowPoly.box(bed.call(side * 0.7, 2.52 - k * 0.2, 0.16), Vector3(0.24, 0.32, 0.14), slope), _red_paint() if k == 0 else olive)
			LowPoly.part(_body, LowPoly.box(bed.call(side * 0.7, 2.52 - k * 0.2, 0.34), Vector3(0.12, 0.05, 0.05), slope), _dark)
		LowPoly.part(_body, LowPoly.box(bed.call(side * 0.92, 1.95, 0.06), Vector3(0.05, 0.12, 1.75), slope), _gun)
		# Chaminés: camisa furada, boca cortada e a ponta que fica em brasa.
		var foot := Vector3(side * 0.5, 1.8, 1.28)
		LowPoly.part(_body, LowPoly.lathe(foot, Vector3.UP, PackedVector2Array([Vector2(0, 0.07), Vector2(0.1, 0.07), Vector2(0.11, 0.1), Vector2(0.62, 0.1), Vector2(0.63, 0.07), Vector2(0.72, 0.07)]), 14), _gun)
		for k in 5:
			LowPoly.part(_body, LowPoly.lathe(foot + Vector3(0, 0.17 + k * 0.09, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0.1), Vector2(0.004, 0.112), Vector2(0.03, 0.112), Vector2(0.034, 0.1)]), 14), _dark)
		LowPoly.part(_body, LowPoly.lathe(foot + Vector3(0, 0.7, 0), Vector3(0, 1, 0.35).normalized(), PackedVector2Array([Vector2(0, 0.075), Vector2(0.2, 0.085), Vector2(0.21, 0.07), Vector2(0.1, 0.06)]), 14), _stack_mat)
		var puff := ImpactFx.smoke(_body, foot + Vector3(0, 0.95, 0.08))
		puff.amount = 10
		_steam.append(puff)


## Traseira: grade do motor, barra e lanternas vermelhas, degraus, para-choque e corrente.
func _build_rear() -> void:
	LowPoly.part(_body, _panel(PackedVector3Array([Vector3(-0.78, 0.92, 3.05), Vector3(0.78, 0.92, 3.05), Vector3(0.74, 1.34, 3.05), Vector3(-0.74, 1.34, 3.05)]), Vector3.BACK, 0.012, 0.03), _dark)
	for k in 6:
		LowPoly.part(_body, LowPoly.box(Vector3(0, 0.97 + k * 0.066, 3.085), Vector3(1.4, 0.02, 0.06), Basis(Vector3.RIGHT, 0.6)), _gun)
	LowPoly.part(_body, LowPoly.box(Vector3(0, 1.455, 3.05), Vector3(1.78, 0.05, 0.05)), LowPoly.material(Color(1.0, 0.1, 0.08), 0.0, 4.0))
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_body, LowPoly.lathe(Vector3(side * 0.92, 1.18, 3.03), Vector3.BACK, PackedVector2Array([Vector2(0, 0.1), Vector2(0.05, 0.1), Vector2(0.055, 0.08), Vector2(0.02, 0.07)]), 14), _dark)
		LowPoly.part(_body, LowPoly.lathe(Vector3(side * 0.92, 1.18, 3.05), Vector3.BACK, PackedVector2Array([Vector2(0, 0.072), Vector2(0.01, 0)]), 14), _red)
		LowPoly.part(_body, LowPoly.box(Vector3(side * 0.62, 0.62, 3.12), Vector3(0.1, 0.24, 0.3)), _dark)
		LowPoly.part(_body, LowPoly.box(Vector3(side * 1.08, 0.66, 3.05), Vector3(0.08, 0.42, 0.06)), LowPoly.material(Color(0.05, 0.05, 0.06)))  # para-barro
		LowPoly.part(_body, LowPoly.frustum(Vector3(side * 1.12, 0.6, 3.3), Vector3(side * 1.2, 0.62, 3.72), 0.075, 0.0, 6), _spike_mat)
	LowPoly.part(_body, LowPoly.box(Vector3(0, 0.6, 3.28), Vector3(2.4, 0.24, 0.14)), _gun)
	for k in 9:
		LowPoly.part(_body, LowPoly.bolt(Vector3(-1.04 + k * 0.26, 0.6, 3.352), Vector3.BACK, 0.024, 0.018), _chrome)
	for k in 8:  # corrente pendurada
		var a := k / 7.0
		LowPoly.part(_body, LowPoly.lathe(Vector3(lerpf(-0.42, 0.42, a), 0.44 - sin(a * PI) * 0.13, 3.34), Vector3(1, 0, 0) if k % 2 == 0 else Vector3(0, 0.2, 1).normalized(), PackedVector2Array([Vector2(-0.012, 0.05), Vector2(0.0, 0.062), Vector2(0.012, 0.05), Vector2(0.0, 0.038), Vector2(-0.012, 0.05)]), 10), _dark)


## Chapas soltas: caem uma a uma, e embaixo fica o metal queimado com fios à mostra.
func _build_plates() -> void:
	var burnt := LowPoly.material(Color(0.1, 0.07, 0.055), 0.5)
	for side: float in [-1.0, 1.0]:
		for front: bool in [true, false]:
			var a := -1.08 if front else 0.08
			var b := -0.02 if front else 1.04
			_patch(_body, side, [Vector2(a + 0.05, 0.2), Vector2(b - 0.05, 0.2), Vector2(b - 0.05, 0.96), Vector2(a + 0.05, 0.96)], burnt, 0.012, 0.03)
			for k in 3:
				_patch(_body, side, [Vector2(a + 0.12 + k * 0.28, 0.3), Vector2(a + 0.17 + k * 0.28, 0.3), Vector2(a + 0.32 + k * 0.28, 0.85), Vector2(a + 0.27 + k * 0.28, 0.85)], _red_paint() if k == 1 else _gun, 0.024, 0.02)
			var plate := _plate_node(skin(side, (a + b) * 0.5, 0.6))
			var cut := 0.12
			_patch_at(plate, side, [Vector2(a, 0.14), Vector2(b, 0.14), Vector2(b, 0.8), Vector2(b - cut, 1.0), Vector2(a + cut, 1.0), Vector2(a, 0.8)], _steel, 0.075, 0.05)
			_patch_at(plate, side, [Vector2(a + 0.22, 0.36), Vector2(b - 0.22, 0.36), Vector2(b - 0.22, 0.72), Vector2(a + 0.22, 0.72)], _gun, 0.095, 0.03)
			for p: Vector2 in [Vector2(a + 0.07, 0.22), Vector2(b - 0.07, 0.22), Vector2(a + 0.07, 0.74), Vector2(b - 0.07, 0.74), Vector2((a + b) * 0.5, 0.2), Vector2((a + b) * 0.5, 0.92)]:
				LowPoly.part(plate, LowPoly.bolt(skin(side, p.x, p.y) + Vector3(side * 0.078, 0, 0) - plate.position, Vector3(side, -0.1, 0).normalized(), 0.03, 0.022), _chrome)
	# Chapa do capô.
	var hood := _plate_node(Vector3(0, 1.52, -1.9))
	LowPoly.part(hood, _panel(PackedVector3Array([Vector3(-0.8, -0.1, -0.34), Vector3(0.8, -0.1, -0.34), Vector3(0.74, 0.12, 0.38), Vector3(-0.74, 0.12, 0.38)]), Vector3.UP, 0.05, 0.05), _steel)
	LowPoly.part(hood, LowPoly.box(Vector3(0, 0.075, 0.0), Vector3(0.5, 0.07, 0.5), Basis(Vector3.RIGHT, -0.3)), _gun)
	LowPoly.part(hood, LowPoly.box(Vector3(0, 0.07, -0.26), Vector3(0.4, 0.05, 0.03)), _dark)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.26, 0.3]:
			LowPoly.part(hood, LowPoly.bolt(Vector3(side * 0.66, 0.045 + z * 0.3, z), Vector3.UP, 0.03, 0.022), _chrome)
	# Ordem da queda: um lado de cada vez, o capô no meio.
	plates = [plates[3], plates[0], plates[4], plates[2], plates[1]]


func _plate_node(at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	_body.add_child(node)
	plates.append(node)
	return node


func _patch_at(on: Node3D, side: float, outline: Array, mat: Material, lift: float, thick: float) -> void:
	var pts := PackedVector3Array()
	for p: Vector2 in outline:
		pts.append(skin(side, p.x, p.y) - on.position)
	LowPoly.part(on, _panel(pts, Vector3(side, 0.2, 0.0), lift, thick), mat)


## Torre com metralhadora de dois canos, escudos, tambor de munição e o olho vermelho.
func _build_turret() -> void:
	turret = Node3D.new()
	turret.position = TURRET_AT
	turret.scale = Vector3.ONE * TURRET_SIZE
	_body.add_child(turret)
	LowPoly.part(turret, LowPoly.lathe(Vector3.ZERO, Vector3.UP, PackedVector2Array([Vector2(-0.04, 0.56), Vector2(0.03, 0.56), Vector2(0.05, 0.5), Vector2(0.1, 0.46), Vector2(0.12, 0.4), Vector2(0.12, 0)]), 20), _dark)
	for k in 10:
		var d := Vector3(cos(TAU * k / 10.0), 0, sin(TAU * k / 10.0))
		LowPoly.part(turret, LowPoly.bolt(d * 0.53 + Vector3(0, 0.03, 0), Vector3.UP, 0.02, 0.018), _chrome)
	LowPoly.part(turret, LowPoly.box(Vector3(0, 0.28, -0.1), Vector3(0.62, 0.3, 0.7)), _steel)
	LowPoly.part(turret, _panel(PackedVector3Array([Vector3(-0.3, 0.44, -0.44), Vector3(0.3, 0.44, -0.44), Vector3(0.24, 0.5, 0.1), Vector3(-0.24, 0.5, 0.1)]), Vector3.UP, 0.02, 0.06), _gun)
	# Olho: a câmera que segue você.
	LowPoly.part(turret, LowPoly.lathe(Vector3(0, 0.52, -0.3), Vector3.FORWARD, PackedVector2Array([Vector2(-0.12, 0.06), Vector2(0.1, 0.075), Vector2(0.13, 0.075), Vector2(0.13, 0.055), Vector2(0.1, 0.05)]), 14), _dark)
	LowPoly.part(turret, LowPoly.lathe(Vector3(0, 0.52, -0.4), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.052), Vector2(0.015, 0)]), 14), LowPoly.material(palette.blue, 0.0, 5.0))
	LowPoly.part(turret, LowPoly.lathe(Vector3(-0.32, 0.3, 0.34), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.19), Vector2(0.03, 0.21), Vector2(0.6, 0.21), Vector2(0.64, 0.19), Vector2(0.64, 0)]), 18), _gun)  # tambor
	for k in 5:  # fita de balas
		LowPoly.part(turret, LowPoly.frustum(Vector3(-0.09, 0.47 + sin(k * 0.7) * 0.02, 0.18 - k * 0.055), Vector3(0.09, 0.47 + sin(k * 0.7) * 0.02, 0.18 - k * 0.055), 0.02, 0.012, 6), LowPoly.material(Color(0.7, 0.5, 0.2), 0.8))
	for side: float in [-1.0, 1.0]:
		# Camisa perfurada, cano e freio de boca.
		LowPoly.part(turret, LowPoly.lathe(Vector3(side * 0.12, 0.28, -0.42), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.075), Vector2(0.05, 0.075), Vector2(0.055, 0.058), Vector2(0.44, 0.058), Vector2(0.445, 0.036), Vector2(0.64, 0.036),
				Vector2(0.645, 0.056), Vector2(0.78, 0.056), Vector2(0.78, 0.028), Vector2(0.7, 0.026)]), 14), _dark)
		for k in 6:
			LowPoly.part(turret, LowPoly.lathe(Vector3(side * 0.12, 0.28, -0.51 - k * 0.058), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.056), Vector2(0.002, 0.066), Vector2(0.02, 0.066), Vector2(0.022, 0.056)]), 14), _steel)
		LowPoly.part(turret, LowPoly.plate(PackedVector2Array([Vector2(-0.62, 0.1), Vector2(-0.74, 0.3), Vector2(-0.56, 0.52), Vector2(0.2, 0.52), Vector2(0.28, 0.3), Vector2(0.2, 0.1)]), 0.05, 0.015, Transform3D(LowPoly.SIDE, Vector3(side * 0.37, 0, 0))), _steel)
		LowPoly.part(turret, LowPoly.box(Vector3(side * 0.4, 0.3, -0.24), Vector3(0.02, 0.05, 0.5)), _red)
		for at: Vector2 in [Vector2(-0.52, 0.17), Vector2(-0.5, 0.45), Vector2(0.14, 0.17), Vector2(0.14, 0.45)]:
			LowPoly.part(turret, LowPoly.bolt(Vector3(side * 0.396, at.y, at.x), Vector3(side, 0, 0), 0.022, 0.014), _chrome)
	_muzzle_flash = MuzzleFlash.new()
	_muzzle_flash.size = 0.5
	_muzzle_flash.position = MUZZLE + Vector3(0, 0, -0.12)
	turret.add_child(_muzzle_flash)


const FLASH_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 0.0;
void fragment() {
	ALBEDO = tint.rgb * amount;
	ALPHA = amount;
}
"""


func _add_flash_overlay(node: Node) -> void:
	if _flash_mat == null:
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = ShaderCache.from_code(FLASH_SHADER)
	for child in node.get_children():
		if child is MuzzleFlash or child.has_meta(&"ink"):
			continue
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_overlay = _flash_mat
		_add_flash_overlay(child)


# --- Uso -----------------------------------------------------------------------------------------

## Gira a torre para `dir` (espaço do caminhão).
func aim_turret(dir: Vector3) -> void:
	if turret == null or dir.length() < 0.01:
		return
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.01:
		return
	turret.rotation.y = atan2(-flat.x, -flat.z)


## Boca dos canos, no mundo.
func muzzle_world() -> Vector3:
	var local := TURRET_AT + MUZZLE * TURRET_SIZE
	if turret != null and _body != null:
		local = _chassis.transform * _body.transform * (turret.transform * MUZZLE)
	if is_inside_tree():
		return global_transform * local
	var parent := get_parent() as Node3D
	return (parent.transform if parent != null else Transform3D.IDENTITY) * transform * local


func gun_kick() -> void:
	if is_instance_valid(_muzzle_flash):
		_muzzle_flash.fire(0.05)


func run_over() -> void:
	_hop = 1.0


## Bateu no muro com o lado `side` (−1 esquerda, +1 direita).
func thump(side: float, power: float) -> void:
	motion.thump(side, power)
	_whip.y -= side * 9.0 * power


func set_overdrive(on: bool) -> void:
	_overdrive = on
	if _eye != null:
		_eye.albedo_color = Color(1.0, 0.16, 0.08) if on else Color(1.0, 0.98, 0.92)
		_eye.emission = _eye.albedo_color


# --- Interface do rival (rival_bike.gd) ----------------------------------------------------------

func show_lance(_state: LanceState, _rules: JoustRules, _ratio: float) -> void:
	pass


func show_gun(_drawn: bool, _dir: Vector3) -> void:
	pass


func show_torch(_held: bool, _firing: bool) -> void:
	pass


func torch_nozzle() -> Vector3:
	return global_position + Vector3.UP


func knock(amount: float, side: float = 0.0) -> void:
	_knock = maxf(_knock, amount * 0.5)
	motion.thump(-signf(side), amount * 0.35)


func flash(color: Color, strength: float = 1.0) -> void:
	if _flash_mat == null:
		return
	_flash_mat.set_shader_parameter("tint", color)
	_flash = maxf(_flash, strength)


func set_damage(rider_loss: float, bike_loss: float) -> void:
	if _smoke == null:
		return
	var loss := maxf(rider_loss, bike_loss)
	while not plates.is_empty() and loss >= PLATE_LOSS[PLATE_LOSS.size() - plates.size()]:
		var p: Node3D = plates.pop_front()
		_drop(p, Vector3(signf(p.position.x) * 5.0, 5.0, 3.0) if p.position.x != 0.0 else Vector3(0.0, 9.0, 6.0))
	if is_inside_tree():
		_smoke.emitting = loss > 0.45
		_sparks.emitting = loss > 0.65


## Uma peça se solta e voa com `push` (m/s no espaço do caminhão).
func _drop(piece: Node3D, push: Vector3) -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		piece.queue_free()
		return
	var xf := piece.global_transform
	var part: Node3D = preload("res://src/weapons/falling_part.gd").new()
	piece.get_parent().remove_child(piece)
	part.add_child(piece)
	piece.transform = Transform3D.IDENTITY
	get_tree().current_scene.add_child(part)
	part.global_transform = xf
	part.set("velocity", global_transform.basis * push + (sim.forward_vector() * sim.speed * 0.7 if sim != null else Vector3.ZERO))
	part.set("spin", Vector3(4.0, 6.0, 3.0))
	part.set("life", 2.2)


func detach_rider() -> Node3D:
	return null


## Destruído: a torre e as chapas que sobraram voam; fumaça e faíscas de vez.
func wreck() -> void:
	if _smoke != null:
		_smoke.emitting = true
		_sparks.emitting = true
	for p in plates:
		_drop(p, Vector3(signf(p.position.x) * 7.0, 7.0, 0.0))
	plates.clear()
	if turret == null or not turret.is_inside_tree():
		return
	_drop(turret, Vector3(2.0, 11.0, 0.0))
	turret = null


## Passou por cima da câmera: some enquanto ela está dentro, em vez de mostrar o casco pelo avesso.
func _swallows_camera() -> bool:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return false
	var at := global_transform.affine_inverse() * camera.global_position
	return absf(at.x) < 1.45 and absf(at.z) < 3.7 and at.y < 2.4


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 4.0)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("amount", _flash * 0.85)
	if _body == null:
		return
	_hop = maxf(0.0, _hop - delta * 2.2)
	_knock = maxf(0.0, _knock - delta * 2.0)
	var speed := 0.0
	var slip := 0.0
	var throttle := 0.0
	if sim != null:
		# Velocidade de verdade (rumo + empurrão de lado) vista de dentro do caminhão atravessado.
		var fwd := sim.forward_vector()
		var up := sim.surface_up()
		var world := fwd * sim.speed + sim.track.outward(sim.s) * sim.lateral_velocity
		slip = sim.slip
		var nose := fwd.rotated(up, -slip)
		var inside := Vector3(world.dot(nose.cross(up)), 0.0, -world.dot(nose))
		speed = sim.speed
		throttle = 1.0 if speed < sim.stats.max_speed * 0.8 else 0.4
		motion.step(delta, inside, slip, throttle, WHEEL)
	_chassis.transform = motion.lean(WHEEL_X)
	_chassis.visible = not _swallows_camera()
	# Passando por cima: a frente sobe, a traseira acompanha e bate de volta.
	var h := sin(_hop * PI)
	_body.transform = Transform3D(Basis(Vector3.RIGHT, h * 0.16 * (1.0 if _hop > 0.5 else -0.6) + _knock * 0.05), Vector3(0, h * 0.45, 0)) * motion.body()
	for i in _wheels.size():
		var front := i < 2
		_wheels[i].rotation.y = motion.steer if front else 0.0
		var tyre: Node3D = _wheels[i].get_child(0)
		tyre.rotation.x = fposmod(tyre.rotation.x - (motion.spin_front if front else motion.spin_rear) * delta, TAU)
	# Antenas: atrasam e chicoteiam com o balanço do casco.
	_whip.y += ((-motion.roll * 3.0 - _whip.x) * 90.0 - _whip.y * 3.0) * minf(delta, 0.03)
	_whip.x = clampf(_whip.x + _whip.y * minf(delta, 0.03), -0.7, 0.7)
	for a in _antennas:
		a.rotation = Vector3(0.22 * clampf(speed / 45.0, 0.0, 1.0) + sin(_time * 23.0) * 0.01, 0.0, _whip.x)
	for puff in _steam:
		puff.emitting = speed > 4.0 and (throttle > 0.9 or absf(slip) > 0.3)
	var hot := 0.6 + 0.4 * sin(_time * 10.0) if _overdrive else 0.0
	LowPoly.glow(_spike_mat, hot)
	LowPoly.glow(_stack_mat, maxf(hot, 0.35 * throttle * smoothstep(0.2, 0.9, absf(slip))))
