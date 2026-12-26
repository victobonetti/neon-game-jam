extends "res://src/characters/rival_model.gd"
## O corpo d'O AVESSO (ADR-168): a mesma moto e o mesmo piloto com as cores viradas. O que era tinta é preto
## espelhado; o que era traço de nanquim é luz vermelha.

const LINE := Color(1.0, 0.09, 0.07)
const LINE_FAR := Color(1.0, 0.25, 0.2)


func _ready() -> void:
	super()
	var bright := ShaderMaterial.new()
	bright.shader = preload("res://src/fx/ink.gdshader")
	bright.set_shader_parameter("ink", LINE)
	bright.set_shader_parameter("far_ink", LINE_FAR)
	bright.set_shader_parameter("width", 1.5)
	_relight(self, bright)
	var skin := _rider_body.skin.ink
	skin.set_shader_parameter("ink", LINE)
	skin.set_shader_parameter("far_ink", LINE_FAR)
	skin.set_shader_parameter("width", 1.5)


func _relight(node: Node, bright: Material) -> void:
	for child in node.get_children():
		if child.has_meta(&"ink") and child is MeshInstance3D and (child as MeshInstance3D).material_override is ShaderMaterial:
			(child as MeshInstance3D).material_override = bright
		_relight(child, bright)
