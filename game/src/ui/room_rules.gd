class_name RoomRules
extends VBoxContainer
## As regras da sala com amigos (ADR-104): mapas no sorteio, atalhos e as opções da luta. O dono mexe; os
## outros veem o mesmo quadro, parado. Clique na metade direita de uma opção avança, na esquerda volta.

signal changed(rules: Dictionary)

const GOLD := Color(1.0, 0.82, 0.32)
const CELL := Vector2(138, 32)

var rules := PvpRules.defaults()
var editable := false
var _tiles: Array[MapTile] = []
var _presets: Control
var _preset_buttons := {}
var _grid: GridContainer
var _cells := {}  ## opção → [botão, valor]


## As últimas regras usadas neste aparelho.
static func saved() -> Dictionary:
	return PvpRules.clean(JSON.parse_string(str(PvpClient.load_pref("rules", "{}"))))


func _init() -> void:
	add_theme_constant_override("separation", 6)
	var maps := _row()
	for id: String in PvpRules.all_maps():
		var tile := MapTile.new(id)
		tile.pressed.connect(_toggle_map.bind(id))
		_tiles.append(tile)
		maps.add_child(tile)
	_presets = _row()
	for name: String in PvpRules.PRESETS:
		var b := _plain(name, Vector2(CELL.x, 20))
		b.pressed.connect(func() -> void: _change(PvpRules.with_preset(rules, name)))
		_preset_buttons[name] = b
		_presets.add_child(b)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 6)
	add_child(_grid)
	for id: StringName in PvpRules.OPTIONS:
		var b := _plain("", CELL)
		b.gui_input.connect(_on_cell_input.bind(id, b))
		var body := VBoxContainer.new()
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.alignment = BoxContainer.ALIGNMENT_CENTER
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_theme_constant_override("separation", -3)
		b.add_child(body)
		body.add_child(_label(PvpRules.OPTIONS[id].name, 8, Color(TitleLogo.CREAM, 0.6)))
		var value := _label("", 11, TitleLogo.CREAM)
		body.add_child(value)
		_cells[id] = [b, value]
		_grid.add_child(b)


func show_rules(p_rules: Dictionary, mode: StringName, p_editable: bool) -> void:
	rules = PvpRules.clean(p_rules)
	editable = p_editable
	_grid.visible = mode != PvpMatch.HUNT  # na caçada só os mapas mudam
	_presets.visible = _grid.visible and editable
	_refresh()


func _refresh() -> void:
	for tile in _tiles:
		tile.set_pressed_no_signal((rules.maps as Array).has(tile.id))
		tile.disabled = not editable
		tile.queue_redraw()
	var preset := PvpRules.preset_of(rules)
	for name: String in _preset_buttons:
		_paint(_preset_buttons[name], name == preset)
		(_preset_buttons[name] as Button).add_theme_color_override(&"font_color", GOLD if name == preset else TitleLogo.CREAM)
	for id: StringName in _cells:
		var usual := int(rules[str(id)]) == int(PvpRules.OPTIONS[id].at)
		var text := PvpRules.text(rules, id)
		var value: Label = _cells[id][1]
		value.text = "‹  %s  ›" % text if editable else text
		value.add_theme_color_override("font_color", TitleLogo.CREAM if usual else GOLD)
		_paint(_cells[id][0], not usual)


func _toggle_map(id: String) -> void:
	var some: Array = PvpRules.all_maps().filter(func(m: String) -> bool: return (rules.maps as Array).has(m) != (m == id))
	if some.is_empty():
		_refresh()  # sobra sempre ao menos um
		return
	var next := rules.duplicate()
	next.maps = some
	_change(next)


func _on_cell_input(event: InputEvent, id: StringName, cell: Button) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		cycle(id, 1 if click.position.x > cell.size.x * 0.5 else -1)


func cycle(id: StringName, by: int) -> void:
	var next := rules.duplicate()
	next[str(id)] = posmod(int(rules[str(id)]) + by, PvpRules.OPTIONS[id].values.size())
	_change(next)


func _change(next: Dictionary) -> void:
	if not editable:
		return
	rules = next
	_refresh()
	if is_inside_tree():
		Sfx.play(self, &"button", -10.0)
	changed.emit(rules)


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	return row


func _plain(text: String, least: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = least
	b.add_theme_font_size_override("font_size", 10)
	_paint(b, false)
	return b


func _paint(b: Button, on: bool) -> void:
	for state: Array in [[&"normal", 0.0], [&"hover", 0.12], [&"pressed", 0.2]]:
		var style := StyleBoxFlat.new()
		style.bg_color = TitleFrame.PANEL.lerp(GOLD if on else TitleLogo.CREAM, state[1] + (0.12 if on else 0.03))
		style.border_color = Color(GOLD, 0.8) if on else Color(TitleLogo.CREAM, 0.18)
		style.set_border_width_all(1)
		b.add_theme_stylebox_override(state[0], style)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
