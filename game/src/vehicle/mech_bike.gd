class_name MechBike
extends Node3D
## A moto de blindagem facetada e peças que reagem (ADR-186). Três chassis, com as mesmas 32 peças do `BikeRig`:
## LEAO, de bico e quatro turbinas; ESTRELA, de farol redondo com aba e encosto alto; JAVALI, de farol com grade,
## entradas de ar enormes e canos redondos. Tudo vira uma malha só, que a placa de vídeo mexe: uma moto inteira custa
## menos desenhos que a antiga. Coordenadas da moto: origem no chão, −Z à frente.

enum Frame { LEAO, ESTRELA, JAVALI }

const GLASS := Color(0.32, 0.38, 0.5, 0.42)
const PAINT_RIG := preload("res://src/fx/paint_rig.gdshader")
const INK_RIG := preload("res://src/fx/ink_rig.gdshader")
const JETS := preload("res://src/fx/jets.gdshader")
const LOSE := [[0.45, BikeRig.CHEEK_R], [0.6, BikeRig.WING_L], [0.72, BikeRig.PANEL_L], [0.84, BikeRig.SHOULDER_R], [0.92, BikeRig.FIN_L]]  ## [dano, o que cai]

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
	_chassis(neon)
	_bars()
	match frame:
		Frame.LEAO:
			_head_beak()
			_seat(false)
			_pods_hex()
		Frame.ESTRELA:
			_head_round()
			_seat(not low_seat)
			_pods_hex()
		Frame.JAVALI:
			_head_cage()
			_seat(false)
			_pods_round()
	_shell(neon)
	_tail(neon)
	_verniers()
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


# --- Peças comuns --------------------------------------------------------------------------------

## Miolo escuro, motor, quadro de trás, pedaleiras e as placas que a seguram no ar.
func _chassis(neon: Material) -> void:
	_mid(BikeRig.CORE, _ring(-0.8, [0.15, 0.7, 0.18, 0.5, 0.12, 0.34]) + _ring(-0.14, [0.14, 0.82, 0.17, 0.6, 0.15, 0.34]), _dark, 0.015)
	_mid(BikeRig.CORE, _ring(-0.2, [0.1, 0.86, 0.13, 0.7]) + _ring(1.0, [0.07, 0.93, 0.1, 0.84]), _dark)
	_mid(BikeRig.CORE, _ring(-0.16, [0.12, 0.6, 0.16, 0.5, 0.12, 0.34]) + _ring(0.42, [0.1, 0.62, 0.13, 0.5, 0.1, 0.38]), _dark, 0.014)
	for s: float in [-1.0, 1.0]:
		for cover: Array in [[Vector2(0.46, 0.06), 0.075], [Vector2(0.55, 0.3), 0.05]]:
			var at := Vector3(s * 0.145, (cover[0] as Vector2).x, (cover[0] as Vector2).y)
			var r: float = cover[1]
			_add(BikeRig.CORE, LowPoly.lathe(at, Vector3(s, 0, 0), PackedVector2Array([Vector2(0, r * 1.08), Vector2(0.018, r * 1.08), Vector2(0.03, r * 0.94), Vector2(0.034, r * 0.5), Vector2(0.044, r * 0.45), Vector2(0.044, 0)]), 10), _steel)
		# Braço do quadro até as turbinas, com amortecedor.
		_add(BikeRig.CORE, LowPoly.frustum(Vector3(s * 0.1, 0.84, 0.3), Vector3(s * 0.2, 0.6, 0.56), 0.026, 0.022, 7), _steel)
		_add(BikeRig.CORE, LowPoly.frustum(Vector3(s * 0.11, 0.46, 0.3), Vector3(s * 0.22, 0.56, 0.6), 0.03, 0.026, 7), _dark)
		# Pedaleira: chapa recortada, eixo e pedal.
		_add(BikeRig.CORE, LowPoly.plate(PackedVector2Array([Vector2(0.06, 0.36), Vector2(0.2, 0.42), Vector2(0.33, 0.6), Vector2(0.29, 0.62), Vector2(0.17, 0.5), Vector2(0.08, 0.44)]), 0.016, 0.004, Transform3D(LowPoly.SIDE, Vector3(s * 0.185, 0, 0))), _steel)
		_add(BikeRig.CORE, LowPoly.box(Vector3(s * 0.23, 0.425, 0.15), Vector3(0.1, 0.018, 0.04)), _black)
		_add(BikeRig.CORE, LowPoly.box(Vector3(s * 0.12, 0.262, 0.72), Vector3(0.09, 0.02, 0.3)), _dark)
		_add(BikeRig.CORE, LowPoly.box(Vector3(s * 0.12, 0.25, 0.72), Vector3(0.07, 0.014, 0.26)), neon)
	# Aletas do motor.
	for k in 5:
		_add(BikeRig.CORE, LowPoly.box(Vector3(0, 0.6 + 0.032 * k, 0.02 + 0.016 * k), Vector3(0.29 - 0.012 * absf(k - 2.0), 0.012, 0.22), Basis(Vector3.RIGHT, 0.3)), _steel)
	# O pós-queimador do meio: só acende no turbo.
	_add(BikeRig.CORE, LowPoly.lathe(Vector3(0, 0.66, 0.55), Vector3.BACK, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.08), Vector2(0.1, 0.105), Vector2(0.4, 0.105), Vector2(0.46, 0.085), Vector2(0.56, 0.115), Vector2(0.56, 0.1), Vector2(0.42, 0.06), Vector2(0.42, 0)]), 12), _dark)
	_add(BikeRig.CORE, LowPoly.lathe(Vector3(0, 0.66, 0.975), Vector3.BACK, PackedVector2Array([Vector2(0, 0.066), Vector2(0.01, 0.04), Vector2(0.012, 0)]), 10), _lit(Color(0.45, 0.75, 1.0), 10))


func _bars() -> void:
	for s: float in [-1.0, 1.0]:
		var root := Vector3(s * 0.1, 1.0, -0.57)
		var tip := Vector3(s * 0.4, 0.98, -0.52)
		var dir := (tip - root).normalized()
		_add(BikeRig.BARS, LowPoly.lathe(root, dir, PackedVector2Array([Vector2(0, 0.013), Vector2(0.16, 0.013), Vector2(0.162, 0.021), Vector2(0.178, 0.021), Vector2(0.18, 0.019), Vector2(0.28, 0.019), Vector2(0.282, 0.022), Vector2(0.302, 0.022), Vector2(0.304, 0)]), 8), _black)
		_add(BikeRig.BARS, LowPoly.tube(PackedVector3Array([root + dir * 0.15 + Vector3(0, 0.01, -0.025), root + dir * 0.19 + Vector3(0, 0.008, -0.055), root + dir * 0.3 + Vector3(0, 0.0, -0.05)]), PackedVector2Array([Vector2(0.007, 0.004), Vector2(0.006, 0.004), Vector2(0.004, 0.003)]), 4), _steel)
		_add(BikeRig.BARS, LowPoly.box(root + dir * 0.1 + Vector3(0, 0.025, -0.01), Vector3(0.05, 0.035, 0.05)), _dark)


## Para-brisa em três faces, que sobe e desce com a pálpebra.
func _screen(low: Vector3, high: Vector3, wide_low: float, wide_high: float) -> void:
	var b := LowPoly.Build.new()
	var rows := []
	for r in 2:
		var c := low if r == 0 else high
		var w := wide_low if r == 0 else wide_high
		rows.append([c + Vector3(-w, -0.02, w * 0.9), c + Vector3(-w * 0.5, 0, 0), c + Vector3(w * 0.5, 0, 0), c + Vector3(w, -0.02, w * 0.9)])
	for i in 3:
		b.flat_quad(rows[0][i], rows[1][i], rows[1][i + 1], rows[0][i + 1])
	glass = LowPoly.part(self, b.commit(), LowPoly.material(GLASS))
	for r in 2:
		for i in 3:
			_add(BikeRig.CORE, LowPoly.frustum(rows[r][i], rows[r][i + 1], 0.007, 0.007, 4), _black)
	for i: int in [0, 3]:
		_add(BikeRig.CORE, LowPoly.frustum(rows[0][i], rows[1][i], 0.008, 0.007, 4), _black)


# --- Cabeças -------------------------------------------------------------------------------------

## 01: bico comprido, olho âmbar rasgado sob a pálpebra, queixo que abre e mostra dois retrofoguetes.
func _head_beak() -> void:
	_mid(BikeRig.CORE, _ring(-0.62, [0, 1.02, 0.14, 1.0, 0.235, 0.88, 0.2, 0.72]) + _ring(-1.02, [0, 0.935, 0.12, 0.915, 0.2, 0.815, 0.17, 0.7]) + _ring(-1.44, [0, 0.745, 0.06, 0.74, 0.115, 0.7, 0.09, 0.67]), _armor, 0.012)
	_mid(BikeRig.VISOR, _ring(-1.12, [0.0, 0.915, 0.1, 0.9, 0.185, 0.81, 0.165, 0.78]) + _ring(-1.55, [0, 0.74, 0.07, 0.73, 0.13, 0.695, 0.11, 0.675]), _armor, 0.012)
	_mid(BikeRig.CORE, _ring(-1.1, [0.17, 0.74, 0.17, 0.62]) + _ring(-1.47, [0.115, 0.7, 0.115, 0.62]), _black)
	_mid(BikeRig.CORE, _ring(-1.3, [0.15, 0.7, 0.15, 0.655]) + _ring(-1.495, [0.105, 0.685, 0.11, 0.65]), _lit(Color(1.0, 0.72, 0.22), 8), 0.006)
	_mid(BikeRig.CORE, _ring(-0.88, [0.12, 0.74, 0.21, 0.67, 0.24, 0.56, 0.22, 0.53]) + _ring(-1.3, [0.13, 0.66, 0.2, 0.63, 0.22, 0.56, 0.2, 0.535]) + _ring(-1.68, [0, 0.635, 0.085, 0.63, 0.12, 0.585, 0.11, 0.55]), _armor, 0.012)
	_mid(BikeRig.JAW, _ring(-0.88, [0.225, 0.525, 0.18, 0.4, 0.0, 0.37]) + _ring(-1.3, [0.2, 0.528, 0.15, 0.42, 0, 0.4]) + _ring(-1.62, [0.105, 0.543, 0.075, 0.475, 0, 0.465]), _armor, 0.012)
	_mid(BikeRig.CORE, _ring(-0.9, [0.16, 0.56, 0.12, 0.45]) + _ring(-1.45, [0.1, 0.56, 0.07, 0.5]), _black)
	_retros(-1.44, 0.525, 0.06)
	_canards(Vector3(0.18, 0.485, -1.36), Vector3(0.21, 0.485, -1.0), Vector3(0.54, 0.43, -0.9), Vector3(0.5, 0.43, -1.05))
	_screen(Vector3(0, 0.945, -1.1), Vector3(0, 1.22, -0.72), 0.135, 0.115)
	_pair(BikeRig.CHEEK_L, _ring(-0.6, [0.2, 0.9, 0.325, 0.84, 0.335, 0.75, 0.22, 0.7]) + _ring(-1.16, [0.17, 0.8, 0.225, 0.77, 0.23, 0.72, 0.17, 0.69]), _armor)
	_pair(BikeRig.CHEEK_L, [Vector3(0.245, 0.785, -1.06), Vector3(0.303, 0.8, -0.8), Vector3(0.312, 0.76, -0.8), Vector3(0.25, 0.74, -1.06), Vector3(0.2, 0.76, -0.95)], _black, 0.004)
	_pair(BikeRig.CHEEK_L, [Vector3(0.2, 0.86, -0.86), Vector3(0.255, 0.835, -0.86), Vector3(0.21, 0.89, -0.8), Vector3(0.265, 0.865, -0.8), Vector3(0.2, 0.84, -0.79), Vector3(0.27, 0.835, -0.79)], _trim, 0.005)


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
	_screen(Vector3(0, 0.955, -1.12), Vector3(0, 1.27, -0.68), 0.15, 0.12)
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
	_screen(Vector3(0, 0.99, -1.04), Vector3(0, 1.21, -0.72), 0.14, 0.11)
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

func _shell(neon: Material) -> void:
	# Tanque facetado e a tampa.
	_mid(BikeRig.CORE, _ring(-0.62, [0, 1.0, 0.12, 0.985, 0.18, 0.9, 0.16, 0.8]) + _ring(-0.36, [0, 1.075, 0.12, 1.06, 0.215, 0.95, 0.19, 0.8]) + _ring(0.06, [0, 0.985, 0.085, 0.97, 0.13, 0.9, 0.12, 0.8]), _armor, 0.014)
	_add(BikeRig.CORE, LowPoly.lathe(Vector3(0, 1.052, -0.27), Vector3(0, 1, 0.21), PackedVector2Array([Vector2(0, 0.054), Vector2(0.014, 0.05), Vector2(0.014, 0.034), Vector2(0.02, 0.03), Vector2(0.02, 0)]), 12), _steel)
	# Respiro aceso, escondido debaixo da ombreira.
	_pair(BikeRig.CORE, _ring(-0.58, [0.15, 0.93, 0.225, 0.9, 0.22, 0.83]) + _ring(-0.3, [0.17, 0.94, 0.222, 0.91, 0.215, 0.83]), _lit(Color(1.0, 0.45, 0.12), 10), 0.004, true)
	_pair(BikeRig.SHOULDER_L, _ring(-0.7, [0.17, 0.985, 0.25, 0.965, 0.335, 0.88, 0.29, 0.81, 0.2, 0.82]) + _ring(-0.42, [0.19, 1.02, 0.25, 0.99, 0.345, 0.885, 0.29, 0.81, 0.2, 0.82]) + _ring(-0.2, [0.19, 0.96, 0.23, 0.94, 0.255, 0.89, 0.23, 0.85]), _armor, 0.011)
	_pair(BikeRig.SHOULDER_L, _ring(-0.708, [0.215, 0.945, 0.25, 0.935, 0.305, 0.88, 0.28, 0.835, 0.215, 0.84]) + _ring(-0.66, [0.215, 0.945, 0.25, 0.935, 0.305, 0.88, 0.28, 0.835, 0.215, 0.84]), _black, 0.004)
	# Painel do número: a placa grande do lado, com a boca de ar na frente.
	var outline := [Vector2(-0.82, 0.66), Vector2(-0.66, 0.735), Vector2(-0.3, 0.72), Vector2(-0.15, 0.6), Vector2(-0.15, 0.44), Vector2(-0.28, 0.34), Vector2(-0.64, 0.35), Vector2(-0.8, 0.46)]
	if frame == Frame.JAVALI:
		outline = [Vector2(-0.84, 0.6), Vector2(-0.8, 0.66), Vector2(-0.5, 0.7), Vector2(-0.12, 0.68), Vector2(-0.12, 0.48), Vector2(-0.24, 0.34), Vector2(-0.8, 0.32), Vector2(-0.84, 0.36)]
	elif frame == Frame.ESTRELA:
		outline = [Vector2(-0.86, 0.62), Vector2(-0.6, 0.74), Vector2(-0.24, 0.73), Vector2(-0.12, 0.62), Vector2(-0.2, 0.42), Vector2(-0.34, 0.35), Vector2(-0.7, 0.33), Vector2(-0.82, 0.42)]
	_pair(BikeRig.PANEL_L, _slab(outline, 0.225, 0.318, 0.035), _armor, 0.012)
	_pair(BikeRig.CORE, _slab([Vector2(-0.88, 0.63), Vector2(-0.8, 0.68), Vector2(-0.5, 0.68), Vector2(-0.5, 0.38), Vector2(-0.8, 0.38), Vector2(-0.87, 0.45)], 0.13, 0.27), _black, 0.01, true)
	for k in 4:
		_add(BikeRig.CORE, LowPoly.box(Vector3(-0.21, 0.46 + 0.055 * k, -0.885), Vector3(0.11, 0.012, 0.05), Basis(Vector3.RIGHT, 0.5)), _steel)
		_add(BikeRig.CORE, LowPoly.box(Vector3(0.21, 0.46 + 0.055 * k, -0.885), Vector3(0.11, 0.012, 0.05), Basis(Vector3.RIGHT, 0.5)), _steel)
	# Coxim entre o painel e o banco, com o respiro que só aparece com o painel aberto.
	_pair(BikeRig.CORE, _slab([Vector2(-0.3, 0.8), Vector2(0.1, 0.84), Vector2(0.4, 0.86), Vector2(0.36, 0.78), Vector2(0.05, 0.7), Vector2(-0.2, 0.7)], 0.12, 0.185, 0.008), _armor, 0.008, true)
	_pair(BikeRig.CORE, _slab([Vector2(-0.5, 0.64), Vector2(-0.18, 0.64), Vector2(-0.18, 0.42), Vector2(-0.5, 0.42)], 0.2, 0.232), _lit(Color(1.0, 0.45, 0.12), 10), 0.004, true)
	# Quilha.
	var keel := [_ring(-0.9, [0.0, 0.24, 0.15, 0.25, 0.215, 0.34, 0.2, 0.39]), _ring(-0.2, [0, 0.2, 0.17, 0.21, 0.255, 0.3, 0.24, 0.35]), _ring(0.5, [0, 0.25, 0.1, 0.26, 0.17, 0.35, 0.15, 0.39])]
	_mid(BikeRig.KEEL, keel[0] + keel[1] + keel[2], _armor, 0.012)
	_pair(BikeRig.KEEL, [Vector3(0.238, 0.315, -0.66), Vector3(0.262, 0.297, -0.18), Vector3(0.262, 0.283, -0.18), Vector3(0.238, 0.3, -0.66), Vector3(0.2, 0.3, -0.4)], neon, 0.002, true)
	_mid(BikeRig.KEEL, _ring(-0.74, [0.13, 0.232, 0.13, 0.215]) + _ring(-0.36, [0.14, 0.205, 0.14, 0.19]), _dark, 0.004)
	_mid(BikeRig.KEEL, _ring(-0.72, [0.1, 0.225, 0.1, 0.206]) + _ring(-0.38, [0.11, 0.2, 0.11, 0.18]), neon, 0.003)
	if frame != Frame.LEAO:  # duas abas altas na frente, com o radiador escuro no meio
		_pair(BikeRig.KEEL, _slab([Vector2(-1.0, 0.25), Vector2(-0.94, 0.63), Vector2(-0.82, 0.64), Vector2(-0.72, 0.38), Vector2(-0.8, 0.24)], 0.165, 0.262, 0.02), _armor, 0.012, true)
		_mid(BikeRig.KEEL, _ring(-0.8, [0.16, 0.6, 0.16, 0.36]) + _ring(-0.92, [0.15, 0.56, 0.15, 0.34]), _black)
	if frame == Frame.JAVALI:  # caixas de aço parafusadas
		_pair(BikeRig.KEEL, _slab([Vector2(-0.42, 0.42), Vector2(-0.14, 0.42), Vector2(-0.1, 0.3), Vector2(-0.38, 0.28)], 0.2, 0.3, 0.02), _steel, 0.01, true)


## Banco de couro e, no 03, o encosto alto costurado.
func _seat(tall: bool) -> void:
	var leather: Material = LowPoly.paint(Color(0.72, 0.68, 0.6), 0.0, LowPoly.Finish.RUBBER) if tall else _black
	for k in 5:
		var z := 0.06 + 0.092 * k
		var y := 0.925 + 0.014 * k
		_mid(BikeRig.CORE, _ring(z, [0.095, y + 0.012, 0.13, y - 0.02, 0.12, y - 0.07]) + _ring(z + 0.088, [0.1, y + 0.022, 0.135, y - 0.01, 0.125, y - 0.06]), leather, 0.012)
	if tall:
		for k in 6:
			var u := k / 5.0
			var at := Vector3(0, 1.0 + 0.42 * u, 0.545 + 0.12 * u)
			_add(BikeRig.TAIL, LowPoly.box(at, Vector3(0.22 - 0.04 * u, 0.078, 0.075), Basis(Vector3.RIGHT, 0.27)), leather)
	else:
		_mid(BikeRig.TAIL, _ring(0.5, [0.09, 1.1, 0.12, 1.06, 0.1, 0.97]) + _ring(0.62, [0.08, 1.15, 0.11, 1.12, 0.1, 1.0]), _black, 0.014)


func _tail(neon: Material) -> void:
	_mid(BikeRig.TAIL, _ring(0.44, [0, 0.99, 0.14, 0.97, 0.195, 0.89, 0.14, 0.81]) + _ring(0.86, [0, 1.1, 0.105, 1.085, 0.175, 0.99, 0.11, 0.9]) + _ring(1.24, [0, 1.085, 0.055, 1.08, 0.09, 1.02, 0.05, 0.99]), _armor, 0.012)
	_pair(BikeRig.TAIL, _slab([Vector2(0.55, 0.96), Vector2(0.72, 1.0), Vector2(0.74, 0.95), Vector2(0.58, 0.91)], 0.13, 0.187), _black, 0.004, true)
	# Radiador: a tampa e as aletas em brasa que sobem depois do turbo.
	_mid(BikeRig.SINK, _ring(0.65, [0.05, 1.115, 0.075, 1.1, 0.075, 1.085]) + _ring(0.86, [0.05, 1.135, 0.075, 1.12, 0.075, 1.105]), _trim, 0.006)
	for k in 5:
		_add(BikeRig.SINK, LowPoly.box(Vector3(-0.056 + 0.028 * k, 1.05, 0.76), Vector3(0.008, 0.1, 0.18)), _lit(Color(1.0, 0.36, 0.08), 10))
	# Freio de ar no fim da rabeta, com a luz de freio debaixo dele.
	_mid(BikeRig.FLAP, _ring(0.9, [0.06, 1.125, 0.095, 1.11, 0.095, 1.095]) + _ring(1.2, [0.04, 1.115, 0.07, 1.1, 0.07, 1.085]), _trim, 0.006)
	_mid(BikeRig.TAIL, _ring(0.94, [0.075, 1.1, 0.075, 1.07]) + _ring(1.17, [0.05, 1.1, 0.05, 1.06]), _lit(Color(1.0, 0.1, 0.06), 11), 0.004)
	_mid(BikeRig.TAIL, _ring(1.2, [0.06, 1.065, 0.075, 1.03]) + _ring(1.25, [0.05, 1.06, 0.065, 1.03]), _lit(Color(1.0, 0.2, 0.07), 11), 0.004)
	var fin := []
	for v: float in [-0.012, 0.012]:
		fin.append_array([Vector3(0.125 + v, 1.04, 0.86), Vector3(0.1 + v, 1.04, 1.14), Vector3(0.2 + v * 0.5, 1.4, 1.19), Vector3(0.205 + v * 0.5, 1.4, 1.1)])
	if frame == Frame.ESTRELA:
		fin = fin.map(func(p: Vector3) -> Vector3: return Vector3(p.x, 1.04 + (p.y - 1.04) * 0.7, p.z + (p.y - 1.04) * 0.25))
	_pair(BikeRig.FIN_L, fin, _armor, 0.006)
	_pair(BikeRig.FIN_L, [Vector3(0.198, 1.36, 1.075), Vector3(0.208, 1.36, 1.195), Vector3(0.212, 1.41, 1.2), Vector3(0.21, 1.41, 1.09), Vector3(0.186, 1.36, 1.19), Vector3(0.19, 1.41, 1.2)].map(func(p: Vector3) -> Vector3: return p if frame != Frame.ESTRELA else Vector3(p.x, 1.04 + (p.y - 1.04) * 0.7, p.z + (p.y - 1.04) * 0.25)), neon, 0.003)
	var wing := []
	for v: float in [-0.011, 0.011]:
		wing.append_array([Vector3(0.13, 0.99 + v, 0.82), Vector3(0.09, 0.99 + v, 1.14), Vector3(0.42, 0.95 + v * 0.5, 1.2), Vector3(0.4, 0.95 + v * 0.5, 1.07)])
	_pair(BikeRig.WING_L, wing, _armor, 0.006)


## Os quatro bocais de manobra, em bolas que giram debaixo dos painéis.
func _verniers() -> void:
	for f in 2:
		for s: float in [-1.0, 1.0]:
			var part := (BikeRig.JET_FL if f == 0 else BikeRig.JET_RL) + (1 if s > 0.0 else 0)
			var at := BikeRig.pivot_of(part)
			_add(part, LowPoly.lathe(at, Vector3(s * 0.62, -0.78, 0), PackedVector2Array([Vector2(-0.045, 0), Vector2(-0.03, 0.036), Vector2(0.0, 0.048), Vector2(0.03, 0.036), Vector2(0.045, 0.036), Vector2(0.05, 0.043), Vector2(0.075, 0.043), Vector2(0.08, 0.036), Vector2(0.14, 0.05), Vector2(0.14, 0.042), Vector2(0.09, 0.024), Vector2(0.09, 0)]), 10), _steel)


# --- Turbinas ------------------------------------------------------------------------------------

const PODS := [[0.33, 0.675], [0.33, 0.465]]  ## [x, y] do eixo de cada turbina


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


## 01 e 03: caixas de seis lados. A carcaça são três chapas por turbina, que levantam como élitros.
func _pods_hex() -> void:
	for s: float in [-1.0, 1.0]:
		var r := 1 if s > 0.0 else 0
		for k in 2:
			_turbine(BikeRig.POD_L + r, Vector3(s * PODS[k][0], PODS[k][1], 0), 0.082, 0.5, 1.08)
			_bell(BikeRig.NOZZLE_L + r, Vector3(s * PODS[k][0], PODS[k][1], 0), 0.09, 1.07)
	_pair(BikeRig.POD_L, _ring(0.5, [0.17, 0.66, 0.26, 0.66, 0.26, 0.48, 0.17, 0.48]) + _ring(0.98, [0.2, 0.64, 0.25, 0.64, 0.25, 0.5, 0.2, 0.5]), _dark)
	# Testa blindada, fixa; no 03 é uma boca de ar aberta.
	var cap: Material = _armor if frame == Frame.LEAO else _dark
	_pair(BikeRig.POD_L, _ring(0.36, [0.25, 0.72, 0.38, 0.7, 0.4, 0.57, 0.38, 0.45, 0.25, 0.43]) + _ring(0.53, [0.22, 0.79, 0.39, 0.78, 0.45, 0.68, 0.45, 0.46, 0.39, 0.36, 0.22, 0.35]), cap, 0.012)
	if frame == Frame.ESTRELA:
		for y: float in [0.65, 0.5]:
			_pair(BikeRig.POD_L, _ring(0.345, [0.275, y + 0.045, 0.36, y + 0.04, 0.36, y - 0.04, 0.275, y - 0.045]) + _ring(0.4, [0.275, y + 0.045, 0.36, y + 0.04, 0.36, y - 0.04, 0.275, y - 0.045]), _black, 0.004)
	_pair(BikeRig.POD_L, _slab([Vector2(1.0, 0.6), Vector2(1.08, 0.6), Vector2(1.08, 0.54), Vector2(1.0, 0.54)], 0.25, 0.42), _steel, 0.008)
	for up in 2:
		var y: float = PODS[up][1]
		var d := 1.0 if up == 0 else -1.0
		var left := BikeRig.TOP_L if up == 0 else BikeRig.LOW_L
		var line := [Vector2(0.225, y + d * 0.1), Vector2(0.385, y + d * 0.105), Vector2(0.45, y + d * 0.03), Vector2(0.45, y - d * 0.085)]
		for i in 3:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var n := (b - a).orthogonal().normalized() * 0.018 * d
			var points := []
			for z: float in [0.49, 1.07]:
				var cut := 0.03 if z > 1.0 and i != 1 else 0.0
				points.append_array([Vector3(a.x, a.y, z - cut), Vector3(b.x, b.y, z - cut), Vector3(a.x + n.x, a.y + n.y, z - cut), Vector3(b.x + n.x, b.y + n.y, z - cut)])
			_pair(left, points, _armor, 0.005)


## 04: três canos redondos por lado, que saem do motor em curva. A carcaça é um meio cano que escorrega.
func _pods_round() -> void:
	var axes := [[0.3, 0.74], [0.35, 0.57], [0.3, 0.4]]
	for s: float in [-1.0, 1.0]:
		var r := 1 if s > 0.0 else 0
		for k in 3:
			var at := Vector3(s * float(axes[k][0]), axes[k][1], 0)
			_add(BikeRig.POD_L + r, LowPoly.tube(PackedVector3Array([Vector3(s * 0.13, 0.4 + 0.02 * k, 0.26), Vector3(s * 0.21, 0.4 + 0.02 * (2 - k), 0.36), at + Vector3(0, -0.04, 0.5), at + Vector3(0, 0, 0.62)]), PackedVector2Array([Vector2.ONE * 0.034, Vector2.ONE * 0.038, Vector2.ONE * 0.042, Vector2.ONE * 0.046]), 6), _copper)
			_turbine(BikeRig.POD_L + r, at, 0.06, 0.58, 1.06)
			_bell(BikeRig.NOZZLE_L + r, at, 0.068, 1.05)
			var shell := BikeRig.TOP_L if k < 2 else BikeRig.LOW_L
			var from := 0.0 if k == 1 else -0.9
			for i in 4:  # meio cano em quatro ripas
				var a0 := (-0.5 + i * 0.52 + (0.6 if k == 0 else 0.0 if k == 1 else -1.1))
				var a1 := a0 + 0.52
				var points := PackedVector3Array()
				for z: float in [0.6, 1.05]:
					for rad: float in [0.066, 0.08]:
						points.append(at + Vector3(s * cos(a0) * rad, sin(a0) * rad, z))
						points.append(at + Vector3(s * cos(a1) * rad, sin(a1) * rad, z))
				_add(shell + r, LowPoly.solid(points, 0.004), _armor if k == 1 else _steel, k == 1)
		_add(BikeRig.POD_L + r, LowPoly.box(Vector3(s * 0.27, 0.57, 0.8), Vector3(0.05, 0.42, 0.05)), _dark)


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
	var axes: Array = PODS if frame != Frame.JAVALI else [[0.3, 0.74], [0.35, 0.57], [0.3, 0.4]]
	for s: float in [-1.0, 1.0]:
		var r := 1 if s > 0.0 else 0
		for k in axes.size():
			_plume(b, mini(k, 1) + r * 2, BikeRig.NOZZLE_L + r, Vector3(s * float(axes[k][0]), axes[k][1], 1.18), Vector3.BACK, 0.072 if frame != Frame.JAVALI else 0.055, 1.15)
		for f in 2:
			var part := (BikeRig.JET_FL if f == 0 else BikeRig.JET_RL) + r
			var way := Vector3(s * 0.62, -0.78, 0).normalized()
			_plume(b, 4 + f * 2 + r, part, BikeRig.pivot_of(part) + way * 0.13, way, 0.04, 0.62)
		_plume(b, 8 + r, BikeRig.CORE, _retro_at[r], Vector3(s * 0.14, -0.14, -1).normalized(), 0.03, 0.85)
		_plume(b, 11 + r, BikeRig.SHOULDER_L + r, Vector3(s * 0.24, 0.92, -0.3), Vector3(s * 0.7, 0.55, 0.6).normalized(), 0.05, 0.75, 3.0)
		_plume(b, 13 + r, BikeRig.TOP_L + r, Vector3(s * 0.4, 0.74, 0.7), Vector3(s * 0.75, 0.6, 0.3).normalized(), 0.05, 0.5, 3.0)
	_plume(b, 10, BikeRig.CORE, Vector3(0, 0.66, 1.06), Vector3.BACK, 0.09, 1.7)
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
