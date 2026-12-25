class_name DazedFx
extends MeshInstance3D
## O clarão na cabeça de quem ficou cego (ADR-156): dá para ver de longe que ele não vê, e quanto falta.

const SIZE := 1.0  ## m, meia largura no começo

static var _quad: QuadMesh
var _mat := ShaderMaterial.new()


func _init() -> void:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(2.0, 2.0)
	mesh = _quad
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 3.0
	_mat.shader = preload("res://src/fx/dazed.gdshader")
	material_override = _mat


## `left`: parte da cegueira que falta, de 1 a 0.
func show_at(at: Vector3, left: float, time: float) -> void:
	visible = true
	var beat := 1.0 + 0.07 * sin(time * 9.0)
	transform = Transform3D(Basis.from_scale(Vector3.ONE * SIZE * lerpf(0.55, 1.0, left) * beat), at)
	_mat.set_shader_parameter("power", lerpf(0.55, 1.0, left) * (0.6 if ViewMode.dark_flash else 1.0))
	_mat.set_shader_parameter("spin", time * 0.8)
