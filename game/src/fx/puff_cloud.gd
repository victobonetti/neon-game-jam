class_name PuffCloud
extends Node3D
## Nuvem de baforadas redondas e macias numa só MultiMesh (ADR-59, ADR-60): fumaça, bola de fogo,
## jato do lança-chamas. Cada baforada nasce com posição, velocidade, vida, tamanho inicial e
## final e duas cores (do nascimento à morte). `additive` = brilho (fogo); senão, fumaça com
## transparência. Fica no mundo (top_level), presa a nada.

var max_puffs := 400
var additive := false
var real_time := false  ## anda no relógio real (não desacelera na câmera lenta)
var _mm: MultiMesh
## Cada baforada: [pos, vel, age, life, size0, size1, c0, c1, drag, rise]
var _puffs: Array = []


static func soft_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.5, Color(1, 1, 1, 0.7))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	return tex


func _ready() -> void:
	top_level = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true  # sem isso toda baforada sai do mesmo tamanho
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = soft_texture()
	quad.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = quad
	_mm.instance_count = max_puffs
	_mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4000.0
	add_child(node)


func count() -> int:
	return _puffs.size()


## Solta uma baforada. `drag` freia a velocidade (1/s); `rise` (m/s²) empurra para cima.
func emit(pos: Vector3, vel: Vector3, life: float, size0: float, size1: float, c0: Color, c1: Color,
		drag: float = 2.0, rise: float = 0.0) -> void:
	if _puffs.size() >= max_puffs:
		return
	_puffs.append([pos, vel, 0.0, life, size0, size1, c0, c1, drag, rise])


func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.05) if real_time else delta
	var alive: Array = []
	var n := 0
	for p: Array in _puffs:
		p[2] = float(p[2]) + dt
		var life: float = p[3]
		if float(p[2]) >= life:
			continue
		var vel: Vector3 = p[1]
		vel = vel * exp(-float(p[8]) * dt) + Vector3.UP * float(p[9]) * dt
		p[1] = vel
		p[0] = (p[0] as Vector3) + vel * dt
		alive.append(p)
		if _mm == null or n >= max_puffs:
			continue
		var k: float = float(p[2]) / life
		var size: float = lerpf(p[4], p[5], 1.0 - pow(1.0 - k, 2.0))
		var c: Color = (p[6] as Color).lerp(p[7], k)
		c.a *= 1.0 - smoothstep(0.6, 1.0, k)
		_mm.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), p[0]))
		_mm.set_instance_color(n, c)
		n += 1
	_puffs = alive
	if _mm != null:
		_mm.visible_instance_count = n
