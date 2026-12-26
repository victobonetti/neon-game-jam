class_name SandboxPanel
extends Control
## Os aprimoramentos do sandbox (ADR-150): à esquerda os assuntos, à direita as cartas de cada um. Clicar liga e
## desliga, sem limite. O jogo fica parado enquanto está aberto e tudo vale ao fechar.

signal closed(ids: Array[StringName])
signal map_picked(id: StringName)  ## pediram outro mapa (ADR-165)

const LEFT := 142.0
const ROW := 40.0

var on: Array[StringName] = []
var page: MenuPage
var rows: Dictionary = {}  ## id → botão da carta
var tabs: Dictionary = {}  ## assunto → botão
var _groups: Dictionary = {}  ## assunto → cartas, na ordem da tela
var _at := ""
var _list: VBoxContainer
var _scroll: ScrollContainer
var _these: Button
var _maps: MapPage


func _init(run: SandboxRun, map: StringName = &"treino") -> void:
	on = run.taken.duplicate()
	process_mode = PROCESS_MODE_ALWAYS
	z_index = 70
	for name: String in ["PILOTO E MOTO", "SKILL"]:
		_groups[name] = []
	for id in run.weapons:
		_groups[WeaponCatalog.name_of(id)] = []
	for u in SandboxRun.options(run.skill):
		var name := "SKILL" if u.has("skill") else UpgradeCatalog.scope_name(u)
		if not _groups.has(name):
			_groups[name] = []
		(_groups[name] as Array).append(u)
	page = MenuPage.new("APRIMORAMENTOS", "", close)
	add_child(page)
	page.back.text = "TREINAR"
	page.back.custom_minimum_size.x = 80.0
	page.foot.add_child(MenuPage.button("MAPA: " + MapTile.title_of(map), 116.0, func() -> void: _open_maps(map)))
	_these = MenuPage.button("", 112.0, _toggle_these)
	page.foot.add_child(_these)
	page.foot.add_child(MenuPage.button("LIGAR TUDO", 92.0, func() -> void: _set_many(_all(), true)))
	page.foot.add_child(MenuPage.button("LIMPAR TUDO", 96.0, func() -> void: _set_many(_all(), false)))
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 8)
	page.body.add_child(columns)
	var side := _scroller(columns)
	(side.get_parent() as Control).custom_minimum_size.x = LEFT
	for name: String in _groups:
		if (_groups[name] as Array).is_empty():
			continue
		var b := MenuPage.button("", LEFT - 10.0, show_group.bind(name))
		b.custom_minimum_size.y = 24.0 if MobileMode.active() else 20.0
		b.add_theme_font_size_override("font_size", 9)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.mouse_filter = Control.MOUSE_FILTER_PASS  # o dedo arrasta a lista por cima dele
		tabs[name] = b
		side.add_child(b)
	_list = _scroller(columns)
	_scroll = _list.get_parent()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_group(tabs.keys()[0])


func _open_maps(here: StringName) -> void:
	_maps = MapPage.new(SandboxRun.maps(), here, func(id: StringName) -> void:
		close()
		if id != here:
			map_picked.emit(id))
	add_child(_maps)
	_maps.tree_exited.connect(func() -> void:
		if is_inside_tree() and not is_queued_for_deletion():
			(tabs[_at] as Button).grab_focus())


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	(tabs[_at] as Button).grab_focus()


func show_group(name: String) -> void:
	_at = name
	rows.clear()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	for u: Dictionary in _groups[name]:
		_list.add_child(_row(u))
	_refresh()


func toggle(id: StringName) -> void:
	_set_many([id], not on.has(id))


func close() -> void:
	if is_queued_for_deletion():
		return
	if is_inside_tree():
		get_tree().paused = false
	closed.emit(on)
	queue_free()


func _all() -> Array:
	var out := []
	for name: String in _groups:
		out.append_array(_ids(name))
	return out


func _ids(name: String) -> Array:
	return (_groups[name] as Array).map(func(u: Dictionary) -> StringName: return u.id)


func _full(name: String) -> bool:
	return _ids(name).all(func(id: StringName) -> bool: return on.has(id))


func _toggle_these() -> void:
	_set_many(_ids(_at), not _full(_at))


func _set_many(ids: Array, wanted: bool) -> void:
	for id: StringName in ids:
		on.erase(id)
		if wanted:
			on.append(id)
	_refresh()


func _refresh() -> void:
	for name: String in tabs:
		var have := _ids(name).filter(func(id: StringName) -> bool: return on.has(id)).size()
		(tabs[name] as Button).text = " %s  %d/%d" % [name, have, _ids(name).size()]
		MenuPage.paint(tabs[name], name == _at)
	for id: StringName in rows:
		(rows[id] as Card).lit = on.has(id)
		(rows[id] as Card).queue_redraw()
	_these.text = "DESLIGAR ESTES" if _full(_at) else "LIGAR ESTES"
	page.subtitle.text = "%d ligados. Quantos você quiser, em qualquer combinação." % on.size()


func _scroller(columns: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	columns.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	scroll.add_child(box)
	return box


func _row(u: Dictionary) -> Card:
	var c := Card.new()
	c.ink = UpgradeCatalog.TIER_COLORS[u.tier]
	c.custom_minimum_size.y = ROW
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
		c.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var icon := UpgradeIcon.make(u.id, c.ink, 26.0)
	icon.position = Vector2(6, 7)
	c.add_child(icon)
	var title := MenuPage.label(u.name, 10, TitleLogo.CREAM)
	title.position = Vector2(38, 2)
	c.add_child(title)
	var note := MenuPage.label(u.desc, 8, Color(TitleLogo.CREAM, 0.75))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_constant_override("line_spacing", -1)
	note.position = Vector2(38, 15)
	note.size = Vector2(MenuPage.WIDTH - LEFT - 100.0, 24)
	c.add_child(note)
	c.pressed.connect(toggle.bind(u.id))
	rows[u.id] = c
	return c


func _input(event: InputEvent) -> void:
	if is_instance_valid(_maps):
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or opens(event):
		get_viewport().set_input_as_handled()
		close()


## A tecla que abre e fecha: U, ou SELECT no controle.
static func opens(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_U
	return event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_BACK


## Uma carta em linha, na cor da raridade: cheia e com a marca quando está ligada.
class Card:
	extends Button
	var ink := Color.WHITE
	var lit := false

	func _draw() -> void:
		var box := Rect2(Vector2.ZERO, size)
		draw_rect(box, Color(ink, 0.2) if lit else MenuPage.FIELD)
		draw_rect(box, TitleLogo.CREAM if is_hovered() or has_focus() else Color(ink, 0.9 if lit else 0.25), false, 1.0)
		draw_rect(Rect2(0, 0, 3, size.y), Color(ink, 1.0 if lit else 0.35))
		var c := Vector2(size.x - 18.0, size.y * 0.5)
		draw_rect(Rect2(c - Vector2(7, 7), Vector2(14, 14)), Color(ink, 1.0 if lit else 0.4), lit, -1.0 if lit else 1.0)
		if lit:
			draw_polyline(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-1, 3.5), c + Vector2(4.5, -4)]), TitleFrame.PANEL, 2.0, true)
