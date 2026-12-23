class_name PuffCloud
extends Node3D
## Nuvem de baforadas redondas e macias numa só MultiMesh (ADR-59, ADR-60): fumaça, bola de fogo,
## jato do lança-chamas. Cada baforada nasce com posição, velocidade, vida, tamanho inicial e
## final e duas cores (do nascimento à morte). `additive` = fogo; senão, fumaça (`puff.gdshader`,
## ADR-85). Fica no mundo (top_level), presa a nada.

var max_puffs := 400
var additive := false
var soft := false  ## fogo sem degraus de cor (ADR-100)
var real_time := false  ## anda no relógio real (não desacelera na câmera lenta)
var _mm: MultiMesh
## Cada baforada: [pos, vel, age, life, size0, size1, c0, c1, drag, rise, sorteio]
var _puffs: Array = []


const PUFF := preload("res://src/fx/puff.gdshader")
static var _smoke_mat: ShaderMaterial
static var _fire_mat: ShaderMaterial
static var _soft_mat: ShaderMaterial


## O material das baforadas (ADR-85), um para fumaça e um para fogo.
static func material(is_fire: bool) -> ShaderMaterial:
	var have := _fire_mat if is_fire else _smoke_mat
	if have != null:
		return have
	var m := ShaderMaterial.new()
	m.shader = PUFF
	m.set_shader_parameter("fire", is_fire)
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	if is_fire:
		_fire_mat = m
	else:
		_smoke_mat = m
	return m


static func soft_material() -> ShaderMaterial:
	if _soft_mat == null:
		_soft_mat = material(true).duplicate()
		_soft_mat.set_shader_parameter("soft", true)
	return _soft_mat


func _ready() -> void:
	top_level = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = soft_material() if soft else material(additive)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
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
	_puffs.append([pos, vel, 0.0, life, size0, size1, c0, c1, drag, rise, randf()])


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
		c.a *= 1.0 - smoothstep(0.7, 1.0, k)
		_mm.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), p[0]))
		_mm.set_instance_color(n, c)
		_mm.set_instance_custom_data(n, Color(p[10], k, 0.0, 0.0))
		n += 1
	_puffs = alive
	if _mm != null:
		_mm.visible_instance_count = n
