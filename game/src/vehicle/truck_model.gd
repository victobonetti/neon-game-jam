extends Node3D
## O BLINDADO (ADR-68, refeito no ADR-167): a picape de aço facetado. Poucos planos grandes e limpos
## (`STATIONS`), luz de ponta a ponta na frente e atrás, rodas fechadas. As armas ficam escondidas: a tampa
## abre para os mísseis, a traseira acende a turbina. Três partes QUEBRAM conforme ele apanha: limpa-trilho,
## blindagem (embaixo está o núcleo vermelho) e torre.
## Mesma interface que o RivalModel usa no rival_bike.gd (show_lance, knock, flash, set_damage...).
## Origem no chão, −Z à frente.

const INK := Color(0.1, 0.02, 0.03)  ## contorno visto de longe
## Seções do casco, da frente para trás: z e quatro pontos (x, y) do lado direito, de baixo para cima:
## soleira, cintura, ombro e beira do teto. Só duas inclinações em cima: capô com para-brisa, e tampa.
const STATIONS := [
	[-3.05, Vector2(0.96, 0.56), Vector2(1.08, 0.94), Vector2(1.04, 1.06), Vector2(1.0, 1.09)],
	[-2.8, Vector2(1.08, 0.5), Vector2(1.2, 1.0), Vector2(1.13, 1.16), Vector2(0.98, 1.18)],
	[-0.35, Vector2(1.1, 0.5), Vector2(1.24, 1.12), Vector2(1.16, 1.4), Vector2(0.74, 2.06)],
	[2.8, Vector2(1.08, 0.56), Vector2(1.22, 1.24), Vector2(1.14, 1.46), Vector2(1.0, 1.56)],
	[3.02, Vector2(0.98, 0.66), Vector2(1.12, 1.24), Vector2(1.08, 1.4), Vector2(0.98, 1.48)],
]
const WHEEL := 0.56  ## raio
const WHEEL_X := 1.13
const WHEEL_Z := 1.95
const TURRET_AT := Vector3(0.0, 2.02, 0.05)
const TURRET_SIZE := 1.25
const MUZZLE := Vector3(0.0, 0.28, -1.2)  ## no espaço da torre
const PLOW_LOSS := TruckBrain.PARTS[0]  ## vida perdida em que cada parte quebra
const ARMOR_LOSS := TruckBrain.PARTS[1]
const TURRET_LOSS := TruckBrain.PARTS[2]
const DOOR_OPEN := 1.9  ## rad

static var _panels := {}
static var _flash_shader: Shader

var palette := {"white": Color(0.86, 0.88, 0.92), "blue": Color(0.9, 0.12, 0.1), "navy": Color(0.08, 0.08, 0.09), "gold": Color(1.0, 0.3, 0.2)}
var style: StringName = &"blindado"
var sim: BikeSim
var motion := TruckMotion.new()
var lance_pivot := Node3D.new()  ## a interface do rival espera uma; o blindado não tem lança
var turret: Node3D
var plow: Node3D
var plates: Array[Node3D] = []  ## a blindagem: cai inteira
var bay := 0.0  ## s que a tampa ainda fica aberta
var charge := 0.0  ## s de turbina acesa que ainda faltam
var _chassis := Node3D.new()
var _body: Node3D
var _wheels: Array[Node3D] = []  ## frente esquerda, frente direita, trás esquerda, trás direita
var _doors: Array[Node3D] = []
var _flames: Array[Node3D] = []
var _open := 0.0  ## 0 a 1: tampa
var _burn := 0.0  ## 0 a 1: turbina
var _core: StandardMaterial3D
var _jet: ShaderMaterial
var _eye: StandardMaterial3D
var _flash_mat: ShaderMaterial
var _flash := 0.0
var _hop := 0.0  ## 0 a 1: passando por cima de alguém
var _knock := 0.0
var _muzzle_flash: MuzzleFlash
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _time := 0.0
var _overdrive := false
var _steel: Material
var _gun: Material  ## aço escuro
var _dark: Material
var _glass: Material
var _red: Material


func _ready() -> void:
	_steel = LowPoly.material(palette.white, 0.55, 0.0, LowPoly.Finish.PAINT)
	_gun = LowPoly.material((palette.white as Color) * Color(0.46, 0.46, 0.5), 0.6)
	_dark = LowPoly.material(palette.navy, 0.4)
	_glass = LowPoly.material(Color(0.02, 0.025, 0.04), 0.95)
	_red = LowPoly.material(palette.blue, 0.0, 2.6)
	_core = LowPoly.material(Color(1.0, 0.06, 0.03), 0.0, 4.0).duplicate()
	_jet = LowPoly.hot(Color(0.25, 0.2, 0.2), 0.8)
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
	LowPoly.fuse(plow, [], INK)
	for p in plates + _doors:
		LowPoly.fuse(p, [], INK)
	_add_flash_overlay(self)
	GroundShadow.attach(self, Vector2(3.3, 7.6), Color(1.0, 0.25, 0.15))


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


## Assoalho e rodas: eixos escondidos, cada roda fechada por uma calota de aço em leque com um aro de luz.
func _build_under() -> void:
	var under := Node3D.new()
	_chassis.add_child(under)
	LowPoly.part(under, LowPoly.box(Vector3(0, 0.5, 0), Vector3(1.7, 0.16, 5.2)), _dark)
	LowPoly.part(under, LowPoly.box(Vector3(0, 0.4, 0), Vector3(1.0, 0.04, 3.6)), _red)  # luz por baixo
	for z: float in [-WHEEL_Z, WHEEL_Z]:
		LowPoly.part(under, LowPoly.frustum(Vector3(-WHEEL_X, WHEEL, z), Vector3(WHEEL_X, WHEEL, z), 0.09, 0.09, 8), _dark)
		for side: float in [-1.0, 1.0]:
			LowPoly.part(under, LowPoly.box(Vector3(side * 0.72, 0.72, z * 0.94), Vector3(0.16, 0.5, 0.3)), _gun)
			var wheel := Node3D.new()
			wheel.position = Vector3(side * WHEEL_X, WHEEL, z)
			_chassis.add_child(wheel)
			var tyre := Node3D.new()
			wheel.add_child(tyre)
			_wheel(tyre, side)
			_wheels.append(wheel)
	LowPoly.fuse(under, [], INK)


func _wheel(wheel: Node3D, side: float) -> void:
	var tyre := LowPoly.material(Color(0.05, 0.05, 0.055), 0.0, 0.0, LowPoly.Finish.TYRE)
	var r := WHEEL
	LowPoly.part(wheel, LowPoly.lathe(Vector3.ZERO, Vector3.RIGHT, PackedVector2Array([Vector2(-0.19, r - 0.16), Vector2(-0.21, r - 0.08), Vector2(-0.17, r), Vector2(0.17, r), Vector2(0.21, r - 0.08), Vector2(0.19, r - 0.16)]), 28), tyre)
	LowPoly.part(wheel, LowPoly.lathe(Vector3.ZERO, Vector3(side, 0, 0), PackedVector2Array([Vector2(0.17, r - 0.13), Vector2(0.2, r - 0.14), Vector2(0.2, r - 0.165), Vector2(0.17, r - 0.17)]), 28), _red)
	LowPoly.part(wheel, LowPoly.lathe(Vector3.ZERO, Vector3(side, 0, 0), PackedVector2Array([Vector2(0.14, r - 0.17), Vector2(0.15, 0)]), 24), _dark)
	for k in 7:  # sete pás dobradas, como as de uma turbina fechada
		var a := TAU * k / 7.0
		var pts := PackedVector3Array()
		for q: Vector2 in [Vector2(a, 0.07), Vector2(a + 0.05, r - 0.19), Vector2(a + 0.74, r - 0.19), Vector2(a + 0.62, 0.07)]:
			pts.append(Vector3(side * (0.19 if q.x < a + 0.3 else 0.165), sin(q.x) * q.y, cos(q.x) * q.y))
		LowPoly.part(wheel, _panel(pts, Vector3(side, 0, 0), 0.012, 0.03), _steel if k % 2 == 0 else _gun)
	LowPoly.part(wheel, LowPoly.lathe(Vector3.ZERO, Vector3(side, 0, 0), PackedVector2Array([Vector2(0.17, 0.09), Vector2(0.22, 0.075), Vector2(0.23, 0)]), 7), _gun)
	LowPoly.fuse(wheel, [], INK)


## O casco: planos entre as seções, espelhados. Nada por cima das dobras além das emendas.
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


## Ponto do plano de cima (capô e para-brisa na frente, tampa atrás): `x` de −1 a 1 da largura.
static func lid(x: float, z: float) -> Vector3:
	var p := skin(1.0, z, 3.0)
	return Vector3(x * p.x, p.y, z)


func _on_lid(x0: float, z0: float, x1: float, z1: float, mat: Material, lift: float, thick: float, on: Node3D = null) -> void:
	var target := on if on != null else _body
	var pts := PackedVector3Array([lid(x0, z0), lid(x1, z0), lid(x1, z1), lid(x0, z1)])
	for i in 4:
		pts[i] -= target.position if target != _body else Vector3.ZERO
	LowPoly.part(target, _panel(pts, Vector3.UP, lift, thick), mat)


## Barra de luz de ponta a ponta, na quina do nariz, e a grade preta lisa embaixo.
func _build_front() -> void:
	_eye = LowPoly.material(Color(1.0, 0.98, 0.92), 0.0, 5.0)
	LowPoly.part(_body, LowPoly.box(Vector3(0, 1.0, -3.07), Vector3(2.02, 0.055, 0.05)), _eye)
	LowPoly.part(_body, LowPoly.box(Vector3(0, 1.0, -3.045), Vector3(2.1, 0.13, 0.05)), _dark)
	LowPoly.part(_body, _panel(PackedVector3Array([Vector3(-0.86, 0.6, -3.05), Vector3(0.86, 0.6, -3.05), Vector3(0.96, 0.88, -3.05), Vector3(-0.96, 0.88, -3.05)]), Vector3.FORWARD, 0.015, 0.03), _dark)
	for side: float in [-1.0, 1.0]:  # a luz dobra a quina e segue um palmo pela lateral
		LowPoly.part(_body, LowPoly.box(Vector3(side * 1.07, 1.0, -2.94), Vector3(0.05, 0.05, 0.3), Basis(Vector3.UP, side * 0.12)), _eye)


## Vidro preto contínuo: para-brisa e janelas são uma faixa só.
func _build_cabin() -> void:
	_on_lid(-0.93, -1.95, 0.93, -0.42, _glass, 0.012, 0.03)
	_on_lid(-0.93, -0.36, 0.93, 0.62, _glass, 0.012, 0.03)
	_on_lid(-0.012, -1.95, 0.012, -0.42, _gun, 0.018, 0.02)
	for side: float in [-1.0, 1.0]:
		_patch(_body, side, [Vector2(-1.72, 2.22), Vector2(0.98, 2.22), Vector2(0.4, 2.88), Vector2(-0.44, 2.9)], _glass, 0.012, 0.03)
		_patch(_body, side, [Vector2(-0.36, 2.2), Vector2(-0.29, 2.2), Vector2(-0.29, 2.92), Vector2(-0.36, 2.92)], _steel, 0.02, 0.03)
		# Lâmina de luz fina na dobra do ombro, da frente à traseira.
		for i in STATIONS.size() - 1:
			var a := maxf(float(STATIONS[i][0]), -2.7)
			var b := minf(float(STATIONS[i + 1][0]), 2.9)
			if b > a:
				_patch(_body, side, [Vector2(a, 1.9), Vector2(b, 1.9), Vector2(b, 1.98), Vector2(a, 1.98)], _red, 0.008, 0.02)


## Caixas de roda em trapézio e o NÚCLEO: o reator vermelho que só aparece quando a blindagem cai.
func _build_sides() -> void:
	var black := LowPoly.material(Color(0.02, 0.02, 0.025))
	for side: float in [-1.0, 1.0]:
		for z: float in [-WHEEL_Z, WHEEL_Z]:
			var well := PackedVector3Array()
			for q: Vector2 in [Vector2(-0.84, 0.5), Vector2(-0.5, 1.2), Vector2(0.5, 1.2), Vector2(0.84, 0.5)]:
				well.append(Vector3(side * 1.2, q.y, z + q.x))
			LowPoly.part(_body, _panel(well, Vector3(side, 0, 0), 0.02, 0.05), black)
			var rim := [Vector2(-0.88, 0.5), Vector2(-0.52, 1.24), Vector2(0.52, 1.24), Vector2(0.88, 0.5)]
			for k in 3:
				var a: Vector2 = rim[k]
				var b: Vector2 = rim[k + 1]
				var mid := (a + b) * 0.5
				LowPoly.part(_body, LowPoly.box(Vector3(side * 1.25, mid.y, z + mid.x), Vector3(0.2, 0.05, a.distance_to(b) + 0.04), Basis(Vector3.RIGHT, -atan2(b.y - a.y, b.x - a.x))), _gun)
		# Vão do núcleo: costelas escuras e o tubo aceso.
		_patch(_body, side, [Vector2(-1.0, 0.12), Vector2(1.0, 0.12), Vector2(1.0, 1.78), Vector2(-1.0, 1.78)], black, 0.01, 0.03)
		LowPoly.part(_body, LowPoly.frustum(Vector3(side * 1.12, 0.96, -0.92), Vector3(side * 1.12, 0.98, 0.92), 0.125, 0.125, 8), _core)
		for y: float in [0.72, 1.24]:
			LowPoly.part(_body, LowPoly.frustum(Vector3(side * 1.15, y, -0.95), Vector3(side * 1.15, y, 0.95), 0.05, 0.05, 6), _core)
		for k in 6:
			LowPoly.part(_body, LowPoly.box(Vector3(side * 1.18, 0.97, -0.85 + k * 0.34), Vector3(0.12, 0.76, 0.07)), _gun)


## Tampa da caçamba: duas portas que abrem para os lados. Embaixo, seis tubos de míssil.
func _build_bed() -> void:
	_on_lid(-0.8, 1.02, 0.8, 2.52, _dark, 0.006, 0.02)
	for k in 6:
		var at := lid(0.0, 1.28 + 0.48 * (k / 2)) + Vector3(-0.3 if k % 2 == 0 else 0.3, -0.13, 0)
		LowPoly.part(_body, LowPoly.lathe(at, Vector3(0, 1, -0.35).normalized(), PackedVector2Array([Vector2(-0.1, 0.18), Vector2(0.09, 0.18), Vector2(0.09, 0.14), Vector2(0.0, 0.13)]), 12), _gun)
		LowPoly.part(_body, LowPoly.lathe(at, Vector3(0, 1, -0.35).normalized(), PackedVector2Array([Vector2(0.0, 0.12), Vector2(0.1, 0.05), Vector2(0.13, 0)]), 10), _red)
	for side: float in [-1.0, 1.0]:
		var door := Node3D.new()
		var hinge := lid(side * 0.86, 1.77)
		door.position = hinge
		_body.add_child(door)
		_on_lid(minf(0.0, side * 0.86) + 0.008, 0.98, maxf(0.0, side * 0.86) - 0.008, 2.56, _steel, 0.05, 0.05, door)
		_on_lid(minf(side * 0.3, side * 0.62), 1.2, maxf(side * 0.3, side * 0.62), 1.28, _gun, 0.058, 0.02, door)
		_doors.append(door)


## Traseira: a barra vermelha inteira, a turbina atrás das aletas e o alçapão das minas.
func _build_rear() -> void:
	LowPoly.part(_body, LowPoly.box(Vector3(0, 1.36, 3.03), Vector3(2.12, 0.05, 0.05)), LowPoly.material(Color(1.0, 0.1, 0.08), 0.0, 4.5))
	LowPoly.part(_body, LowPoly.box(Vector3(0, 1.36, 3.015), Vector3(2.2, 0.12, 0.05)), _dark)
	LowPoly.part(_body, _panel(PackedVector3Array([Vector3(-0.9, 0.68, 3.0), Vector3(0.9, 0.68, 3.0), Vector3(0.98, 1.22, 3.0), Vector3(-0.98, 1.22, 3.0)]), Vector3.BACK, 0.015, 0.03), _dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_body, LowPoly.lathe(Vector3(side * 0.42, 0.95, 2.92), Vector3.BACK, PackedVector2Array([Vector2(0, 0.24), Vector2(0.2, 0.26), Vector2(0.24, 0.23), Vector2(0.1, 0.2)]), 14), _gun)
		LowPoly.part(_body, LowPoly.lathe(Vector3(side * 0.42, 0.95, 3.03), Vector3.BACK, PackedVector2Array([Vector2(0, 0.2), Vector2(0.03, 0.08), Vector2(0.05, 0)]), 14), _jet)
		for k in 3:
			LowPoly.part(_body, LowPoly.box(Vector3(side * 0.42, 0.95, 3.12), Vector3(0.44, 0.025, 0.05), Basis(Vector3.BACK, PI * k / 3.0)), _dark)
		var flame := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.19
		cone.bottom_radius = 0.02
		cone.height = 1.0
		cone.radial_segments = 10
		cone.rings = 1
		flame.mesh = cone
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.0, 0.35, 0.12, 0.8)
		flame.material_override = m
		flame.set_meta(&"ink", true)  # sem contorno nem clarão de golpe
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.42, 0.95, 3.15)
		pivot.rotation.x = -PI * 0.5
		flame.position = Vector3(0, -0.5, 0)
		pivot.add_child(flame)
		_chassis.add_child(pivot)
		_flames.append(pivot)
	LowPoly.part(_body, LowPoly.box(Vector3(0, 0.56, 2.95), Vector3(0.7, 0.14, 0.22)), _gun)


## As partes que quebram, na ordem: LIMPA-TRILHO e BLINDAGEM (a torre é a terceira).
func _build_plates() -> void:
	plow = _plate_node(Vector3(0, 0.62, -3.3))
	for side: float in [-1.0, 1.0]:
		# Duas lâminas lisas em cunha, dobradas no meio da altura, com um fio de luz na quina.
		var low_tip := Vector3(0, -0.4, -0.62)
		var mid_tip := Vector3(0, 0.02, -0.82)
		var top_tip := Vector3(0, 0.34, -0.5)
		var low_end := Vector3(side * 1.36, -0.4, 0.12)
		var mid_end := Vector3(side * 1.42, 0.02, 0.0)
		var top_end := Vector3(side * 1.3, 0.34, 0.2)
		var out := Vector3(side * 0.5, 0.0, -1.0)
		LowPoly.part(plow, _panel(PackedVector3Array([low_tip, low_end, mid_end, mid_tip]), out + Vector3.DOWN * 0.4, 0.03, 0.07), _gun)
		LowPoly.part(plow, _panel(PackedVector3Array([mid_tip, mid_end, top_end, top_tip]), out + Vector3.UP * 0.6, 0.03, 0.07), _steel)
		LowPoly.part(plow, LowPoly.box((mid_tip + mid_end) * 0.5 + Vector3(0, 0, -0.05), Vector3(mid_tip.distance_to(mid_end) - 0.06, 0.03, 0.03), Basis(Vector3.UP, side * -atan2(0.82, 1.42))), _eye)
		LowPoly.part(plow, LowPoly.box(Vector3(side * 0.6, 0.0, 0.1), Vector3(0.16, 0.2, 0.6)), _dark)
	for side: float in [-1.0, 1.0]:
		for front: bool in [true, false]:
			var a := -1.08 if front else 0.02
			var b := -0.02 if front else 1.08
			var plate := _plate_node(skin(side, (a + b) * 0.5, 0.8))
			_patch_at(plate, side, [Vector2(a, 0.02), Vector2(b, 0.02), Vector2(b, 0.98), Vector2(a, 0.98)], _steel, 0.1, 0.07)
			_patch_at(plate, side, [Vector2(a, 1.02), Vector2(b, 1.02), Vector2(b, 1.84), Vector2(a, 1.84)], _steel, 0.1, 0.07)
			_patch_at(plate, side, [Vector2(lerpf(a, b, 0.3), 1.2), Vector2(lerpf(a, b, 0.7), 1.2), Vector2(lerpf(a, b, 0.7), 1.3), Vector2(lerpf(a, b, 0.3), 1.3)], _dark, 0.108, 0.02)
			plates.append(plate)
	var hood := _plate_node(lid(0.0, -2.45))
	_on_lid(-0.88, -2.94, 0.88, -2.02, _steel, 0.05, 0.05, hood)
	plates.append(hood)


func _plate_node(at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	_body.add_child(node)
	return node


func _patch_at(on: Node3D, side: float, outline: Array, mat: Material, lift: float, thick: float) -> void:
	var pts := PackedVector3Array()
	for p: Vector2 in outline:
		pts.append(skin(side, p.x, p.y) - on.position)
	LowPoly.part(on, _panel(pts, Vector3(side, 0.2, 0.0), lift, thick), mat)


## Torre: um diamante baixo de aço com dois trilhos de canhão e a fresta vermelha que segue você.
func _build_turret() -> void:
	turret = Node3D.new()
	turret.position = TURRET_AT
	turret.scale = Vector3.ONE * TURRET_SIZE
	_body.add_child(turret)
	LowPoly.part(turret, LowPoly.lathe(Vector3.ZERO, Vector3.UP, PackedVector2Array([Vector2(-0.06, 0.5), Vector2(0.06, 0.5), Vector2(0.09, 0.42), Vector2(0.09, 0)]), 12), _dark)
	var ring := [Vector3(0.0, 0.26, -0.66), Vector3(0.44, 0.24, -0.1), Vector3(0.34, 0.24, 0.5), Vector3(-0.34, 0.24, 0.5), Vector3(-0.44, 0.24, -0.1)]
	var top := [Vector3(0.0, 0.42, -0.3), Vector3(0.2, 0.46, 0.0), Vector3(0.17, 0.44, 0.34), Vector3(-0.17, 0.44, 0.34), Vector3(-0.2, 0.46, 0.0)]
	var foot := [Vector3(0.0, 0.1, -0.44), Vector3(0.34, 0.08, -0.06), Vector3(0.28, 0.08, 0.4), Vector3(-0.28, 0.08, 0.4), Vector3(-0.34, 0.08, -0.06)]
	for i in 5:
		var j := (i + 1) % 5
		var out: Vector3 = (ring[i] + ring[j]) * Vector3(1, 0, 1) + Vector3(0, 0, 0.0001)
		LowPoly.part(turret, _panel(PackedVector3Array([ring[i], ring[j], top[j], top[i]]), out + Vector3.UP * 0.5, 0.01, 0.03), _steel)
		LowPoly.part(turret, _panel(PackedVector3Array([foot[i], foot[j], ring[j], ring[i]]), out + Vector3.DOWN * 0.3, 0.0, 0.03), _gun)
	LowPoly.part(turret, _panel(PackedVector3Array(top), Vector3.UP, 0.01, 0.03), _gun)
	LowPoly.part(turret, LowPoly.box(Vector3(0, 0.3, -0.57), Vector3(0.36, 0.035, 0.05)), LowPoly.material(palette.blue, 0.0, 5.0))
	for side: float in [-1.0, 1.0]:
		for y: float in [0.33, 0.23]:  # dois trilhos por canhão, com a luz entre eles
			LowPoly.part(turret, LowPoly.box(Vector3(side * 0.13, y, -0.82), Vector3(0.07, 0.045, 0.72)), _dark)
		LowPoly.part(turret, LowPoly.box(Vector3(side * 0.13, 0.28, -0.8), Vector3(0.03, 0.05, 0.62)), _red)
		LowPoly.part(turret, LowPoly.box(Vector3(side * 0.13, 0.28, -0.62), Vector3(0.12, 0.2, 0.16)), _steel)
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


## Abre a tampa por `seconds`: vêm mísseis.
func open_bay(seconds: float) -> void:
	bay = seconds


## Acende a turbina por `seconds`: é o aviso da arrancada, e a própria.
func light_turbine(seconds: float) -> void:
	charge = seconds


## Bateu no muro com o lado `side` (−1 esquerda, +1 direita).
func thump(side: float, power: float) -> void:
	motion.thump(side, power)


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
	if plow != null and loss >= PLOW_LOSS:
		_drop(plow, Vector3(2.0, 7.0, -9.0))
		plow = null
		_break(Vector3(0, 0.8, -3.2))
	if not plates.is_empty() and loss >= ARMOR_LOSS:
		_shed()
		_break(Vector3(0, 1.2, 0.0))
	if turret != null and loss >= TURRET_LOSS:
		_drop(turret, Vector3(-3.0, 10.0, 2.0))
		turret = null
		_break(TURRET_AT)
	if is_inside_tree():
		_smoke.emitting = loss > 0.45
		_sparks.emitting = loss > 0.65


## A blindagem inteira se solta.
func _shed() -> void:
	for p in plates:
		_drop(p, Vector3(signf(p.position.x) * 6.0, 5.0, 3.0) if p.position.x != 0.0 else Vector3(0.0, 9.0, 6.0))
	plates.clear()


func _break(at: Vector3) -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	var home := get_tree().current_scene
	var point := global_transform * at
	Sfx.play_at(home, &"crash", point, 3.0, 0.7)
	Sfx.play_at(home, &"boom", point, 0.0, 1.2)
	ImpactFx.streaks(home, point, ImpactFx.SPARK, 60, 15.0, 0.6)
	ImpactFx.light_flash(home, point, ImpactFx.SPARK, 9.0, 16.0, 0.25)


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


## Destruído: o que ainda estava no lugar voa; fumaça e faíscas de vez.
func wreck() -> void:
	if _smoke != null:
		_smoke.emitting = true
		_sparks.emitting = true
	_shed()
	if plow != null:
		_drop(plow, Vector3(1.0, 8.0, -6.0))
		plow = null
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
	bay = maxf(0.0, bay - delta)
	charge = maxf(0.0, charge - delta)
	_open = move_toward(_open, 1.0 if bay > 0.0 else 0.0, delta * 3.5)
	for i in _doors.size():
		_doors[i].rotation.z = (1.0 if i == 0 else -1.0) * smoothstep(0.0, 1.0, _open) * DOOR_OPEN
	_burn = move_toward(_burn, 1.0 if charge > 0.0 else 0.0, delta * 4.0)
	for f in _flames:
		f.visible = _burn > 0.02
		f.scale = Vector3(1.0, _burn * (2.4 + 0.5 * sin(_time * 47.0 + f.position.x)), 1.0)
	LowPoly.glow(_jet, _burn, 5.0)
	# O núcleo pulsa; na sobrecarga, sem parar.
	_core.emission_energy_multiplier = 3.2 + 1.8 * sin(_time * (13.0 if _overdrive else 5.0))
