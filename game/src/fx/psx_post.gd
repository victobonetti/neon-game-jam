extends CanvasLayer
## Pós-processo de PS1 (ADR-15, ADR-30): redução de cor com pontilhado sobre o 3D, abaixo da interface.

const SHADER := preload("res://src/fx/psx_post.gdshader")


func _ready() -> void:
	layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SHADER
	rect.material = material
	add_child(rect)
