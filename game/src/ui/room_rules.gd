class_name RoomRules
extends VBoxContainer
## As regras da sala com amigos (ADR-104): mapas no sorteio, atalhos e as opções da luta. O dono mexe; os
## outros veem o mesmo quadro, parado. Clique na metade direita de uma opção avança, na esquerda volta.

signal changed(rules: Dictionary)

const GOLD := MenuPage.GOLD
const CELL := Vector2(122, 30)
const SHORT := {"anel": "ANEL", "serra": "SERRA", "brejo": "BREJO", "torcido": "TORCIDO", "metro": "METRÔ"}
const STAGES := 5  ## etapas da caçada

var rules := PvpRules.defaults()
var editable := false
var _tiles: Array[MapTile] = []
var _order_row: Control
var _order_button: Button
var _chips: Array[Button] = []
var _tip: Label
var _cursor := 0  ## round que o próximo toque num mapa preenche
var _hunt := false
var _presets: Control
var _preset_buttons := {}
var _grid: GridContainer
var _cells := {}  ## opção → [botão, valor]


## As últimas regras usadas neste aparelho.
static func saved() -> Dictionary:
	var out := PvpRules.clean(JSON.parse_string(str(PvpClient.load_pref("rules", "{}"))))
	# Mapa novo no jogo: quem deixava todos acesos continua com todos.
	var known := int(PvpClient.load_pref("maps_known", CampaignRun.MAP_ORDER.size()))
	var all := PvpRules.all_maps()
	if known < all.size():
		if (out.maps as Array).size() >= known:
			out.maps = all
		PvpClient.save_pref("maps_known", all.size())
	return out


func _init() -> void:
	add_theme_constant_override("separation", 5)
	var maps := _row()
	for id: String in PvpRules.all_maps():
		var tile := MapTile.new(id)
		tile.pressed.connect(_toggle_map.bind(id))
		_tiles.append(tile)
		maps.add_child(tile)
	_order_row = _row()
	_order_button = _plain("", Vector2(CELL.x, 22))
	_order_button.pressed.connect(_toggle_order)
	_order_row.add_child(_order_button)
	var list := HBoxContainer.new()
	list.custom_minimum_size.x = CELL.x * 3.0 + 16.0
	list.add_theme_constant_override("separation", 4)
	_order_row.add_child(list)
	_tip = _label("Os mapas acesos entram no sorteio.", 10, Color(TitleLogo.CREAM, 0.6))
	_tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	list.add_child(_tip)
	for i in PvpRules.ORDER_SIZE:
		var chip := _plain("", Vector2(0, 22))
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.clip_text = true
		chip.add_theme_font_size_override("font_size", 9)
		chip.pressed.connect(func() -> void:
			if editable:
				_cursor = i
				_refresh())
		_chips.append(chip)
		list.add_child(chip)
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
	_grid.add_theme_constant_override("v_separation", 4)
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


## `can_order`: o servidor já sabe seguir uma ordem (ADR-105).
func show_rules(p_rules: Dictionary, mode: StringName, p_editable: bool, can_order: bool = true) -> void:
	rules = PvpRules.clean(p_rules)
	editable = p_editable
	_hunt = mode == PvpMatch.HUNT
	_order_row.visible = can_order
	for tile in _tiles:
		tile.visible = not (_hunt and tile.id == str(PvpRules.METRO))  # o caminhão não cabe lá (ADR-164)
	if not can_order:
		rules.order = []
	_grid.visible = mode != PvpMatch.HUNT  # na caçada só os mapas mudam
	_presets.visible = _grid.visible and editable
	_refresh()


func _refresh() -> void:
	var order: Array = rules.order
	var fixed := not order.is_empty()
	var count := _rounds()
	_cursor = clampi(_cursor, 0, count - 1)
	_order_button.text = "ORDEM: ESCOLHIDA" if fixed else "ORDEM: SORTEADA"
	_order_button.add_theme_color_override(&"font_color", GOLD if fixed else TitleLogo.CREAM)
	_paint(_order_button, fixed)
	_tip.visible = not fixed
	for i in _chips.size():
		_chips[i].visible = fixed and i < count
		if not _chips[i].visible:
			continue
		var map: String = order[i % order.size()]
		_chips[i].text = "%d %s" % [i + 1, SHORT[map]]
		_paint(_chips[i], editable and i == _cursor)
		_chips[i].add_theme_color_override(&"font_color", (MapTile.COLORS[map] as Color).lightened(0.25))
	for tile in _tiles:
		var falls: Array = range(count).filter(func(i: int) -> bool: return fixed and order[i % order.size()] == tile.id).map(func(i: int) -> String: return str(i + 1))
		tile.note = " · ".join(falls)
		tile.set_pressed_no_signal(not falls.is_empty() if fixed else (rules.maps as Array).has(tile.id))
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


func _rounds() -> int:
	return STAGES if _hunt else int(PvpRules.value(rules, &"rounds"))


func _toggle_order() -> void:
	var next := rules.duplicate()
	next.order = PvpRules.first_order(rules) if (rules.order as Array).is_empty() else []
	_cursor = 0
	_change(next)


## No sorteio, acende ou apaga o mapa. Na ordem escolhida, põe o mapa no round marcado e passa ao seguinte.
func _toggle_map(id: String) -> void:
	if not (rules.order as Array).is_empty():
		var with_it := rules.duplicate()
		var order := PvpRules.first_order({"maps": rules.order})  # completa a lista, se veio curta
		order[_cursor] = id
		with_it.order = order
		_cursor = (_cursor + 1) % _rounds()
		_change(with_it)
		return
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
