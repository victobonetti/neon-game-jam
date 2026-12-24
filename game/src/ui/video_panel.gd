class_name VideoPanel
extends Control
## Painel VÍDEO (ADR-107): qualidade, tela cheia e contador de quadros. Abre no menu e durante o jogo; tudo
## vale na hora e fica guardado no aparelho.

const RED := Color(1.0, 0.337, 0.239)
const NOTES := {
	RenderQuality.Level.AUTO: "O jogo baixa a imagem sozinho quando os quadros caem.",
	RenderQuality.Level.HIGH: "Imagem cheia. Para placa de vídeo dedicada.",
	RenderQuality.Level.MEDIUM: "Menos pontos na tela, com todos os efeitos.",
	RenderQuality.Level.LOW: "Sem reflexos nem textura fina. Boa para vídeo integrado.",
	RenderQuality.Level.MINIMUM: "O mais leve: sem torcida, sem suavização e com menos pontos.",
}

var _levels: Array[Button] = []
var _full: Button
var _fps: Button
var _note: Label
var _was_paused := false
var _pauses := false


## `pauses`: para o jogo enquanto está aberto (no online, não).
static func open(on: Node, pauses: bool = false) -> VideoPanel:
	var layer := CanvasLayer.new()
	layer.layer = 80
	on.add_child(layer)
	var panel := VideoPanel.new()
	panel._pauses = pauses
	panel.tree_exited.connect(layer.queue_free)
	layer.add_child(panel)
	return panel


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_was_paused = get_tree().paused
	if _pauses:
		get_tree().paused = true
	var back := ColorRect.new()
	back.color = Color(0.02, 0.015, 0.02, 0.82)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)
	box.add_child(_label("VÍDEO", 22, RED))
	box.add_child(_label("QUALIDADE", 10, Color(TitleLogo.CREAM, 0.7)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	for i in RenderQuality.LEVEL_NAMES.size():
		var b := _button(RenderQuality.LEVEL_NAMES[i], 82.0)
		b.pressed.connect(func() -> void:
			RenderQuality.set_level(get_tree(), i)
			_refresh())
		_levels.append(b)
		row.add_child(b)
	_note = _label("", 11, TitleLogo.CREAM)
	box.add_child(_note)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 6)
	box.add_child(more)
	_full = _button("", 170.0)
	_full.visible = can_fill()
	_full.pressed.connect(toggle_full)
	more.add_child(_full)
	_fps = _button("", 170.0)
	_fps.pressed.connect(func() -> void:
		RenderQuality.set_show_fps(not RenderQuality.show_fps)
		get_tree().call_group(&"render_quality", "refresh")
		_refresh())
	more.add_child(_fps)
	var gpu := RenderQuality.gpu_name()
	if RenderQuality.is_software(gpu):
		var warn := _label("Seu navegador está desenhando sem o vídeo do computador, e por isso fica lento.\nLigue \"usar aceleração gráfica\" nas configurações dele e abra de novo.", 11, RED)
		box.add_child(warn)
	elif gpu != "":
		var name_label := _label(gpu.left(90), 8, Color(TitleLogo.CREAM, 0.45))
		box.add_child(name_label)
	var close := _button("FECHAR", 110.0)
	close.pressed.connect(queue_free)
	box.add_child(close)
	_refresh()
	_levels[RenderQuality.level].grab_focus()


func _exit_tree() -> void:
	if _pauses:
		get_tree().paused = _was_paused


## O navegador muda a tela cheia por conta própria (Esc, F11): o botão acompanha.
func _process(_delta: float) -> void:
	_full.text = "TELA CHEIA: %s" % ("SIM" if is_full() else "NÃO")


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		queue_free()


func _refresh() -> void:
	for i in _levels.size():
		_paint(_levels[i], i == RenderQuality.level)
	_note.text = NOTES[RenderQuality.level]
	_fps.text = "MOSTRAR FPS: %s" % ("SIM" if RenderQuality.show_fps else "NÃO")


static func is_full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## iPhone não deixa página nenhuma ocupar a tela toda.
static func can_fill() -> bool:
	return not OS.has_feature("web") or bool(JavaScriptBridge.eval("!!(document.fullscreenEnabled || document.webkitFullscreenEnabled)", true))


static func toggle_full() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_full() else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _label(text: String, font: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, width: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 26)
	b.add_theme_font_size_override("font_size", 11)
	_paint(b, false)
	return b


func _paint(b: Button, on: bool) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = RED if on else Color(0.07, 0.06, 0.07)
		s.set_border_width_all(1)
		s.border_color = TitleLogo.CREAM if state == &"focus" or state == &"hover" else (RED if on else Color(0.3, 0.25, 0.25))
		if state == &"focus":
			s.draw_center = false
		b.add_theme_stylebox_override(state, s)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
		b.add_theme_color_override(c, TitleFrame.PANEL if on else TitleLogo.CREAM)
