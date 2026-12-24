extends Control
## HUD mínima do protótipo de pilotagem (M1): velocidade, sentido, fonte da direção.
## Na justa sobra só a engrenagem das configurações (ADR-117).

var menu_action := Callable()  ## no PvP, sair pede confirmação (ADR-77)
var bike: Node3D
var tilt_reader: Node
var compact := false  ## na justa: só os botões, sem texto (ADR-27)

var _speed_label: Label
var _info_label: Label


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
	add_child(GearButton.make(open_settings))


## Visão, legenda, direção, vídeo e a saída. No online o jogo não para, e sair pede confirmação.
func open_settings() -> void:
	if get_tree().get_first_node_in_group(&"settings_panel") != null:
		return
	var online := menu_action.is_valid()
	SettingsPanel.open(self, not online, tilt_reader, menu_action if online else func() -> void:
		get_tree().change_scene_to_file("res://src/boot/boot.tscn"))


func _process(_delta: float) -> void:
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
