class_name WarpFx
extends Node3D
## Queda do mapa e volta à pista (ADR-62), sem texto: no ponto da queda a moto se desfaz em
## pixels ciano e magenta que sobem do abismo; no ponto de volta desce uma coluna de luz, um
## anel se abre no chão e faíscas sobem, e a moto aparece no meio. Cubinhos sem luz (PS1).

const CYAN := Color(0.35, 0.95, 1.0)
const PINK := Color(1.0, 0.35, 0.8)
const WHITE := Color(1.0, 0.97, 0.95)
const LIFE := 0.9

var _t := 0.0
var _column: MeshInstance3D
var _ring: MeshInstance3D
var _column_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D


## Moto caindo: estouro de pixels no ponto da queda e um rastro subindo da fenda.
static func fall(parent: Node, at: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	ImpactFx.burst(parent, at, CYAN, 46, 9.0, 0.12, 1.1, -2.5)
	ImpactFx.burst(parent, at, PINK, 34, 7.0, 0.1, 1.0, -3.5)
	ImpactFx.burst(parent, at + Vector3.UP * 0.5, WHITE, 18, 4.0, 0.16, 0.8, 4.0)
	var rise := ImpactFx.streaks(parent, at, CYAN, 26, 14.0, 0.6)
	rise.direction = Vector3.UP
	rise.spread = 25.0
	rise.gravity = Vector3(0.0, 6.0, 0.0)
	ImpactFx.light_flash(parent, at + Vector3.UP, PINK, 6.0, 14.0, 0.35)


## Moto voltando: coluna de luz, anel no chão, faíscas subindo e um clarão.
static func arrive(parent: Node, at: Vector3) -> WarpFx:
	if parent == null or not parent.is_inside_tree():
		return null
	var fx := WarpFx.new()
	parent.add_child(fx)
	fx.global_position = at
	var up := ImpactFx.streaks(parent, at + Vector3.UP * 0.2, CYAN, 40, 10.0, 0.7)
	up.direction = Vector3.UP
	up.spread = 30.0
	up.gravity = Vector3(0.0, 4.0, 0.0)
	ImpactFx.burst(parent, at + Vector3.UP * 0.6, PINK, 30, 5.0, 0.08, 0.9, -1.0)
	ImpactFx.burst(parent, at + Vector3.UP * 0.3, WHITE, 16, 3.0, 0.1, 0.6, 2.0)
	ImpactFx.light_flash(parent, at + Vector3.UP * 1.5, CYAN, 7.0, 16.0, 0.4)
	return fx


func _ready() -> void:
	_column_mat = _glow_mat(CYAN)
	_column = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 1.3
	cyl.height = 14.0
	cyl.radial_segments = 8
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_column.mesh = cyl
	_column.material_override = _column_mat
	_column.position = Vector3.UP * 7.0
	add_child(_column)
	_ring_mat = _glow_mat(PINK)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	torus.rings = 16
	torus.ring_segments = 4
	_ring.mesh = torus
	_ring.material_override = _ring_mat
	_ring.position = Vector3.UP * 0.1
	add_child(_ring)


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / LIFE, 0.0, 1.0)
	# A coluna cai do céu, afina e some; o anel se abre e apaga.
	_column.scale = Vector3(1.0 - k * 0.8, 1.0, 1.0 - k * 0.8)
	_column.position.y = 7.0 + (1.0 - minf(_t / 0.12, 1.0)) * 10.0
	_column_mat.albedo_color.a = (1.0 - k) * 0.55
	var r := 0.4 + ease(k, 0.4) * 4.0
	_ring.scale = Vector3(r, 1.0, r)
	_ring_mat.albedo_color.a = (1.0 - k) * 0.9
	if _t >= LIFE:
		queue_free()


static func _glow_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = color
	return m
