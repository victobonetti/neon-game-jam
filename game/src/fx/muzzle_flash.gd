class_name MuzzleFlash
extends Node3D
## Clarão da boca de uma arma (ADR-85): a estrela recortada virada para a câmera e, para quem vê
## de lado, duas pétalas cruzadas ao longo do cano. Cada tiro sorteia outra estrela.

const FLASH := preload("res://src/fx/flash.gdshader")

var size := 0.3  ## m: raio da estrela
var tint := Color(1.0, 0.62, 0.2)
var time_scale_free := true  ## na câmera lenta o clarão dura o mesmo tempo real
var _mat: ShaderMaterial
var _side: ShaderMaterial
var _left := 0.0
var _life := 0.05


func _ready() -> void:
	_mat = material(tint, 11.0)
	_side = material(tint, 5.0, false)
	var star := MeshInstance3D.new()
	star.mesh = quad(size * 2.0)
	star.material_override = _mat
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(star)
	for k in 2:
		var petal := MeshInstance3D.new()
		petal.mesh = star.mesh
		petal.material_override = _side
		petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		petal.basis = Basis(Vector3.FORWARD, PI * 0.5 * k) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.45, 1.5, 1.0))
		petal.position = Vector3(0, 0, -size * 0.5)
		add_child(petal)
	visible = false


static func quad(side: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(side, side)
	return q


static func material(color: Color, spikes: float, facing: bool = true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLASH
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("spikes", spikes)
	m.set_shader_parameter("face_camera", facing)
	m.set_shader_parameter("seed", randf())
	return m


func fire(seconds: float = 0.05, grow: float = 1.0) -> void:
	_life = seconds
	_left = seconds
	scale = Vector3.ONE * grow * randf_range(0.8, 1.2)
	visible = true
	if _mat != null:
		for m: ShaderMaterial in [_mat, _side]:
			m.set_shader_parameter("seed", randf())
			m.set_shader_parameter("age", 0.0)


func _process(delta: float) -> void:
	if _left <= 0.0:
		visible = false
		return
	_left -= delta / maxf(Engine.time_scale, 0.05) if time_scale_free else delta
	_mat.set_shader_parameter("age", clampf(1.0 - _left / _life, 0.0, 1.0) * 0.8)
	visible = _left > 0.0
