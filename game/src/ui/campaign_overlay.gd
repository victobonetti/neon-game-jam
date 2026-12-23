extends Control
## Telas do roguelike por cima da luta (ADR-45, ADR-64): abertura da luta, avisos dos chefes, as
## três cartas depois da vitória (ADR-73), derrota e vitória final.
## Cartas: mouse ou 1/2/3 escolhem; Q/W/E trocam cada carta uma vez.

signal continue_pressed
signal restart_pressed
signal menu_pressed

const RED := Color(1.0, 0.34, 0.24)
const CYAN := Color(0.31, 1.0, 0.88)
const GOLD := Color(1.0, 0.82, 0.32)
const INK := Color(0.95, 0.93, 0.88)
const INTRO_TIME := 3.2
const BANNER_TIME := 2.2
const REROLL_KEYS := [KEY_Q, KEY_W, KEY_E]
const CARD_SIZE := Vector2(192, 188)

var run: CampaignRun
var _intro_t := -1.0
var _banner_t := -1.0
var _banner := ["", ""]
var _panel: Control
var _choosing := false  ## as cartas estão na mesa
var _last_usec := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()


func show_intro() -> void:
	_intro_t = 0.0


func banner(title: String, subtitle: String = "") -> void:
	_banner = [title, subtitle]
	_banner_t = 0.0


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_usec) / 1e6, 0.0, 0.1)
	_last_usec = now
	if _intro_t >= 0.0:
		_intro_t += dt
		if _intro_t > INTRO_TIME:
			_intro_t = -1.0
	if _banner_t >= 0.0:
		_banner_t += dt
		if _banner_t > BANNER_TIME:
			_banner_t = -1.0
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _panel == null or not (event is InputEventKey) or not (event as InputEventKey).pressed:
		return
	var key := (event as InputEventKey).physical_keycode
	if not _choosing:
		return
	if key >= KEY_1 and key < KEY_1 + run.cards.size():
		get_viewport().set_input_as_handled()  # antes: escolher troca de cena e tira este nó da árvore
		_pick(key - KEY_1)
	elif REROLL_KEYS.has(key):
		get_viewport().set_input_as_handled()
		_reroll(REROLL_KEYS.find(key))


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var view := get_viewport_rect().size
	if _intro_t >= 0.0 and run != null:
		var a := clampf(_intro_t / 0.25, 0.0, 1.0) * (1.0 - smoothstep(INTRO_TIME - 0.6, INTRO_TIME, _intro_t))
		var data := run.level_data()
		var boss := run.is_boss()
		draw_rect(Rect2(0, view.y * 0.24, view.x, 96), Color(0, 0, 0, 0.55 * a))
		_center(font, "LUTA %d / %d  •  %s%s" % [run.level + 1, CampaignRun.LEVEL_COUNT,
				CampaignRun.MAPS[CampaignRun.map_of(run.level)], "  •  CHEFE" if boss else ""],
				view.y * 0.24 + 16, 11, Color(CYAN, a))
		_center(font, data.name, view.y * 0.24 + 44, 26, Color(RED if boss else INK, a))
		_center(font, data.hint, view.y * 0.24 + 64, 11, Color(INK, 0.85 * a))
		_center(font, "CÓDIGO DESTA LUTA: %s" % data.code, view.y * 0.24 + 88, 10, Color(GOLD, 0.9 * a))
	if _banner_t >= 0.0:
		var a := clampf(_banner_t / 0.12, 0.0, 1.0) * (1.0 - smoothstep(BANNER_TIME - 0.5, BANNER_TIME, _banner_t))
		var pop := 1.0 + 0.4 * exp(-_banner_t * 10.0)
		_center(font, _banner[0], view.y * 0.22, int(22 * pop), Color(GOLD, a))
		if _banner[1] != "":
			_center(font, _banner[1], view.y * 0.22 + 16, 11, Color(INK, a))


func _center(font: Font, text: String, y: float, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2((get_viewport_rect().size.x - w) * 0.5, y)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(3, size / 5), Color(0, 0, 0, 0.85 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


# --- Telas de fim de luta -----------------------------------------------------------------------

## Três cartas: duas melhorias e uma arma, com os números de `WeaponStats` (ADR-73).
func show_cards() -> void:
	_choosing = true
	var box := _open_panel(_cards_title(), _cards_help(), GOLD, 20)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for i in run.cards.size():
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 3)
		row.add_child(column)
		column.add_child(_card(i, run.cards[i]))
		var again := _button("TROCADA" if run.rerolled[i] else "%s  TROCAR CARTA" % ["Q", "W", "E"][i], _reroll.bind(i))
		again.disabled = run.rerolled[i]
		again.custom_minimum_size = Vector2(CARD_SIZE.x, 18)
		again.add_theme_font_size_override("font_size", 9)
		column.add_child(again)
	var held: Array[String] = []
	for slot in WeaponCatalog.CATEGORIES:
		var id := run.weapon_in(slot)
		held.append("%s: %s" % [WeaponCatalog.category_name(slot), WeaponCatalog.name_of(id) if id != &"" else "vazia"])
	held.append("SKILL: %s" % SkillCatalog.DATA[run.skill].short)
	box.add_child(_label("   •   ".join(held), 10, CYAN))
	box.add_child(_label(_cards_note(), 9, INK))
	if not run.taken.is_empty():
		var names := run.taken.map(func(id: StringName) -> String: return UpgradeCatalog.find(id).name)
		var list := _label("SUAS MELHORIAS: " + ", ".join(names), 8, Color(INK, 0.75))
		list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.custom_minimum_size = Vector2(CARD_SIZE.x * 3.0, 0)
		box.add_child(list)


## Textos que o PvP troca (ADR-77).
func _cards_title() -> String:
	return "ESCOLHA UMA CARTA"


func _cards_help() -> String:
	return "1, 2, 3 escolhem   •   Q, W, E trocam a carta (uma vez cada)"


func _cards_note() -> String:
	return "Piloto %d/%d   •   Moto %d/%d   (já com a cura entre lutas)" % [
		roundi(run.rider), roundi(run.stats.max_rider), roundi(run.machine), roundi(run.stats.max_machine)]


func _card(i: int, data: Dictionary) -> Button:
	var is_weapon := data.has("weapon_id")
	var color: Color = WeaponCatalog.color_of(data.weapon_id) if is_weapon else UpgradeCatalog.TIER_COLORS[data.tier]
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.focus_mode = Control.FOCUS_NONE
	card.clip_contents = true
	for state: Array in [["normal", 0.1, 1], ["hover", 0.28, 2], ["pressed", 0.4, 2]]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.03, 0.03, 0.07).lerp(color, state[1])
		style.bg_color.a = 0.95
		style.border_color = color
		style.set_border_width_all(state[2])
		style.border_width_top = 4
		card.add_theme_stylebox_override(state[0], style)
	card.pressed.connect(_pick.bind(i))
	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 2)
	card.add_child(body)
	var rules := JoustRules.new()
	if is_weapon:
		var id: StringName = data.weapon_id
		_text(body, "%d   ARMA %s" % [i + 1, WeaponCatalog.category_name(WeaponCatalog.slot_of(id))], 8, color)
		_text(body, WeaponCatalog.name_of(id), 13, INK)
		_text(body, WeaponCatalog.desc_of(id), 8, Color(INK, 0.8))
		for line in WeaponStats.lines(id, WeaponStats.rules_for(rules, id, run.weapon_mods(id))):
			_stat_row(body, line.label, line.text, color)
		var old := run.weapon_in(WeaponCatalog.slot_of(id))
		if old != &"":
			_text(body, "Entra no lugar de: %s" % WeaponCatalog.name_of(old), 8, RED)
	else:
		_text(body, "%d   %s  •  %s" % [i + 1, UpgradeCatalog.TIER_NAMES[data.tier], UpgradeCatalog.scope_name(data)], 8, color)
		_text(body, data.name, 13, INK)
		_text(body, data.desc, 10, Color(INK, 0.9))
		if data.has("weapon"):
			var id: StringName = data.weapon
			for line in WeaponStats.compare(id, WeaponStats.rules_for(rules, id, run.weapon_mods(id)),
					WeaponStats.rules_for(rules, id, run.weapon_mods(id, data))):
				_stat_row(body, line.label, "%s > %s" % [line.before, line.after], color)
	return card


func _text(parent: Control, text: String, size: int, color: Color) -> void:
	var l := _label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(CARD_SIZE.x - 16.0, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_constant_override("line_spacing", -1)
	parent.add_child(l)


## Rótulo à esquerda, número à direita.
func _stat_row(parent: Control, label: String, value: String, color: Color) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var left := _label(label, 8, Color(INK, 0.65))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	var right := _label(value, 8, color.lerp(Color.WHITE, 0.4))
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)


func _reroll(i: int) -> void:
	if _choosing and run.reroll(i):
		show_cards()


func show_defeat() -> void:
	var box := _open_panel("VOCÊ CAIU", "Luta %d de %d  •  %s" % [run.level + 1, CampaignRun.LEVEL_COUNT, run.level_data().name], RED)
	box.add_child(_label("Dano causado na corrida: %d" % roundi(run.dealt), 12, INK))
	_end_buttons(box)


func show_victory() -> void:
	var box := _open_panel("CAMPEÃO DO BREJO", "As %d lutas vencidas" % CampaignRun.LEVEL_COUNT, GOLD)
	box.add_child(_label("Dano causado na corrida: %d" % roundi(run.dealt), 12, INK))
	_end_buttons(box)


func _end_buttons(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(_button("↻  NOVA CORRIDA", func() -> void: restart_pressed.emit()))
	row.add_child(_button("MENU", func() -> void: menu_pressed.emit()))


func _pick(i: int) -> void:
	if not _choosing or i >= run.cards.size():
		return
	_choosing = false
	run.take(run.cards[i])
	continue_pressed.emit()


func _open_panel(title: String, subtitle: String, color: Color, size: int = 28) -> VBoxContainer:
	if _panel != null:
		_panel.queue_free()
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.06, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_panel = shade
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 5)
	center.add_child(box)
	box.add_child(_label(title, size, color))
	box.add_child(_label(subtitle, 11, INK))
	return box


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	return l


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(130, 30)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(action)
	return b
