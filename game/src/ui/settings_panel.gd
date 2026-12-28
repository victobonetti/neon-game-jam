class_name SettingsPanel
extends Control
## CONFIGURAÇÕES (ADR-107, ADR-117): visão, teclas (ADR-133), legenda dos comandos, qualidade, tela cheia,
## contador de quadros e, no meio da luta, a saída. Tudo vale na hora e fica guardado no aparelho.

const RED := MenuPage.ALERT
const WIDE := 253.0
const SLOW := "Lento? Ligue \"usar aceleração gráfica\" nas configurações do navegador e abra de novo."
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
var _view: Button
var _hints: Button
var _steer: Button
var _look: Label
var _curve: Button
var _dark: Button
var _leave := Callable()
var _was_paused := false
var _pauses := false


## `pauses`: para o jogo enquanto está aberto (no online, não). `leave`: o que o botão de sair faz.
static func open(on: Node, pauses: bool = false, leave: Callable = Callable()) -> SettingsPanel:
	var layer := CanvasLayer.new()
	layer.layer = 80
	on.add_child(layer)
	var panel := SettingsPanel.new()
	panel._pauses = pauses
	panel._leave = leave
	panel.tree_exited.connect(layer.queue_free)
	layer.add_child(panel)
	return panel


static func is_open(tree: SceneTree) -> bool:
	return tree != null and tree.get_first_node_in_group(&"settings_panel") != null


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	add_to_group(&"settings_panel")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var online := _leave.is_valid() and not _pauses
	_was_paused = is_inside_tree() and get_tree().paused
	if _pauses:
		get_tree().paused = true
	var page := MenuPage.new("CONFIGURAÇÕES", "Vale na hora e fica guardado neste aparelho." if not online else "A luta não para enquanto você mexe aqui.", queue_free,
			Color(TitleFrame.PANEL, 0.8 if online else 0.94))
	add_child(page)
	var box := page.body
	_heading(box, "JOGO")
	var play := _grid(box)
	_view = _switch(play, ViewMode.toggle)
	_hints = _switch(play, ViewMode.toggle_hints)
	_steer = _switch(play, ViewMode.next_steer)
	_curve = _switch(play, ViewMode.next_curve)
	_curve.tooltip_text = "LIVRE: a mira só vira com você. COM AJUDA: ela faz metade da curva da pista. AUTOMÁTICA: acompanha a pista inteira."
	_look_row(play)
	_dark = _switch(play, ViewMode.toggle_dark_flash)
	_dark.tooltip_text = "A granada de luz escurece a tela em vez de clarear. Para quem tem sensibilidade à luz."
	if not MobileMode.active():
		var keys := _button("TECLAS E MOUSE", WIDE)
		keys.pressed.connect(func() -> void: ControlsPanel.open(self))
		play.add_child(keys)
	_full = _switch(play, toggle_full)
	_full.visible = can_fill()
	_heading(box, "VÍDEO")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	for i in RenderQuality.LEVEL_NAMES.size():
		var b := _button(RenderQuality.LEVEL_NAMES[i], 80.0)
		b.pressed.connect(func() -> void:
			RenderQuality.set_level(get_tree(), i)
			_refresh())
		_levels.append(b)
		row.add_child(b)
	_fps = MenuPage.button("", 80.0, func() -> void:
		RenderQuality.set_show_fps(not RenderQuality.show_fps)
		get_tree().call_group(&"render_quality", "refresh")
		_refresh())
	row.add_child(_fps)
	_note = MenuPage.label("", 11, TitleLogo.CREAM)
	box.add_child(_note)
	var gpu := RenderQuality.gpu_name()
	if RenderQuality.is_software(gpu):
		_note.add_theme_color_override("font_color", RED)
	elif gpu != "":
		var name_label := MenuPage.label(gpu.left(90), 8, Color(TitleLogo.CREAM, 0.45))
		box.add_child(name_label)
	page.back.text = "VOLTAR AO JOGO" if _leave.is_valid() else "VOLTAR"
	page.back.custom_minimum_size.x = 160.0 if _leave.is_valid() else 100.0
	if _leave.is_valid():
		page.foot.add_child(MenuPage.button("SAIR DA PARTIDA", 160.0, func() -> void:
			queue_free()
			_leave.call()))
	_refresh()
	if is_inside_tree():
		page.back.grab_focus()


func _exit_tree() -> void:
	if _pauses:
		get_tree().paused = _was_paused


## O navegador muda a tela cheia por conta própria (Esc, F11): o botão acompanha.
func _process(_delta: float) -> void:
	_full.text = "TELA CHEIA: %s" % _yes(is_full())


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		queue_free()


func _refresh() -> void:
	for i in _levels.size():
		MenuPage.paint(_levels[i], i == RenderQuality.level)
	_note.text = SLOW if RenderQuality.is_software(RenderQuality.gpu_name()) else NOTES[RenderQuality.level]
	_fps.text = "FPS: %s" % _yes(RenderQuality.show_fps)
	_view.text = ViewMode.label()
	_steer.text = "RESPOSTA DA MOTO: %s" % ViewMode.STEERS[ViewMode.steer]
	_look.text = "%s: %d%%" % ["SENSIBILIDADE DA MIRA" if MobileMode.active() else "SENSIBILIDADE DO MOUSE", ViewMode.look]
	_curve.text = "MIRA NA CURVA: %s" % ViewMode.CURVES[ViewMode.curve]
	_dark.text = "CLARÃO ESCURO: %s" % _yes(ViewMode.dark_flash)
	_hints.text = "AJUDA DOS COMANDOS: %s" % _yes(ViewMode.hints)


## Menos e mais, com o valor no meio.
func _look_row(grid: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	grid.add_child(row)
	for by: int in [-1, 1]:
		var b := MenuPage.button("−" if by < 0 else "+", 30.0, func() -> void:
			ViewMode.step_look(by)
			_refresh())
		row.add_child(b)
		if by < 0:
			_look = MenuPage.label("", 11, TitleLogo.CREAM)
			_look.custom_minimum_size.x = WIDE - 68.0
			_look.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(_look)


static func _yes(on: bool) -> String:
	return "SIM" if on else "NÃO"


func _heading(box: Control, text: String) -> void:
	box.add_child(MenuPage.label(text, 10, Color(TitleLogo.CREAM, 0.7)))


func _grid(box: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	return grid


func _switch(grid: Control, action: Callable) -> Button:
	var b := _button("", WIDE)
	b.pressed.connect(func() -> void:
		action.call()
		_refresh())
	grid.add_child(b)
	return b


static func is_full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## iPhone não deixa página nenhuma ocupar a tela toda.
static func can_fill() -> bool:
	return not OS.has_feature("web") or bool(JavaScriptBridge.eval("!!(document.fullscreenEnabled || document.webkitFullscreenEnabled)", true))


static func toggle_full() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_full() else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _button(text: String, width: float) -> Button:
	return MenuPage.button(text, width, func() -> void: pass)
