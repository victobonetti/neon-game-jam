extends Control
## Telas do roguelike por cima da luta (ADR-45, ADR-64): abertura da luta, avisos dos chefes, escolha
## de melhoria depois da vitória, derrota e vitória final. Mouse ou teclas 1/2/3 e Enter.

signal continue_pressed
signal restart_pressed
signal menu_pressed

const RED := Color(1.0, 0.34, 0.24)
const CYAN := Color(0.31, 1.0, 0.88)
const GOLD := Color(1.0, 0.82, 0.32)
const INK := Color(0.95, 0.93, 0.88)
const INTRO_TIME := 3.2
const BANNER_TIME := 2.2

var run: CampaignRun
var _intro_t := -1.0
var _banner_t := -1.0
var _banner := ["", ""]
var _panel: Control
var _choices: Array[Dictionary] = []
## Coldres cheios (ADR-54): o que dá para largar; vazio = recusar a arma nova.
var _arsenal: Array[StringName] = []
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
	if not _arsenal.is_empty() and key >= KEY_1 and key < KEY_1 + _arsenal.size():
		get_viewport().set_input_as_handled()
		_pick_arsenal(_arsenal[key - KEY_1])
		return
	if not _choices.is_empty() and key >= KEY_1 and key < KEY_1 + _choices.size():
		get_viewport().set_input_as_handled()  # antes: escolher troca de cena e tira este nó da árvore
		_pick(_choices[key - KEY_1])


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

func show_upgrades(choices: Array[Dictionary]) -> void:
	_choices = choices
	var box := _open_panel("VITÓRIA", "Escolha uma melhoria  (1, 2, 3)", GOLD)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for i in choices.size():
		var u: Dictionary = choices[i]
		var card := Button.new()
		card.custom_minimum_size = Vector2(150, 74)
		card.text = "%d  %s\n%s%s" % [i + 1, u.name, u.desc, "\n— RARA —" if u.rare else ""]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.focus_mode = Control.FOCUS_NONE
		card.add_theme_font_size_override("font_size", 10)
		if u.rare:
			card.add_theme_color_override("font_color", GOLD)
		card.pressed.connect(_pick.bind(u))
		row.add_child(card)
	if run.last_reward != &"":
		box.add_child(_label("NOVA ARMA: %s   •   R, roda do mouse ou 1 a 4 trocam a arma" % WeaponCatalog.name_of(run.last_reward), 12, RED))
	box.add_child(_label("Piloto %d/%d   •   Moto %d/%d   (já com a cura entre lutas)" % [
		roundi(run.rider), roundi(run.stats.max_rider), roundi(run.machine), roundi(run.stats.max_machine)], 10, CYAN))


## Coldres cheios (ADR-54): a arma ganha só entra se outra sair. Uma carta por arma que dá para
## largar e uma para recusar a nova. Depois segue para as melhorias.
func show_arsenal() -> void:
	var fresh := run.pending_weapon
	# Só a arma do mesmo coldre disputa a vaga (ADR-72).
	var slot := WeaponCatalog.slot_of(fresh)
	_arsenal = [run.rival_of(fresh), &""] as Array[StringName]
	var box := _open_panel("COLDRE %s OCUPADO" % WeaponCatalog.category_name(slot), "Nova arma: %s. Qual fica?  (1, 2)" % WeaponCatalog.name_of(fresh), GOLD)
	box.add_child(_label(WeaponCatalog.desc_of(fresh), 10, WeaponCatalog.color_of(fresh)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for i in _arsenal.size():
		var id: StringName = _arsenal[i]
		var card := Button.new()
		card.custom_minimum_size = Vector2(150, 74)
		if id == &"":
			card.text = "%d  RECUSAR\nFica com o que tem.\n%s fica para trás." % [i + 1, WeaponCatalog.name_of(fresh)]
		else:
			card.text = "%d  LARGAR %s\n%s" % [i + 1, WeaponCatalog.name_of(id), WeaponCatalog.desc_of(id)]
			card.add_theme_color_override("font_color", WeaponCatalog.color_of(id))
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.focus_mode = Control.FOCUS_NONE
		card.add_theme_font_size_override("font_size", 10)
		card.pressed.connect(_pick_arsenal.bind(id))
		row.add_child(card)
	box.add_child(_label("Um coldre por tipo: FÍSICA, LEVE e PESADA. A lança fica sempre com você.", 10, CYAN))


func _pick_arsenal(drop: StringName) -> void:
	if _arsenal.is_empty():
		return
	_arsenal = []
	run.keep_weapon(drop)
	show_upgrades(run.offer())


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


func _pick(u: Dictionary) -> void:
	if _choices.is_empty():
		return
	_choices = []
	run.apply(u.id)
	continue_pressed.emit()


func _open_panel(title: String, subtitle: String, color: Color) -> VBoxContainer:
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
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)
	box.add_child(_label(title, 28, color))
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
