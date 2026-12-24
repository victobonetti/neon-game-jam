extends Control
## HUD mínima do protótipo de pilotagem (M1): velocidade, sentido, fonte da direção.
## Placeholder: o desenho final segue o catálogo de feedback (ADR-19) e a fonte bitmap (ADR-15).

var menu_action := Callable()  ## no PvP, sair pede confirmação (ADR-77)
var bike: Node3D
var tilt_reader: Node
var compact := false  ## na justa: só os botões, sem texto (ADR-27)

var _speed_label: Label
var _info_label: Label
var _steer_button: Button
var _calibrate_button: Button
var _view_button: Button  ## primeira ou terceira pessoa (ADR-95)
var _invert_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_label = Label.new()
	_speed_label.add_theme_font_size_override("font_size", 24)
	_speed_label.add_theme_color_override("font_color", Color(1.0, 0.76, 0.34))
	_speed_label.position = Vector2(12, 6)
	add_child(_speed_label)
	_info_label = Label.new()
	_info_label.add_theme_font_size_override("font_size", 10)
	_info_label.position = Vector2(12, 40)
	add_child(_info_label)
	var buttons := HBoxContainer.new()
	buttons.anchor_left = 1.0
	buttons.anchor_right = 1.0
	buttons.offset_left = -520.0
	buttons.offset_right = -6.0
	buttons.offset_top = 6.0
	buttons.alignment = BoxContainer.ALIGNMENT_END
	add_child(buttons)
	_view_button = _button("", ViewMode.toggle)
	buttons.add_child(_view_button)
	_steer_button = _button("", func() -> void: tilt_reader.call("toggle_enabled"))
	buttons.add_child(_steer_button)
	_calibrate_button = _button("CALIBRAR", func() -> void: tilt_reader.call("calibrate"))
	buttons.add_child(_calibrate_button)
	_invert_button = _button("INVERTER", func() -> void: tilt_reader.call("toggle_invert"))
	buttons.add_child(_invert_button)
	buttons.add_child(_button("VÍDEO", func() -> void: VideoPanel.open(self, not menu_action.is_valid())))  # no online o jogo não para
	buttons.add_child(_button("MENU", func() -> void:
		if menu_action.is_valid():
			menu_action.call()
		else:
			get_tree().change_scene_to_file("res://src/boot/boot.tscn")))


func _process(_delta: float) -> void:
	# Direção: na tela (padrão, ADR-28) ou pela inclinação; calibrar/inverter só valem na segunda.
	var tilt_on := tilt_reader != null and bool(tilt_reader.get("enabled"))
	_steer_button.text = "DIREÇÃO: INCLINAR" if tilt_on else "DIREÇÃO: TOQUE"
	_view_button.text = ViewMode.label()
	_calibrate_button.visible = tilt_on
	_invert_button.visible = tilt_on
	if bike == null:
		return
	var sim: BikeSim = bike.get("sim")
	if sim == null:
		return
	_speed_label.text = "%d km/h" % roundi(sim.speed * 3.6)
	var tilt := "inclinação: %s" % tilt_reader.get("source") if tilt_reader != null else ""
	var lock: String = tilt_reader.call("orientation_lock_state") if tilt_reader != null else ""
	if lock != "":
		tilt += "   tela: %s" % lock
	var state := "VIRANDO" if sim.is_u_turning() else ("MURO" if sim.hit_wall else "")
	_info_label.visible = not compact
	_speed_label.visible = not compact
	_info_label.text = "sentido %s   x %+.1f m   %s\n%s\nW/S ou gatilhos • A/D ou analógico • freio + direção = cavalo de pau" % [
		"horário" if sim.direction > 0 else "anti-horário", sim.x, state, tilt]


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(action)
	return button
