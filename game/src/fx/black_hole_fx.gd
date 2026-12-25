class_name BlackHoleFx
extends Node3D
## O buraco negro da ANTIMATÉRIA (ADR-152): esfera preta de borda acesa, disco de luz que gira para dentro e um
## anel no chão. No aviso ele cresce devagar, sem puxar; depois abre de vez; no fim, some para dentro.

const DISC := 9.0  ## m de raio
const CORE := 1.9  ## m: o miolo preto
const RIM := 1.75  ## a coroa, × o miolo
const SIZES: Array[float] = [0.7, 0.85, 1.0]  ## × tudo, pela força dele
const TILT := 0.24  ## rad: o disco inclinado, senão de cima da moto ele vira um risco

var _core: MeshInstance3D
var _rim: MeshInstance3D  ## coroa de luz sempre de frente para a câmera
var _disc: MeshInstance3D
var _disc_mat: ShaderMaterial
var _rim_mat: ShaderMaterial


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radial_segments = 24
	ball.rings = 12
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	_core = _piece(ball, black)
	_rim_mat = _swirl(1.0 / RIM * 0.97)
	var face := QuadMesh.new()
	face.size = Vector2.ONE * 2.0
	_rim = _piece(face, _rim_mat)
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * DISC * 2.0
	_disc_mat = _swirl(CORE / DISC * 1.05)
	_disc = _piece(flat, _disc_mat)


func _swirl(core: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/fx/black_hole.gdshader")
	m.set_shader_parameter("tint", FlashKind.color_of(FlashKind.DARK))
	m.set_shader_parameter("core", core)
	return m


func _piece(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## `age`: s desde que se abriu. `up`: para cima do piso.
func show_at(point: Vector3, up: Vector3, age: float, power: int = 3) -> void:
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	global_transform = Transform3D(Basis(side, up, side.cross(up)), point)
	var warn := clampf(age / Gadgets.HOLE_WARN, 0.0, 1.0)
	var open := smoothstep(0.0, 0.18, age - Gadgets.HOLE_WARN)
	var shut := smoothstep(Gadgets.HOLE_WARN + Gadgets.HOLE_TIME - 0.25, Gadgets.HOLE_WARN + Gadgets.HOLE_TIME, age)
	var size := (0.3 * warn + 0.1 * warn * sin(age * 40.0) + 0.7 * open) * (1.0 - shut) * SIZES[power - 1] + 0.01
	_core.scale = Vector3.ONE * size * CORE * 2.0
	var eye := get_viewport().get_camera_3d()
	if eye != null and eye.global_position.distance_to(point) > 0.5:
		var out := (eye.global_position - point).normalized()
		var x := up.cross(out).normalized() if absf(up.dot(out)) < 0.98 else side
		var y := out.cross(x)
		_rim.global_transform = Transform3D(Basis(x, y, out).scaled_local(Vector3.ONE * size * CORE * RIM), point)
		_disc.rotation = Vector3.ZERO
		_disc.global_basis = Basis(x, TILT) * global_basis
	_rim_mat.set_shader_parameter("level", 0.85 + 0.15 * sin(age * 23.0))
	_disc.basis = _disc.basis.orthonormalized().scaled_local(Vector3.ONE * maxf((0.35 + 0.65 * open) * (1.0 - shut) * SIZES[power - 1], 0.01))
	_disc_mat.set_shader_parameter("level", (0.5 * warn + 0.5 * open) * (1.0 - shut))
