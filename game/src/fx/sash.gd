class_name Sash
extends MeshInstance3D
## A faixa amarrada na cintura do piloto (ADR-112): duas pontas que o vento da corrida levanta e a curva joga
## de lado. O pano é dobrado no shader: custa um desenho e nenhuma conta por ponto aqui.

const SHADER := preload("res://src/fx/sash.gdshader")
const KNOT := Vector3(0.0, 1.0, 0.5)  ## nas costas, no espaço do corpo do piloto
const STEPS := 9

static var _cloth: ArrayMesh

var _mat := ShaderMaterial.new()
var _beat := randf() * TAU
var _swing := 0.0
var _wind := 0.0


static func make(cloth: Color, trim: Color) -> Sash:
	var s := Sash.new()
	if _cloth == null:
		_cloth = _build()
	s.mesh = _cloth
	s._mat.shader = SHADER
	s._mat.set_shader_parameter("cloth", cloth)
	s._mat.set_shader_parameter("trim", trim)
	s.material_override = s._mat
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.custom_aabb = AABB(Vector3(-1, -1, -0.3), Vector3(2, 2, 1.6))
	s.visibility_range_end = 60.0
	s.set_meta(&"ink", true)
	return s


## `wind`: 0 a 1; `side`: + = as pontas vão para a direita. `hips`: quanto o corpo saiu da pose de descanso.
func blow(dt: float, wind: float, side: float, hips: Transform3D) -> void:
	_wind = lerpf(_wind, wind, 1.0 - exp(-4.0 * dt))
	_swing = lerpf(_swing, side, 1.0 - exp(-5.0 * dt))
	_beat = fmod(_beat + dt * (3.0 + 17.0 * _wind), TAU * 100.0)
	transform = hips * Transform3D(Basis.IDENTITY, KNOT)
	_mat.set_shader_parameter("wind", _wind)
	_mat.set_shader_parameter("swing", _swing)
	_mat.set_shader_parameter("beat", _beat)


static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		for i in STEPS:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(c.x, (i + c.y) / STEPS))
				st.set_uv2(Vector2(k, 0))
				st.add_vertex(Vector3((k - 0.5) * 0.05, 0, 0))
	return st.commit()
