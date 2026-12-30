class_name SkillSelect
extends Control
## Escolha da classe (ADR-97), da moto (ADR-189) e da primária e da secundária (ADR-140): roguelike e online passam
## por aqui; o sandbox, que já tem todas as armas, só pela classe e pela moto.
## Mouse, toque, 1/2/3, setas e Enter ou controle; Esc volta. A última escolha já vem apontada.

const CREAM := TitleLogo.CREAM
const CARD := Vector2(164, 232)

var on_done: Callable
var ask_code := false
var arms := true  ## depois da moto, escolher as armas
var code := {}  ## o código digitado, já lido (CampaignRun.parse_code); vazio = corrida nova
var _edit: LineEdit
var _status: Label
var _cards: Array[Button] = []
var _page: MenuPage
var _bikes: BikePage
var _kit: KitPage
var sample: CampaignRun  ## a corrida do modo que vem aí, para os números das armas


## Abre por cima de `parent`; `done` roda depois da escolha (já guardada em SkillCatalog.chosen).
## `ask_code`: o rodapé aceita um código de luta (ADR-47), lido de `code` no `done`.
static func open(parent: Node, done: Callable, ask_code: bool = false, arms: bool = true) -> SkillSelect:
	var screen := SkillSelect.new()
	screen.ask_code = ask_code
	screen.arms = arms
	screen.on_done = done
	parent.add_child(screen)
	return screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var page := MenuPage.new("ESCOLHA SUA CLASSE", "A skill vale a partida inteira e enche com o tempo e com acertos." + (" Depois você escolhe a moto e as armas." if arms else " Depois você escolhe a moto."), queue_free).with_gear()
	add_child(page)
	_page = page
	if ask_code:
		_add_code(page)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.body.add_child(row)
	for i in SkillCatalog.IDS.size():
		var card := _card(i, SkillCatalog.IDS[i])
		_cards.append(card)
		row.add_child(card)
	if is_inside_tree():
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
	for line: Array in [["Ideal", " + ".join(data.kit.map(WeaponCatalog.short_of))]] + data.lines + [["Recarga", "%d s" % roundi(data.recharge)]]:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(row)
		var left := _label(line[0], 9, Color(CREAM, 0.6))
		left.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(left)
		row.add_child(_label(line[1], 9, color.lerp(Color.WHITE, 0.3)))
	return b


func _add_code(page: MenuPage) -> void:
	_status = MenuPage.label("CÓDIGO DA LUTA (SE TIVER)", 10, Color(CREAM, 0.7))
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	page.foot.add_child(_status)
	_edit = LineEdit.new()
	_edit.placeholder_text = "NEON-1234"
	_edit.max_length = 16
	_edit.custom_minimum_size = Vector2(CARD.x, 26)
	_edit.add_theme_font_size_override("font_size", 11)
	_edit.text_submitted.connect(func(_t: String) -> void:
		if _read_code():
			_cards[maxi(0, SkillCatalog.IDS.find(SkillCatalog.chosen))].grab_focus())
	MenuPage.paint_edit(_edit)
	TouchTextField.attach(_edit)  # no celular (ADR-88)
	page.foot.add_child(_edit)


## Falso = há um código na caixa e ele não vale.
func _read_code() -> bool:
	code = {}
	if _edit == null or _edit.text.strip_edges() == "":
		return true
	code = CampaignRun.parse_code(_edit.text)
	_status.text = "CÓDIGO INVÁLIDO" if code.is_empty() else "CÓDIGO CERTO: ESCOLHA A CLASSE"
	_status.add_theme_color_override("font_color", TitleLogo.RED if code.is_empty() else MenuPage.GOLD)
	return not code.is_empty()


func _choose(id: StringName) -> void:
	if not _read_code():
		if is_inside_tree():
			_edit.grab_focus()
		return
	SkillCatalog.choose(id)
	Sfx.play(get_parent(), &"button", -6.0)
	_page.hide()
	_bikes = BikePage.new(id, _to_classes, sample)
	_bikes.picked.connect(func(_bike: StringName) -> void:
		if arms:
			_show_kit(id)
		else:
			_finish())
	add_child(_bikes)


func _show_kit(id: StringName) -> void:
	_bikes.hide()
	_kit = KitPage.new(id, _to_bikes, sample)
	_kit.picked.connect(func(kit: Array[StringName]) -> void:
		SkillCatalog.choose_kit(id, kit)
		Sfx.play(get_parent(), &"button", -6.0)
		_finish())
	add_child(_kit)


func _to_bikes() -> void:
	_kit.queue_free()
	_kit = null
	_bikes.show()
	_bikes.refocus()


func _to_classes() -> void:
	_bikes.queue_free()
	_bikes = null
	_page.show()
	_cards[maxi(0, SkillCatalog.IDS.find(SkillCatalog.chosen))].grab_focus()


func _finish() -> void:
	queue_free()
	if on_done.is_valid():
		on_done.call()


func _input(event: InputEvent) -> void:
	if SettingsPanel.is_open(get_tree()):
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _kit != null:
			_kit.back()
		else:
			queue_free()
		return
	if _kit != null or _bikes != null:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and not (_edit != null and _edit.has_focus()):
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
