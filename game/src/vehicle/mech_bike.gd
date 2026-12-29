class_name MechBike
extends Node3D
## A moto esculpida no Blender (a Véspera, ADR-188) com as 32 peças que reagem do `BikeRig` (ADR-186). Três chassis no
## mesmo corpo: LEAO, a Véspera inteira, de bico e quatro turbinas; ESTRELA, de farol redondo com aba, encosto alto e um
## motor grande por lado; JAVALI, de farol com grade, entradas de ar enormes e três canos por lado. Tudo vira uma malha só, que a placa de vídeo mexe: uma moto inteira custa
## menos desenhos que a antiga. Coordenadas da moto: origem no chão, −Z à frente.

enum Frame { LEAO, ESTRELA, JAVALI }

const GLASS := Color(0.32, 0.38, 0.5, 0.42)
const PAINT_RIG := preload("res://src/fx/paint_rig.gdshader")
const INK_RIG := preload("res://src/fx/ink_rig.gdshader")
const JETS := preload("res://src/fx/jets.gdshader")
const VESPERA := preload("res://src/vehicle/models/vespera.res")  ## a moto esculpida no Blender (ADR-188)
const LOSE := [[0.4, BikeRig.CHEEK_R], [0.52, BikeRig.PANEL_L], [0.63, BikeRig.WING_R], [0.73, BikeRig.PANEL_R], [0.82, BikeRig.TOP_L], [0.88, BikeRig.SHOULDER_R], [0.94, BikeRig.FIN_L]]  ## [dano, o que cai]

var rig := BikeRig.new()
var frame := Frame.LEAO
var low_seat := false  ## sem o encosto alto do 03 (a capa da Rainha passa por ali)
var body: MeshInstance3D
var jets: MeshInstance3D
var glass: MeshInstance3D  ## vai com a pálpebra
var _mats: Array[ShaderMaterial] = []  ## todos os que recebem a pose
var _paint: ShaderMaterial
var _flame: ShaderMaterial
var _armor: Material
var _trim: Material
var _dark: Material
var _black: Material
var _steel: Material
var _copper: Material
var _gold: Material
var _flash: ShaderMaterial


## `colors`: a paleta da equipe. `livery`: parâmetros da pintura (`paint.gdshaderinc`).
func setup(p_frame: Frame, colors: Dictionary, team_light: Color, ink: Color, livery: Dictionary) -> void:
	frame = p_frame
	_armor = LowPoly.paint(colors.blue if frame == Frame.LEAO else colors.white)
	_trim = LowPoly.paint(colors.blue if frame != Frame.LEAO else colors.get("trim", (colors.blue as Color).darkened(0.25)))
	_dark = LowPoly.paint(Color(0.12, 0.12, 0.14), 0.55)
	_black = LowPoly.paint(Color(0.03, 0.03, 0.038), 0.0, LowPoly.Finish.RUBBER)
	_steel = LowPoly.paint(Color(0.5, 0.51, 0.56), 0.85)
	_copper = LowPoly.paint(Color(0.62, 0.34, 0.2), 0.8)
	_gold = LowPoly.paint(colors.gold, 0.6)
	var neon := _lit(team_light, 12)
	_vespera(neon)
	_inside(neon)
	match frame:
		Frame.LEAO:
			_retros(-1.5, 0.61, 0.07)
		Frame.ESTRELA:
			_head_round()
			_engines([[0.375, 0.65]], 0.155)
			if not low_seat:
				_backrest()
		Frame.JAVALI:
			_head_cage()
			_engines(PIPES, 0.074)
	_join(ink, livery)
	_plumes(team_light)
	push()


# --- Ferramentas ---------------------------------------------------------------------------------

func _tag(node: MeshInstance3D, part: int, painted: bool = false) -> MeshInstance3D:
	node.set_meta(&"part", part)
	return LowPoly.painted(node) if painted else node


func _add(part: int, mesh: Mesh, mat: Material, painted: bool = false) -> void:
	_tag(LowPoly.part(self, mesh, mat), part, painted)


## Bloco no meio: os pontos são da metade direita, a outra é o espelho.
func _mid(part: int, half: Array, mat: Material, bevel: float = 0.01) -> void:
	var points := PackedVector3Array()
	for p: Vector3 in half:
		points.append(p)
		if p.x > 0.0005:
			points.append(p * Vector3(-1, 1, 1))
	_add(part, LowPoly.solid(points, bevel), mat, mat == _armor or mat == _trim)


## Bloco dos dois lados: `left` é a peça da esquerda; a da direita vem logo depois (ou é a mesma, em `single`).
func _pair(left: int, right_points: Array, mat: Material, bevel: float = 0.009, single: bool = false) -> void:
	for s: float in [-1.0, 1.0]:
		var points := PackedVector3Array()
		for p: Vector3 in right_points:
			points.append(p * Vector3(s, 1, 1))
		_add(left + (1 if s > 0.0 and not single else 0), LowPoly.solid(points, bevel), mat, mat == _armor or mat == _trim)


## Os cantos de uma chapa: contorno em (z, y), de `x0` a `x1`; do lado de fora ela é menor em `inset`.
static func _slab(outline: Array, x0: float, x1: float, inset: float = 0.0) -> Array:
	var c := Vector2.ZERO
	for p: Vector2 in outline:
		c += p / outline.size()
	var out := []
	for p: Vector2 in outline:
		var q := p + (c - p).normalized() * inset
		out.append(Vector3(x0, p.y, p.x))
		out.append(Vector3(x1, q.y, q.x))
	return out


## Um anel de cantos em `z`: [x, y, x, y…].
static func _ring(z: float, xy: Array) -> Array:
	var out := []
	for i in range(0, xy.size(), 2):
		out.append(Vector3(xy[i], xy[i + 1], z))
	return out


## Cor acesa por um canal: 8 farol, 9 turbina, 10 respiros, 11 freio, 12 néon da equipe.
static func _lit(color: Color, channel: int) -> ShaderMaterial:
	var m := LowPoly.paint(color, 0.0, LowPoly.Finish.PLAIN)
	m.set_shader_parameter("kind", float(channel))
	return m


# --- A moto esculpida ----------------------------------------------------------------------------

const HEAD: Array[String] = ["Nose", "Lamp", "Wing"]  ## o que é só do bico do 01
static var _shapes := {}  ## superfície da Véspera → malha solta


## A Véspera (ADR-188), peça por peça, com as matérias e as cores daqui. O 03 e o 04 trocam a cabeça.
func _vespera(neon: Material) -> void:
	var mats := {"armor": _armor, "trim": _trim, "gold": _gold, "dark": _dark, "steel": _steel, "black": _black, "neon": neon,
			"deep": LowPoly.paint(Color(0.01, 0.028, 0.042), 0.0, LowPoly.Finish.PLAIN), "lamp": _lit(Color(1.0, 0.72, 0.22), 8), "stop": _lit(Color(1.0, 0.1, 0.06), 11),
			"rotor": _lit(Color(1.0, 0.42, 0.1), 9), "blue": _lit(Color(0.5, 0.8, 1.0), 9)}
	for i in VESPERA.get_surface_count():
		var tag := VESPERA.surface_get_name(i).split(":")
		if frame != Frame.LEAO and (HEAD.has(tag[2]) or tag[2] == "Jet"):
			continue
		if not _shapes.has(i):
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, VESPERA.surface_get_arrays(i))
			_shapes[i] = mesh
		if tag[1] == "glass":
			glass = LowPoly.part(self, _shapes[i], LowPoly.material(GLASS))
		else:
			_add(BikeRig.NAMES.find(tag[0]), _shapes[i], mats[tag[1]], tag[1] == "armor" or tag[1] == "trim")


## O que as peças descobrem ao abrir: brasa debaixo do tanque e dos painéis, radiador, pós-queimador e o néon da quilha.
func _inside(neon: Material) -> void:
	var ember := _lit(Color(1.0, 0.45, 0.12), 10)
	_mid(BikeRig.CORE, _ring(-0.62, [0.05, 1.0, 0.13, 0.96, 0.15, 0.9]) + _ring(-0.06, [0.05, 1.0, 0.13, 0.96, 0.15, 0.9]), _dark, 0.012)
	for k in 5:
		_mid(BikeRig.CORE, _ring(-0.56 + 0.1 * k, [0.055, 1.008, 0.14, 0.965, 0.14, 0.93]) + _ring(-0.52 + 0.1 * k, [0.055, 1.008, 0.14, 0.965, 0.14, 0.93]), ember, 0.003)
	for k in 3:
		_pair(BikeRig.CORE, _slab([Vector2(-0.62 + 0.18 * k, 0.8), Vector2(-0.54 + 0.18 * k, 0.8), Vector2(-0.54 + 0.18 * k, 0.62), Vector2(-0.62 + 0.18 * k, 0.62)], 0.3, 0.376), ember, 0.004, true)
	for k in 5:
		_add(BikeRig.SINK, LowPoly.box(Vector3(-0.056 + 0.028 * k, 1.05, 0.72), Vector3(0.008, 0.1, 0.18)), ember)
	_mid(BikeRig.SINK, _ring(0.62, [0.05, 1.11, 0.075, 1.1, 0.075, 1.085]) + _ring(0.83, [0.05, 1.13, 0.075, 1.12, 0.075, 1.105]), _trim, 0.006)
	_mid(BikeRig.KEEL, _ring(-0.72, [0.1, 0.372, 0.1, 0.355]) + _ring(0.3, [0.1, 0.372, 0.1, 0.355]), neon, 0.003)
	# O pós-queimador do meio: só acende no turbo.
	_add(BikeRig.CORE, LowPoly.lathe(Vector3(0, 0.66, 0.75), Vector3.BACK, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.06), Vector2(0.1, 0.08), Vector2(0.3, 0.08), Vector2(0.36, 0.068), Vector2(0.48, 0.095), Vector2(0.48, 0.08), Vector2(0.34, 0.05), Vector2(0.34, 0)]), 12), _dark)
	_add(BikeRig.CORE, LowPoly.lathe(Vector3(0, 0.66, 1.095), Vector3.BACK, PackedVector2Array([Vector2(0, 0.054), Vector2(0.01, 0.035), Vector2(0.012, 0)]), 10), _lit(Color(0.45, 0.75, 1.0), 10))


## Os motores de dentro das carcaças: um só, grande, no 03; três canos no 04.
func _engines(axes: Array, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		var side := 1 if s > 0.0 else 0
		for at: Array in axes:
			_turbine(BikeRig.POD_L + side, Vector3(s * float(at[0]), at[1], 0), r, 0.72, 1.33)
			_bell(BikeRig.NOZZLE_L + side, Vector3(s * float(at[0]), at[1], 0), r * 1.08, 1.31)


## O encosto alto e costurado do 03.
func _backrest() -> void:
	for k in 6:
		var u := k / 5.0
		_add(BikeRig.TAIL, LowPoly.box(Vector3(0, 1.05 + 0.24 * u, 0.6 + 0.12 * u), Vector3(0.24 - 0.05 * u, 0.046, 0.07), Basis(Vector3.RIGHT, 0.27)), LowPoly.paint(Color(0.72, 0.68, 0.6), 0.0, LowPoly.Finish.RUBBER))


# --- Peças comuns --------------------------------------------------------------------------------

# --- Cabeças -------------------------------------------------------------------------------------

## 03: carenagem de vidro alto, farol redondo grande debaixo de uma aba de viseira.
func _head_round() -> void:
	_mid(BikeRig.CORE, _ring(-0.6, [0, 1.03, 0.15, 1.0, 0.24, 0.87, 0.2, 0.7]) + _ring(-0.98, [0, 0.96, 0.13, 0.94, 0.19, 0.83, 0.15, 0.66]) + _ring(-1.24, [0, 0.87, 0.09, 0.86, 0.14, 0.77, 0.1, 0.655, 0, 0.645]), _armor, 0.012)
	_add(BikeRig.CORE, LowPoly.lathe(Vector3(0, 0.755, -1.2), Vector3(0, -0.06, -1), PackedVector2Array([Vector2(0, 0.125), Vector2(0.13, 0.13), Vector2(0.14, 0.122), Vector2(0.14, 0.108), Vector2(0.1, 0.1)]), 14), _steel)
	_add(BikeRig.CORE, LowPoly.lathe(Vector3(0, 0.755, -1.2), Vector3(0, -0.06, -1), PackedVector2Array([Vector2(0.1, 0.105), Vector2(0.125, 0.08), Vector2(0.14, 0.04), Vector2(0.143, 0)]), 14), _lit(Color(1.0, 0.74, 0.26), 8))
	# A aba: uma viseira de boné por cima do farol.
	_mid(BikeRig.VISOR, _ring(-1.12, [0, 0.93, 0.1, 0.905, 0.17, 0.82, 0.155, 0.8]) + _ring(-1.44, [0, 0.905, 0.085, 0.885, 0.15, 0.825, 0.14, 0.812]), _armor, 0.01)
	_mid(BikeRig.JAW, _ring(-0.8, [0.19, 0.62, 0.17, 0.42, 0.0, 0.4]) + _ring(-1.14, [0.13, 0.64, 0.11, 0.5, 0, 0.48]), _dark, 0.012)
	for k in 3:
		_mid(BikeRig.JAW, _ring(-1.12 + 0.07 * k, [0.12 + 0.012 * k, 0.6 - 0.05 * k, 0.12 + 0.012 * k, 0.585 - 0.05 * k]) + _ring(-1.17 + 0.07 * k, [0.11 + 0.012 * k, 0.6 - 0.05 * k, 0.11 + 0.012 * k, 0.585 - 0.05 * k]), _steel, 0.003)
	_retros(-1.08, 0.58, 0.075)
	_canards(Vector3(0.17, 0.72, -1.14), Vector3(0.2, 0.7, -0.84), Vector3(0.47, 0.7, -0.76), Vector3(0.44, 0.7, -0.94))
	_pair(BikeRig.CHEEK_L, _ring(-0.6, [0.18, 0.86, 0.31, 0.79, 0.325, 0.66, 0.2, 0.62]) + _ring(-1.04, [0.15, 0.78, 0.215, 0.75, 0.22, 0.65, 0.15, 0.62]), _armor)
	_pair(BikeRig.CHEEK_L, _slab([Vector2(-0.96, 0.735), Vector2(-0.74, 0.79), Vector2(-0.7, 0.755), Vector2(-0.93, 0.7)], 0.2, 0.285, 0.004), _trim, 0.004)


## 04: dois faróis quadrados um em cima do outro, atrás de uma grade de tubo, e duas bocas de ar.
func _head_cage() -> void:
	_mid(BikeRig.CORE, _ring(-0.6, [0, 1.02, 0.14, 1.0, 0.22, 0.88, 0.19, 0.66]) + _ring(-1.0, [0, 0.98, 0.13, 0.96, 0.17, 0.86, 0.16, 0.62]) + _ring(-1.16, [0, 0.95, 0.12, 0.94, 0.15, 0.88, 0.14, 0.6]), _armor, 0.012)
	_mid(BikeRig.VISOR, _ring(-1.06, [0, 1.0, 0.13, 0.98, 0.17, 0.9]) + _ring(-1.26, [0, 0.955, 0.12, 0.95, 0.155, 0.92, 0.0, 0.92]), _dark, 0.01)
	for k in 2:
		var y := 0.845 - 0.145 * k
		_mid(BikeRig.CORE, _ring(-1.1, [0.13, y + 0.066, 0.13, y - 0.066]) + _ring(-1.21, [0.125, y + 0.06, 0.125, y - 0.06]), _black)
		_mid(BikeRig.CORE, _ring(-1.17, [0.11, y + 0.05, 0.11, y - 0.05]) + _ring(-1.225, [0.1, y + 0.045, 0.1, y - 0.045]), _lit(Color(1.0, 0.74, 0.26), 8), 0.006)
		# A grade: barras deitadas que dobram para trás e duas em pé.
		for b: float in [0.035, -0.035]:
			_add(BikeRig.JAW, LowPoly.tube(PackedVector3Array([Vector3(-0.18, y + b, -1.08), Vector3(-0.165, y + b, -1.27), Vector3(0.165, y + b, -1.27), Vector3(0.18, y + b, -1.08)]), PackedVector2Array([Vector2.ONE * 0.011, Vector2.ONE * 0.011, Vector2.ONE * 0.011, Vector2.ONE * 0.011]), 4), _steel)
	for s: float in [-1.0, 1.0]:
		_add(BikeRig.JAW, LowPoly.frustum(Vector3(s * 0.13, 0.925, -1.265), Vector3(s * 0.13, 0.61, -1.265), 0.011, 0.011, 4), _steel)
	_mid(BikeRig.JAW, _ring(-0.8, [0.18, 0.6, 0.15, 0.42, 0.0, 0.38]) + _ring(-1.12, [0.14, 0.59, 0.12, 0.48, 0, 0.46]), _dark, 0.012)
	_mid(BikeRig.JAW, _ring(-1.0, [0.1, 0.57, 0.08, 0.47]) + _ring(-1.16, [0.09, 0.565, 0.075, 0.485]), _steel)
	_retros(-1.06, 0.6, 0.08)
	_canards(Vector3(0.24, 0.36, -0.98), Vector3(0.24, 0.35, -0.72), Vector3(0.46, 0.31, -0.7), Vector3(0.44, 0.31, -0.84))
	# As bocas de ar: moldura de aço, três aletas e o escuro de dentro.
	_pair(BikeRig.CHEEK_L, _ring(-0.58, [0.18, 0.9, 0.33, 0.86, 0.35, 0.7, 0.2, 0.62]) + _ring(-1.0, [0.17, 0.88, 0.33, 0.85, 0.34, 0.68, 0.17, 0.64]), _armor)
	_pair(BikeRig.CHEEK_L, _ring(-0.96, [0.165, 0.895, 0.342, 0.86, 0.352, 0.67, 0.165, 0.63]) + _ring(-1.05, [0.175, 0.87, 0.325, 0.845, 0.335, 0.685, 0.175, 0.65]), _steel, 0.012)
	_pair(BikeRig.CHEEK_L, _ring(-1.0, [0.195, 0.85, 0.305, 0.83, 0.315, 0.7, 0.195, 0.67]) + _ring(-1.053, [0.195, 0.85, 0.305, 0.83, 0.315, 0.7, 0.195, 0.67]), _black, 0.004)
	for k in 3:
		var y := 0.81 - 0.05 * k
		_pair(BikeRig.CHEEK_L, _ring(-1.045, [0.195, y + 0.006, 0.31, y, 0.31, y - 0.012, 0.195, y - 0.006]) + _ring(-1.07, [0.195, y - 0.008, 0.31, y - 0.014, 0.31, y - 0.022, 0.195, y - 0.016]), _steel, 0.002)


## Os retrofoguetes, escondidos atrás do queixo até a freada.
func _retros(z: float, y: float, x: float) -> void:
	for s: float in [-1.0, 1.0]:
		_add(BikeRig.CORE, LowPoly.lathe(Vector3(s * x, y, z + 0.1), Vector3(0, -0.12, -1), PackedVector2Array([Vector2(0, 0.026), Vector2(0.07, 0.024), Vector2(0.12, 0.036), Vector2(0.12, 0.03), Vector2(0.08, 0.016), Vector2(0.08, 0)]), 8), _copper)
		_retro_at[1 if s > 0.0 else 0] = Vector3(s * x, y - 0.012, z - 0.02)


var _retro_at := [Vector3.ZERO, Vector3.ZERO]


func _canards(front: Vector3, back: Vector3, tip_back: Vector3, tip_front: Vector3) -> void:
	var points := []
	for v: Vector3 in [Vector3(0, 0.014, 0), Vector3(0, -0.014, 0)]:
		points.append_array([front + v, back + v, tip_back + v * 0.45, tip_front + v * 0.45])
	_pair(BikeRig.CANARD_L, points, _armor if frame == Frame.LEAO else _trim, 0.006)


# --- Corpo ---------------------------------------------------------------------------------------

# --- Turbinas ------------------------------------------------------------------------------------

const PODS := [[0.375, 0.759], [0.375, 0.543]]  ## [x, y] do eixo de cada turbina
const PIPES := [[0.375, 0.81], [0.375, 0.65], [0.375, 0.49]]


## A turbina nua: só se vê com a carcaça aberta. Rotor aceso entre anéis de aço.
func _turbine(part: int, at: Vector3, r: float, from: float, to: float) -> void:
	var n := to - from
	_add(part, LowPoly.lathe(at + Vector3(0, 0, from), Vector3.BACK, PackedVector2Array([Vector2(0, 0), Vector2(0, r * 0.7), Vector2(n * 0.12, r), Vector2(n * 0.3, r), Vector2(n * 0.32, r * 0.8), Vector2(n * 0.88, r * 0.8), Vector2(n * 0.9, r), Vector2(n, r * 0.95), Vector2(n, 0)]), 12), _dark)
	_add(part, LowPoly.lathe(at + Vector3(0, 0, from + n * 0.33), Vector3.BACK, PackedVector2Array([Vector2(0, r * 0.88), Vector2(n * 0.52, r * 0.88)]), 12), _lit(Color(1.0, 0.42, 0.1), 9))
	for k in 4:
		_add(part, LowPoly.lathe(at + Vector3(0, 0, from + n * (0.37 + 0.13 * k)), Vector3.BACK, PackedVector2Array([Vector2(0, r * 0.86), Vector2(0, r * 1.01), Vector2(n * 0.05, r * 1.01), Vector2(n * 0.05, r * 0.86)]), 12), _steel)


func _bell(part: int, at: Vector3, r: float, z: float) -> void:
	_add(part, LowPoly.lathe(at + Vector3(0, 0, z), Vector3.BACK, PackedVector2Array([Vector2(0, r * 0.75), Vector2(0.02, r * 0.95), Vector2(0.05, r * 0.95), Vector2(0.06, r * 0.82), Vector2(0.14, r * 1.02), Vector2(0.14, r * 0.88), Vector2(0.05, r * 0.6), Vector2(0.05, 0)]), 12), _copper)
	_add(part, LowPoly.lathe(at + Vector3(0, 0, z + 0.054), Vector3.BACK, PackedVector2Array([Vector2(0, r * 0.6), Vector2(0.01, r * 0.35), Vector2(0.012, 0)]), 10), _lit(Color(0.5, 0.8, 1.0), 9))


# --- Juntar e mexer ------------------------------------------------------------------------------

func _join(ink: Color, livery: Dictionary) -> void:
	var nodes: Array[MeshInstance3D] = []
	for child in get_children():
		if child != glass:
			nodes.append(child as MeshInstance3D)
	_paint = ShaderMaterial.new()
	_paint.shader = PAINT_RIG
	_paint.set_shader_parameter("detail_tex", SceneLook.detail())
	_paint.set_shader_parameter("baked", true)
	for key: String in livery:
		_paint.set_shader_parameter(key, livery[key])
	body = LowPoly.part(self, LowPoly._bake(nodes), _paint, "Corpo")
	body.lod_bias = 0.7
	body.set_meta(&"rig", true)
	var trace := ShaderMaterial.new()
	trace.shader = INK_RIG
	trace.set_shader_parameter("far_ink", ink)
	var line := LowPoly.part(self, body.mesh, trace, "Traco")
	line.lod_bias = 0.5
	line.set_meta(&"ink", true)
	for node in [body, line]:
		(node as MeshInstance3D).custom_aabb = AABB(Vector3(-0.9, 0.0, -2.0), Vector3(1.8, 1.8, 3.6))
	_mats = [_paint, trace]
	for node in nodes:
		remove_child(node)
		node.free()


## Os jatos: chama de fora e miolo, com a base no bocal da peça.
func _plumes(_team_light: Color) -> void:
	var b := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "i": PackedInt32Array()}
	var axes: Array = {Frame.LEAO: PODS, Frame.ESTRELA: [[0.375, 0.65]], Frame.JAVALI: PIPES}[frame]
	var wide: float = {Frame.LEAO: 0.078, Frame.ESTRELA: 0.13, Frame.JAVALI: 0.06}[frame]
	for s: float in [-1.0, 1.0]:
		var r := 1 if s > 0.0 else 0
		for k in axes.size():
			_plume(b, mini(k, 1) + r * 2, BikeRig.NOZZLE_L + r, Vector3(s * float(axes[k][0]), axes[k][1], 1.45), Vector3.BACK, wide, 1.15 if frame != Frame.ESTRELA else 1.4)
		for f in 2:
			var part := (BikeRig.JET_FL if f == 0 else BikeRig.JET_RL) + r
			var way := Vector3(s * 0.38, -0.925, 0).normalized()
			_plume(b, 4 + f * 2 + r, part, BikeRig.pivot_of(part) + way * 0.25, way, 0.04, 0.62)
		_plume(b, 8 + r, BikeRig.CORE, _retro_at[r], Vector3(s * 0.14, -0.14, -1).normalized(), 0.03, 0.85)
		_plume(b, 11 + r, BikeRig.SHOULDER_L + r, Vector3(s * 0.2, 0.97, -0.3), Vector3(s * 0.7, 0.55, 0.6).normalized(), 0.05, 0.75, 3.0)
		_plume(b, 13 + r, BikeRig.TOP_L + r, Vector3(s * 0.42, 0.9, 0.85), Vector3(s * 0.75, 0.6, 0.3).normalized(), 0.05, 0.5, 3.0)
	_plume(b, 10, BikeRig.CORE, Vector3(0, 0.66, 1.2), Vector3.BACK, 0.08, 1.7)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b.v
	arrays[Mesh.ARRAY_NORMAL] = b.n
	arrays[Mesh.ARRAY_COLOR] = b.c
	arrays[Mesh.ARRAY_TEX_UV] = b.uv
	arrays[Mesh.ARRAY_TEX_UV2] = b.uv2
	arrays[Mesh.ARRAY_INDEX] = b.i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_flame = ShaderMaterial.new()
	_flame.shader = JETS
	jets = LowPoly.part(self, mesh, _flame, "Jatos")
	jets.set_meta(&"ink", true)  # o clarão de golpe não passa por cima do fogo
	jets.custom_aabb = AABB(Vector3(-1.6, -0.5, -2.6), Vector3(3.2, 2.6, 6.2))
	_mats.append(_flame)


static func _plume(b: Dictionary, id: int, part: int, at: Vector3, way: Vector3, r: float, length: float, spread: float = 0.0) -> void:
	var u := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := way.cross(u)
	for core: float in [0.0, 1.0]:
		var base: int = b.v.size()
		for ring in 6:
			var t := ring / 5.0
			var wide := r * (1.0 + 0.35 * sin(minf(t * 2.4, 1.0) * PI)) * (1.0 - t * t) if spread == 0.0 else r * (1.0 + spread * t)
			for k in 8:
				var a := TAU * k / 8.0
				b.v.append(at + (u * cos(a) + w * sin(a)) * wide * (0.55 if core > 0.0 else 1.0))
				b.n.append(way)
				b.c.append(Color(length * (0.72 if core > 0.0 else 1.0), 0, 0))
				b.uv.append(Vector2(t, id))
				b.uv2.append(Vector2(core, part * 2.0))
		for ring in 5:
			for k in 8:
				var q := base + ring * 8 + k
				var q2 := base + ring * 8 + (k + 1) % 8
				b.i.append_array(PackedInt32Array([q, q2, q + 8, q2, q2 + 8, q + 8]))


## O clarão de golpe passa pela mesma pose.
func flash_with(mat: ShaderMaterial) -> void:
	_flash = mat
	body.material_overlay = mat
	_mats.append(mat)
	push()


## Manda a pose para a placa de vídeo.
func push() -> void:
	for m in _mats:
		m.set_shader_parameter("rig", rig.pose)
	_paint.set_shader_parameter("lamps", rig.lamps)
	_paint.set_shader_parameter("hurt", rig.wear)
	_flame.set_shader_parameter("force", rig.jets)
	_flame.set_shader_parameter("burn", rig.over.x)


## Moto batida (0 a 1 perdido): as peças ficam frouxas e algumas vão embora. Devolve o que caiu agora.
func wear_out(loss: float) -> Array[int]:
	rig.wear = smoothstep(0.3, 0.95, loss)
	var gone: Array[int] = []
	for one: Array in LOSE:
		if loss > float(one[0]) and not rig.lost.has(one[1]):
			rig.lost[one[1]] = true
			gone.append(one[1])
	return gone


## Moto batida: solta no mundo as chapas que caem agora. `speed`: m/s da moto.
func shed(loss: float, speed: float) -> void:
	for part in wear_out(loss):
		if not is_inside_tree() or not is_visible_in_tree():
			continue
		var fly: Node3D = preload("res://src/weapons/falling_part.gd").new()
		fly.add_child(loose(part))
		(get_tree().current_scene if get_tree().current_scene != null else get_tree().root).add_child(fly)
		var at := BikeRig.pivot_of(part)
		fly.global_transform = global_transform * rig.frame_of(part) * Transform3D(Basis.IDENTITY, at)
		var axes := global_basis.orthonormalized()
		fly.set("velocity", axes.x * signf(at.x) * 3.5 + axes.y * 4.0 - axes.z * speed * 0.7)
		fly.set("life", 2.5)
		rig.hit(0.8, signf(at.x))


## Uma peça solta, igual à que caiu, no espaço da moto e com o próprio meio na origem.
func loose(part: int) -> Node3D:
	var only := PackedVector4Array()
	only.resize(BikeRig.COUNT * 2)
	var middle := BikeRig.pivot_of(part)
	only[part * 2] = Vector4(0, 0, 0, 1)
	only[part * 2 + 1] = Vector4(-middle.x, -middle.y, -middle.z, 1)
	var node := Node3D.new()
	for from: MeshInstance3D in [body, get_node("Traco")]:
		var mat := (from.material_override as ShaderMaterial).duplicate() as ShaderMaterial
		mat.set_shader_parameter("rig", only)
		LowPoly.part(node, from.mesh, mat).custom_aabb = AABB(Vector3.ONE * -0.6, Vector3.ONE * 1.2)
	return node
