class_name UpdateButton
extends Button
## No canto do menu, ao lado da engrenagem: como vai a atualização (ADR-126). Dá para clicar com ela pronta ou se falhou.


func _ready() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = TitleFrame.PANEL
	back.content_margin_left = 8.0
	back.content_margin_right = 8.0
	back.content_margin_top = 3.0
	back.content_margin_bottom = 3.0
	for s in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(s, back)
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override("font_size", 10)
	for c in ["font_color", "font_disabled_color", "font_hover_color", "font_pressed_color"]:
		add_theme_color_override(c, TitleLogo.CREAM if c != "font_hover_color" else Color.WHITE)
	anchor_left = 1.0
	anchor_right = 1.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_left = -46.0
	offset_right = -46.0
	offset_top = 24.0
	pressed.connect(func() -> void: Updater.one.press())
	_process(0.0)


func _process(_delta: float) -> void:
	if is_instance_valid(Updater.one) and Updater.one.is_inside_tree():
		Updater.one.poll()
	text = Updater.one.text() if is_instance_valid(Updater.one) else ""
	visible = text != ""
	disabled = visible and Updater.one.state < Updater.State.READY_TO_GO
