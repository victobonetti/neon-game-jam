class_name GearButton
extends Button
## A engrenagem no canto de cima (ADR-117): o único botão que a luta mostra.


static func make(action: Callable) -> GearButton:
	var b := GearButton.new()
	var side := 34.0 if MobileMode.active() else 24.0
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Configurações"
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -side - 6.0
	b.offset_right = -6.0
	b.offset_top = 5.0
	b.offset_bottom = 5.0 + side
	b.pressed.connect(action)
	return b


func _draw() -> void:
	var c := size * 0.5
	var r := size.x * 0.34
	var ink := Color(0.93, 0.92, 0.88, 1.0 if is_hovered() else 0.7)
	draw_circle(c, r * 1.42, Color(0.02, 0.02, 0.06, 0.45))
	for k in 8:
		var d := Vector2.from_angle(TAU * k / 8.0)
		var n := d.orthogonal() * r * 0.2
		draw_colored_polygon(PackedVector2Array([c + d * r * 0.7 - n * 1.3, c + d * r * 0.7 + n * 1.3, c + d * r * 1.06 + n, c + d * r * 1.06 - n]), ink)
	draw_arc(c, r * 0.58, 0.0, TAU, 28, ink, r * 0.38, true)
