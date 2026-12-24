class_name HoloShield
extends MeshInstance3D
## O escudo de choque aberto na frente da moto (ADR-136). Uma malha curva e um shader: só custa aberto.

const SHADER := preload("res://src/fx/holo_shield.gdshader")
const RADIUS := 1.75
const HALF_ARC := 0.8  ## rad
const LOW := 0.12
const HIGH := 2.0
const CENTER_Z := -0.55
const COLS := 14

var clear_view := 0.0
var _mat: ShaderMaterial
var _unfold := 0.0
static var _shape: ArrayMesh


func _ready() -> void:
	if _shape == null:
		_shape = _build()
	mesh = _shape
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("clear_view", clear_view)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Aberto e cheio, parado: a carta da arma.
func unfold_now() -> void:
	visible = true
	_mat.set_shader_parameter("heat", 0.15)


## `speed`: m/s de quem segura, para a cor dizer quanto a batida vale.
func show_state(guard: ShieldState, rules: JoustRules, speed: float, dt: float) -> void:
	var force := guard.strength(rules) if guard != null else 0.0
	_unfold = move_toward(_unfold, 1.0, dt * 7.0) if force > 0.0 else 0.0
	visible = force > 0.0
	if not visible:
		return
	_mat.set_shader_parameter("force", force)
	_mat.set_shader_parameter("heat", clampf(ShieldState.pace(speed, rules), 0.0, 1.0))
	_mat.set_shader_parameter("flash", guard.flash)
	_mat.set_shader_parameter("unfold", 0.15 + 1.1 * _unfold)


static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in COLS + 1:
		var u := i / float(COLS)
		var a := lerpf(-HALF_ARC, HALF_ARC, u)
		for v: float in [0.0, 1.0]:
			var r := RADIUS - 0.18 * v  # inclina para trás em cima
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(sin(a) * r, lerpf(LOW, HIGH, v), CENTER_Z - cos(a) * r))
	for i in COLS:
		var k := i * 2
		for j: int in [k, k + 1, k + 2, k + 1, k + 3, k + 2]:
			st.add_index(j)
	return st.commit()
