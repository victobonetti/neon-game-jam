class_name SkillSelect
extends Control
## Escolha da skill antes da partida (ADR-97): roguelike, online, arena e sandbox passam por aqui.
## Mouse, toque, 1/2/3, setas e Enter ou controle; Esc volta. A última escolha já vem apontada.

const CREAM := TitleLogo.CREAM
const CARD := Vector2(172, 206)

var on_done: Callable
var _cards: Array[Button] = []


## Abre por cima de `parent`; `done` roda depois da escolha (já guardada em SkillCatalog.chosen).
static func open(parent: Node, done: Callable) -> SkillSelect:
	var screen := SkillSelect.new()
	screen.on_done = done
	parent.add_child(screen)
	return screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var back := ColorRect.new()
	back.color = Color(TitleFrame.PANEL, 0.97)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)
	box.add_child(_label("ESCOLHA SUA SKILL", 26, CREAM))
	box.add_child(_label("Vale a partida inteira. Enche com o tempo, e mais rápido quando você acerta ou apara.", 10, Color(CREAM, 0.75)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for i in SkillCatalog.IDS.size():
		var card := _card(i, SkillCatalog.IDS[i])
		_cards.append(card)
		row.add_child(card)
	var out := Button.new()
	out.text = "VOLTAR"
	out.custom_minimum_size = Vector2(100, 24)
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	out.add_theme_font_size_override("font_size", 11)
	out.pressed.connect(queue_free)
	box.add_child(out)
	_cards[maxi(0, SkillCatalog.IDS.find(SkillCatalog.chosen))].grab_focus()


func _card(i: int, id: StringName) -> Button:
	var data: Dictionary = SkillCatalog.DATA[id]
	var color: Color = data.color
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.clip_contents = true
	for state: Array in [["normal", 0.05, 1], ["hover", 0.2, 2], ["focus", 0.2, 2], ["pressed", 0.35, 2]]:
		var style := StyleBoxFlat.new()
		style.bg_color = TitleFrame.PANEL.lerp(color, state[1])
		style.border_color = color if state[2] > 1 else Color(color, 0.45)
		style.set_border_width_all(state[2])
		style.border_width_top = 4
		b.add_theme_stylebox_override(state[0], style)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(_choose.bind(id))
	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 3)
	b.add_child(body)
	var icon := SkillIcon.new()
	icon.id = id
	icon.color = color
	icon.custom_minimum_size = Vector2(0, 46)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(icon)
	body.add_child(_label("%d   %s" % [i + 1, data.name], 13, color))
	var text := _label(data.desc, 9, CREAM)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(CARD.x - 20.0, 48)
	body.add_child(text)
	for line: Array in data.lines + [["Recarga", "%d s" % roundi(data.recharge)]]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(row)
		var left := _label(line[0], 9, Color(CREAM, 0.6))
		left.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		row.add_child(_label(line[1], 9, color.lerp(Color.WHITE, 0.3)))
	return b


func _choose(id: StringName) -> void:
	SkillCatalog.choose(id)
	Sfx.play(get_parent(), &"button", -6.0)
	queue_free()
	if on_done.is_valid():
		on_done.call()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var i := key.physical_keycode - KEY_1
		if i >= 0 and i < _cards.size():
			get_viewport().set_input_as_handled()
			_choose(SkillCatalog.IDS[i])


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -1)
	return l
