extends Control
## Telas do roguelike por cima da luta (ADR-45, ADR-64): abertura da luta, avisos dos chefes, as
## três cartas depois da vitória (ADR-73), derrota e vitória final.
## Cartas: mouse ou 1/2/3 escolhem; Q/W/E trocam cada carta uma vez.

signal continue_pressed
signal restart_pressed
signal menu_pressed
## O assunto da mão (ADR-154).
const HAND_TITLES := {&"escolha": "ESCOLHA SUA ARMA PESADA", &"fisica": "MELHORIA DA PRIMÁRIA", &"leve": "MELHORIA DA SECUNDÁRIA",
	&"pesada": "MELHORIA DA PESADA", &"arma": "MELHORIA DE ARMA", &"geral": "MELHORIA GERAL"}

signal cards_changed  ## trocou uma carta: a corrida guardada muda (ADR-134)

const RED := Color(1.0, 0.34, 0.24)
const CYAN := Color(0.31, 1.0, 0.88)
const GOLD := Color(1.0, 0.82, 0.32)
const INK := Color(0.95, 0.93, 0.88)
const INTRO_TIME := 3.2
const BANNER_TIME := 2.2
const REROLL_KEYS := [KEY_Q, KEY_W, KEY_E]
const CREAM := TitleLogo.CREAM
const NAMED_CHIPS := 8  ## até aqui as melhorias da fileira levam o nome

var run: CampaignRun
var _intro_t := -1.0
var _banner_t := -1.0
var _banner := ["", ""]
var _panel: Control
var _choosing := false  ## as cartas estão na mesa
var _on_table: Array = []  ## o que está na mesa, para só a carta nova entrar deslizando
var _strip: LoadoutStrip
var _covered := false  ## a tela das cartas é cheia: o 3D da pista descansa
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
	_cover(_choosing and _panel != null)
	queue_redraw()


func _exit_tree() -> void:
	_cover(false)


func _cover(on: bool) -> void:
	if _covered != on:
		_covered = on
		get_viewport().disable_3d = on


func _unhandled_input(event: InputEvent) -> void:
	if SettingsPanel.is_open(get_tree()):
		return  # no online ele abre por cima das cartas (ADR-123)
	if _choosing and _panel != null and get_viewport().gui_get_focus_owner() == null:
		for way: StringName in [&"ui_left", &"ui_right", &"ui_down", &"ui_up"]:
			if event.is_action_pressed(way):  # setas ou controle: a primeira aponta uma carta
				get_viewport().set_input_as_handled()
				_strip.get_parent().get_child(_strip.get_index() - 1).find_next_valid_focus().grab_focus()
				return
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
		_center(font, _spell(data.hint), view.y * 0.24 + 64, 11, Color(INK, 0.85 * a))
		_center(font, "CÓDIGO DESTA LUTA: %s" % data.code, view.y * 0.24 + 88, 10, Color(GOLD, 0.9 * a))
	if _banner_t >= 0.0:
		var a := clampf(_banner_t / 0.12, 0.0, 1.0) * (1.0 - smoothstep(BANNER_TIME - 0.5, BANNER_TIME, _banner_t))
		var pop := 1.0 + 0.4 * exp(-_banner_t * 10.0)
		_center(font, _banner[0], view.y * 0.22, int(22 * pop), Color(GOLD, a))
		if _banner[1] != "":
			_center(font, _banner[1], view.y * 0.22 + 16, 11, Color(INK, a))


## `{parry}` vira o comando de aparar de quem está jogando.
static func _spell(text: String) -> String:
	return text.replace("{parry}", "toque no botão ciano" if MobileMode.active() else KeyBindings.spoken(&"parry"))


func _center(font: Font, text: String, y: float, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2((get_viewport_rect().size.x - w) * 0.5, y)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(3, size / 5), Color(0, 0, 0, 0.85 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


# --- Telas de fim de luta -----------------------------------------------------------------------

## Três melhorias ou, no meio da partida, as pesadas (ADR-140), com os números de `WeaponStats` (ADR-73, ADR-101).
func show_cards() -> void:
	var before := _on_table if _choosing else []
	_choosing = true
	_on_table = run.cards.map(func(c: Dictionary) -> StringName: return c.get("weapon_id", c.get("id", &"")))
	var box := _open_panel(_cards_title(), _cards_note(), CREAM, 20)
	(_panel as ColorRect).color = TitleFrame.PANEL
	box.add_theme_constant_override("separation", 4)
	(box.get_child(1) as Label).add_theme_font_size_override("font_size", 9)
	var table := CardTable.new(ChoiceCard.SIZE.y + 21.0)
	_strip = LoadoutStrip.make(run, table.custom_minimum_size.x)
	for i in run.cards.size():
		var card := _card(i, run.cards[i])
		table.put(card)
		if i >= before.size() or before[i] != _on_table[i]:  # a que já estava na mesa não entra de novo
			card.enter(0.0 if not before.is_empty() else 0.07 * i)
		if card.is_weapon():
			for on: Signal in [card.mouse_entered, card.focus_entered]:
				on.connect(_strip.set_leaving.bind(WeaponCatalog.slot_of(card.weapon)))
			for off: Signal in [card.mouse_exited, card.focus_exited]:
				off.connect(_strip.set_leaving.bind(&""))
		if card.is_weapon():
			continue
		var again := _swap_button("TROCADA" if run.rerolled[i] else "%s   TROCAR" % ["Q", "W", "E"][i], _reroll.bind(i))
		again.disabled = run.rerolled[i]
		again.position = card.rest + Vector2(0, ChoiceCard.SIZE.y + 3.0)
		table.row.add_child(again)
		again.set_deferred(&"size", Vector2(ChoiceCard.SIZE.x, 15))
	box.add_child(table)
	box.add_child(_strip)
	if not run.taken.is_empty():
		box.add_child(_taken_row(table.custom_minimum_size.x))
	box.add_child(_label(_cards_help(), 8, Color(CREAM, 0.55)))


## As melhorias que você já tem: símbolo e nome; quando são muitas, só o símbolo (o nome no mouse).
func _taken_row(wide: float) -> Control:
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.custom_minimum_size = Vector2(wide, 0)
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 1)
	for id: StringName in run.taken:
		var data := UpgradeCatalog.find(id)
		var ink: Color = UpgradeCatalog.TIER_COLORS[data.tier]
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 2)
		chip.tooltip_text = "%s: %s" % [data.name, data.desc]
		chip.add_child(UpgradeIcon.make(id, ink, 14.0))
		if run.taken.size() <= NAMED_CHIPS:
			var text := _label(data.name, 8, ink.lerp(CREAM, 0.4))
			text.add_theme_constant_override("outline_size", 0)
			chip.add_child(text)
		flow.add_child(chip)
	return flow


## Textos que o PvP troca (ADR-77).
func _cards_title() -> String:
	var title: String = HAND_TITLES.get(run.theme(), "ESCOLHA UMA CARTA")
	return title if run.hands_total < 2 else "%s   (%d DE %d)" % [title, run.hands_total - run.hands.size() + 1, run.hands_total]


func _cards_help() -> String:
	if run.choosing_heavy():
		return "1 a %d ou toque escolhem   •   setas ou roda: as outras   •   arraste a arma para girar   •   ela fica com você até o fim" % run.cards.size()
	return "1, 2, 3 ou toque escolhem   •   Q, W, E trocam (uma vez cada)   •   arraste a arma para girar"


func _cards_note() -> String:
	return "Piloto %d/%d   •   Moto %d/%d   (já com a cura entre lutas)" % [
		roundi(run.rider), roundi(run.stats.max_rider), roundi(run.machine), roundi(run.stats.max_machine)]


func _card(i: int, data: Dictionary) -> ChoiceCard:
	var card := ChoiceCard.make(i, data, run)
	card.pressed.connect(func() -> void:
		if not card.was_drag():
			_pick(i))
	return card


func _swap_button(text: String, action: Callable) -> Button:
	var b := _button(text, action)
	b.custom_minimum_size = Vector2.ZERO
	b.add_theme_font_size_override("font_size", 8)
	for state: Array in [["normal", 0.06], ["hover", 0.22], ["pressed", 0.34], ["disabled", 0.0]]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(CREAM, state[1])
		style.skew = Vector2(0.3, 0.0)
		style.set_content_margin_all(0.0)
		b.add_theme_stylebox_override(state[0], style)
	b.add_theme_color_override("font_color", Color(CREAM, 0.85))
	b.add_theme_color_override("font_disabled_color", Color(CREAM, 0.3))
	return b


func _reroll(i: int) -> void:
	if _choosing and run.reroll(i):
		cards_changed.emit()
		show_cards()


func show_defeat() -> void:
	var box := _open_panel("VOCÊ CAIU", "Luta %d de %d  •  %s" % [run.level + 1, CampaignRun.LEVEL_COUNT, run.level_data().name], RED)
	box.add_child(_label("Dano causado na corrida: %d" % roundi(run.dealt), 12, INK))
	_end_buttons(box)


func show_victory() -> void:
	var box := _open_panel("CAMPEÃO DO UNIVERSO TORCIDO", "As %d lutas vencidas" % CampaignRun.LEVEL_COUNT, GOLD)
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
	if run.hands.is_empty():
		continue_pressed.emit()
	else:
		run.deal()
		cards_changed.emit()
		show_cards()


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
