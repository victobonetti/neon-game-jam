class_name CharacterSkin
extends Node3D
## Um personagem esculpido (ADR-86): o modelo de `models/`, com esqueleto, na pintura da equipe.
## Uma malha, um material e o contorno por cima dela: três desenhos no lugar de uns quinze.

const SHADER := preload("res://src/characters/character.gdshader")
const INK := preload("res://src/characters/character_ink.gdshader")
const DIR := "res://src/characters/models/"

var skeleton: Skeleton3D
var mesh: MeshInstance3D
var material: ShaderMaterial
var ink: ShaderMaterial
var _rest: Array[Transform3D] = []
var _pose: Array[Transform3D] = []  ## onde cada osso está; perguntar ao esqueleto recalcularia tudo


## Arquivos já lidos (ADR-99): sem alguém os segurando, cada luta lia e descomprimia tudo de novo.
static var _files := {}


static func fetch(path: String) -> Resource:
	if not _files.has(path):
		_files[path] = load(path) if ResourceLoader.exists(path) else null
	return _files[path]


## O que `make` vai pedir para este piloto.
static func files_of(model: StringName) -> PackedStringArray:
	var out := PackedStringArray([DIR + model + ".glb"])
	for key: String in ["n", "m", "s", "e"]:
		out.append("%s%s_%s.png" % [DIR, model, key])
	return out


## `colors`: white, blue, navy, gold (as paletas das equipes).
static func make(model: StringName, colors: Dictionary, far_ink: Color = Color(0.02, 0.015, 0.03)) -> CharacterSkin:
	var skin := CharacterSkin.new()
	skin.name = "Skin"
	var scene: Node3D = (fetch(DIR + model + ".glb") as PackedScene).instantiate()
	skin.add_child(scene)
	skin.skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	skin.mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	for i in skin.skeleton.get_bone_count():
		skin._rest.append(skin.skeleton.get_bone_global_rest(i))
	skin._pose = skin._rest.duplicate()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	for key: String in ["n", "m", "s", "e"]:
		var path := "%s%s_%s.png" % [DIR, model, key]
		if fetch(path) != null:
			m.set_shader_parameter("map_" + key, fetch(path))
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	m.set_shader_parameter("pale", colors.white)
	m.set_shader_parameter("team", colors.blue)
	m.set_shader_parameter("dark", colors.navy)
	m.set_shader_parameter("gold", colors.gold)
	skin.material = m
	skin.ink = ShaderMaterial.new()
	skin.ink.shader = INK
	skin.ink.set_shader_parameter("far_ink", far_ink)
	skin.mesh.material_override = m
	skin.mesh.material_overlay = skin.ink
	skin.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin.mesh.custom_aabb = AABB(Vector3(-1.6, -0.6, -1.8), Vector3(3.2, 3.2, 3.6))
	return skin


## Pose de descanso de um osso no espaço do modelo.
func rest(bone: int) -> Transform3D:
	return _rest[bone]


## Onde o osso está agora, no espaço do modelo.
func pose(bone: int) -> Transform3D:
	return _pose[bone]


## Põe o osso em `pose` (espaço do modelo). Pais antes dos filhos.
func place(bone: int, at: Transform3D) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var local := at if parent < 0 else _pose[parent].affine_inverse() * at
	_pose[bone] = at
	skeleton.set_bone_pose_position(bone, local.origin)
	skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())


func set_lost(plates: int) -> void:
	material.set_shader_parameter("lost", float(plates))
	ink.set_shader_parameter("lost", float(plates))


func set_flash(tint: Color, amount: float) -> void:
	material.set_shader_parameter("flash_tint", tint)
	material.set_shader_parameter("flash", amount)
