class_name ControlsPanel
extends Control
## Teclas do PC (ADR-133): clique num lugar e aperte a tecla ou o botão do mouse. Esc desiste e Delete
## deixa o lugar vazio. Abre por cima das configurações.

const NAME_WIDE := 112.0
const KEY_WIDE := 66.0
const ROWS := 9
const HELP := "Clique num lugar e aperte a tecla ou o botão do mouse. A roda sempre troca de arma e Esc sempre pausa."
const GOLD := Color(1.0, 0.82, 0.32)

var page: MenuPage
var _slots := {}  ## [ação, lugar] -> Button
var _waiting: Array = []  ## [ação, lugar] que espera a tecla


static func open(on: Node) -> ControlsPanel:
	var panel := ControlsPanel.new()
	on.add_child(panel)
	return panel


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page = MenuPage.new("TECLAS", HELP, queue_free)
	add_child(page)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	page.body.add_child(columns)
	var list: VBoxContainer
	for i in KeyBindings.ACTIONS.size():
		if i % ROWS == 0:
			list = VBoxContainer.new()
			list.add_theme_constant_override("separation", 3)
			columns.add_child(list)
		var action: StringName = KeyBindings.ACTIONS[i][0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		list.add_child(row)
		var title := MenuPage.label(KeyBindings.ACTIONS[i][1], 9, TitleLogo.CREAM)
		title.custom_minimum_size.x = NAME_WIDE
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(title)
		for slot in KeyBindings.SLOTS:
			var b := MenuPage.button("", KEY_WIDE, _ask.bind(action, slot))
			b.custom_minimum_size.y = 21.0
			b.clip_text = true
			b.add_theme_font_size_override("font_size", 9)
			_slots[[action, slot]] = b
			row.add_child(b)
	page.foot.add_child(MenuPage.button("RESTAURAR PADRÃO", 150.0, func() -> void:
		KeyBindings.reset()
		_say("Teclas de fábrica de volta.")
		_refresh()))
	_refresh()
	if is_inside_tree():
		page.back.grab_focus()


func _refresh() -> void:
	for key: Array in _slots:
		var b: Button = _slots[key]
		var code: int = KeyBindings.codes(key[0])[key[1]]
		var waits := key == _waiting
		b.text = "APERTE..." if waits else ("—" if code == 0 else KeyBindings.code_name(code))
		MenuPage.paint(b, waits)
		var lost := KeyBindings.codes(key[0]) == [0, 0]  # nenhuma tecla faz isto
		b.modulate = TitleLogo.RED.lightened(0.3) if lost and not waits else (Color.WHITE if code != 0 or waits else Color(1, 1, 1, 0.45))


func _say(text: String, color: Color = GOLD) -> void:
	page.subtitle.text = text
	page.subtitle.add_theme_color_override("font_color", color)


func _ask(action: StringName, slot: int) -> void:
	_waiting = [action, slot]
	_say("%s: aperte a tecla ou o botão do mouse.   Esc desiste   •   Delete deixa vazio" % KeyBindings.title_of(action))
	_refresh()


func _input(event: InputEvent) -> void:
	if _waiting.is_empty():
		if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
			get_viewport().set_input_as_handled()
			queue_free()
		return
	if event is InputEventJoypadButton and event.is_pressed():
		get_viewport().set_input_as_handled()
		_done(HELP, Color(TitleLogo.CREAM, 0.7))
		return
	if not (event is InputEventKey or event is InputEventMouseButton) or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed():
		take(event)


## A tecla que o jogador apertou para o lugar que espera.
func take(event: InputEvent) -> void:
	var code := KeyBindings.code_of(event)
	if code == 0:
		return
	if code == KEY_ESCAPE:
		_done(HELP, Color(TitleLogo.CREAM, 0.7))
		return
	var action: StringName = _waiting[0]
	if code == KEY_DELETE:
		KeyBindings.clear(action, _waiting[1])
		_done("%s: lugar vazio." % KeyBindings.title_of(action))
		return
	var why := KeyBindings.refusal(code, OS.has_feature("web"))
	if why != "":
		_say(why, TitleLogo.RED.lightened(0.3))
		return
	var printed := ""
	if event is InputEventKey and (event as InputEventKey).key_label != KEY_NONE:
		printed = OS.get_keycode_string((event as InputEventKey).key_label).to_upper()
	var other := KeyBindings.assign(action, _waiting[1], code, printed)
	_done("%s agora é %s.%s" % [KeyBindings.title_of(action), KeyBindings.code_name(code),
			"   Era de %s, que %s." % [KeyBindings.title_of(other), "ficou com " + KeyBindings.spoken(other) if not KeyBindings.labels(other).is_empty() else "ficou SEM TECLA"] if other != &"" else ""])


func _done(text: String, color: Color = GOLD) -> void:
	_waiting = []
	_say(text, color)
	_refresh()
