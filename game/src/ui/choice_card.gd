class_name ChoiceCard
extends Button
## Uma carta da escolha entre lutas (ADR-101): em cima a arma em 3D (arraste para girar) ou o símbolo
## da melhoria; embaixo nome, efeito e números. Nas armas, dano, ritmo e alcance viram barras, com um
## risco creme onde está a arma que ela substitui.

const CREAM := TitleLogo.CREAM
const SIZE := Vector2(196, 206)
const ART := 82.0  ## altura do palco; as melhorias com pouco texto ganham mais
const ART_TALL := 126.0
const CUT := 12.0  ## canto cortado
const PAD := 9.0
const GOOD := Color(0.45, 1.0, 0.6)
const BAD := Color(1.0, 0.42, 0.32)
const DRAG_MIN := 6.0  ## px: menos que isto é clique
const ENTER_TIME := 0.32

var data: Dictionary
var run: CampaignRun
var index := 0
var color := Color.WHITE
var weapon: StringName  ## a arma do palco; vazia nas melhorias gerais
var showcase: WeaponShowcase
var rest := Vector2.ZERO  ## lugar na mesa
var art := ART
var best := false  ## a recomendada da classe: borda na cor dela, acesa (ADR-140)
var _changes: Array[Dictionary] = []  ## antes → depois da melhoria
var _lit := 0.0
var _enter := 0.0
var _delay := 0.0
var _dragged := 0.0
var _turning := false
var _last_usec := 0


static func make(i: int, p_data: Dictionary, p_run: CampaignRun) -> ChoiceCard:
	var card := ChoiceCard.new()
	card.index = i
	card.data = p_data
	card.run = p_run
	card._setup()
	return card


## Entra de baixo depois de `delay` s.
func enter(delay: float) -> void:
	_delay = delay
	_enter = ENTER_TIME
	modulate.a = 0.0


## O arrasto que girou a arma não escolhe a carta.
func was_drag() -> bool:
	return _dragged > DRAG_MIN


func is_weapon() -> bool:
	return data.has("weapon_id")


func _frame() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	pivot_offset = SIZE * 0.5
	focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_last_usec = Time.get_ticks_usec()


func _stage() -> void:
	showcase.position = Vector2(2, 12)
	showcase.size = Vector2(SIZE.x - 4, art - 14)
	add_child(showcase)


func _setup() -> void:
	_frame()
	weapon = data.weapon_id if is_weapon() else data.get("weapon", &"")
	color = WeaponCatalog.color_of(weapon) if is_weapon() else UpgradeCatalog.TIER_COLORS[data.tier]
	if not is_weapon():
		if weapon != &"":
			var rules := run.card_rules()
			_changes = WeaponStats.compare(weapon, WeaponStats.rules_for(rules, weapon, run.weapon_mods(weapon)),
					WeaponStats.rules_for(rules, weapon, run.weapon_mods(weapon, data)))
		art = clampf(SIZE.y - 66.0 - 12.0 * _changes.size(), ART, ART_TALL)
	if weapon != &"":
		showcase = WeaponShowcase.make(weapon)
		showcase.parts = run.drone_parts(data)
		showcase.flash_kind = run.flash_kind(data)
		showcase.wait = index + 1
		_stage()
	if not is_weapon():
		var side := 34.0 if weapon != &"" else 84.0
		var icon := UpgradeIcon.make(data.id, color, side)
		icon.position = Vector2(SIZE.x - side - 6.0, art - side - 2.0) if weapon != &"" else Vector2((SIZE.x - side) * 0.5, 28)
		add_child(icon)
	if is_weapon():
		var hard := Level.new()
		hard.level = WeaponCatalog.level_of(weapon)
		hard.position = Vector2(SIZE.x - Level.WIDE - 6.0, 18)
		add_child(hard)
	best = is_weapon() and SkillCatalog.recommends(run.skill, weapon)
	if best:
		_tag_best()
	if data.get("alter", false):
		tag("ALTERAÇÃO: GANHA E PERDE", color, TitleFrame.PANEL)
	var body := _body()
	_text(body, WeaponCatalog.name_of(weapon) if is_weapon() else str(data.name), 13, CREAM)
	if is_weapon():
		_weapon_body(body)
	else:
		_upgrade_body(body)


func _body() -> VBoxContainer:
	var body := VBoxContainer.new()
	body.name = "Body"
	body.position = Vector2(PAD, art + 3.0)
	body.size = Vector2(SIZE.x - PAD * 2.0, SIZE.y - art - 8.0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 2)
	add_child(body)
	return body


func _tag_best() -> void:
	tag("RECOMENDADA PARA %s" % SkillCatalog.DATA[run.skill].short, SkillCatalog.color_of(run.skill), TitleFrame.PANEL)


## Etiqueta sobre o palco, encostada no nome da arma.
func tag(text: String, fill: Color, ink: Color) -> void:
	var l := MenuPage.label(text, 8, ink)
	var plate := StyleBoxFlat.new()
	plate.bg_color = fill
	plate.content_margin_left = PAD
	plate.content_margin_right = 6.0
	l.add_theme_stylebox_override("normal", plate)
	l.position = Vector2(0, art - 12.0)
	add_child(l)


func _weapon_body(body: VBoxContainer) -> void:
	_text(body, WeaponCatalog.desc_of(weapon), 8, Color(CREAM, 0.72))
	var rules := run.card_rules()
	var lines := WeaponStats.lines(weapon, WeaponStats.rules_for(rules, weapon, run.weapon_mods(weapon)))
	var old := run.weapon_in(WeaponCatalog.slot_of(weapon))
	var before := {}
	if old != &"":
		for line in WeaponStats.lines(old, WeaponStats.rules_for(rules, old, run.weapon_mods(old))):
			var g := WeaponStats.gauge(line)
			if not g.is_empty() and not before.has(g.axis):
				before[g.axis] = g.part
	var rest_lines: Array[Dictionary] = []
	var drawn := {}
	for line in lines:
		var g := WeaponStats.gauge(line)
		if g.is_empty() or drawn.has(g.axis):
			rest_lines.append(line)
			continue
		drawn[g.axis] = true
		var bar := Row.new()
		bar.label = line.label
		bar.value = line.text
		bar.part = g.part
		bar.mark = before.get(g.axis, -1.0)
		bar.ink = color
		body.add_child(bar)
	# Os outros números, dois por linha quando cabem.
	var font := ThemeDB.fallback_font
	var wide := SIZE.x - PAD * 2.0
	var width_of := func(l: Dictionary) -> float: return font.get_string_size("%s  %s" % [l.label, l.text], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	while not rest_lines.is_empty():
		var first: Dictionary = rest_lines.pop_front()
		var pair := HBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation", 10)
		body.add_child(pair)
		_plain(pair, first)
		if width_of.call(first) > (wide - 10.0) * 0.5:
			continue
		for k in rest_lines.size():
			if width_of.call(rest_lines[k]) <= (wide - 10.0) * 0.5:
				_plain(pair, rest_lines.pop_at(k))
				break


func _plain(parent: Control, line: Dictionary) -> void:
	var r := Row.new()
	r.label = line.label
	r.value = line.text
	r.ink = color
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(r)


func _upgrade_body(body: VBoxContainer) -> void:
	_text(body, data.desc, 10, Color(CREAM, 0.85))
	for line in _changes:
		var r := Row.new()
		r.label = line.label
		r.before = line.before
		r.value = line.after
		r.ink = GOOD if line.better else BAD
		body.add_child(r)


static func _text(parent: Control, text: String, px: int, ink: Color) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(SIZE.x - PAD * 2.0, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", ink)
	l.add_theme_constant_override("line_spacing", -2)
	parent.add_child(l)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		_dragged = 0.0
		_turning = showcase != null and click.position.y < art
	elif click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_turning = false
	elif event is InputEventMouseMotion and _turning:
		var by := (event as InputEventMouseMotion).relative
		_dragged += by.length()
		showcase.turn(by)
	elif event is InputEventKey or event is InputEventJoypadButton:
		_dragged = 0.0


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_usec) / 1e6, 0.0, 0.05)
	_last_usec = now
	var want := 1.0 if is_hovered() or has_focus() else 0.0
	if _delay > 0.0:
		_delay -= dt
		return
	if _enter > 0.0:
		_enter = maxf(0.0, _enter - dt)
		modulate.a = 1.0 - _enter / ENTER_TIME
	if _lit != want:
		_lit = move_toward(_lit, want, dt * 9.0)
		queue_redraw()
	if int(data.get("tier", 0)) == UpgradeCatalog.PRISMATIC and not is_weapon():
		queue_redraw()  # a borda corre as cores
	if best:
		queue_redraw()  # a borda pulsa
	var k := _enter / ENTER_TIME
	position = rest + Vector2(0, 46.0 * k * k - 4.0 * _lit)


## O cabeçalho: tipo da carta à esquerda; à direita, texto e cor.
func _heads() -> Array:
	if not is_weapon():
		return [UpgradeCatalog.TIER_NAMES[data.tier], UpgradeCatalog.scope_name(data), Color(CREAM, 0.8)]
	var heavy := WeaponCatalog.slot_of(weapon) == WeaponCatalog.HEAVY
	return ["ARMA %s" % WeaponCatalog.category_name(WeaponCatalog.slot_of(weapon)), Armor.text(weapon), BAD if heavy else GOOD]  # o que ela faz com o dano que chega (ADR-109)


func _draw() -> void:
	var s := SIZE
	var shape := PackedVector2Array([Vector2(CUT, 0), Vector2(s.x, 0), Vector2(s.x, s.y - CUT), Vector2(s.x - CUT, s.y), Vector2(0, s.y), Vector2(0, CUT)])
	draw_colored_polygon(shape, TitleFrame.PANEL.lerp(color, 0.045 + 0.05 * _lit))
	# Palco: clarão na cor da carta, com os riscos da tela de início atrás.
	var glow := color.lerp(TitleFrame.PANEL, 0.62 - 0.14 * _lit)
	var deep := TitleFrame.PANEL.lerp(color, 0.1)
	draw_polygon(PackedVector2Array([Vector2(CUT, 0), Vector2(s.x, 0), Vector2(s.x, art), Vector2(0, art), Vector2(0, CUT)]), PackedColorArray([deep, deep, glow, glow, deep]))
	for k in 4:
		var x := s.x * 0.42 + k * 26.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + 34, 0), Vector2(x + 43, 0), Vector2(x + 9, art), Vector2(x, art)]), Color(TitleFrame.PANEL, 0.28))
	draw_line(Vector2(0, art), Vector2(s.x, art), color, 1.0)
	# Cabeçalho: tecla e tipo da carta.
	var font := ThemeDB.fallback_font
	draw_colored_polygon(PackedVector2Array([Vector2(CUT, 0), Vector2(30, 0), Vector2(23, 16), Vector2(0, 16), Vector2(0, CUT)]), color)
	draw_string(font, Vector2(9, 13), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TitleFrame.PANEL)
	var heads := _heads()
	draw_string(font, Vector2(33, 11), heads[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, color.lerp(Color.WHITE, 0.25))
	if heads[1] != "":
		draw_string(font, Vector2(s.x - 124, 11), heads[1], HORIZONTAL_ALIGNMENT_RIGHT, 118, 8, heads[2])
	var edge := shape.duplicate()
	edge.append(shape[0])
	var wide := 1.0 + 1.2 * _lit
	if best:
		var own := SkillCatalog.color_of(run.skill)
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 380.0)
		draw_polyline(edge, Color(own, 0.12 + 0.16 * beat), 9.0, true)
		draw_polyline(edge, own, 2.4 + 0.8 * _lit, true)
		return
	if not is_weapon() and int(data.get("tier", 0)) == UpgradeCatalog.PRISMATIC:
		var colors := PackedColorArray()
		for k in edge.size():
			colors.append(Color.from_hsv(fposmod(k / 6.0 + Time.get_ticks_msec() / 4000.0, 1.0), 0.5, 1.0))
		draw_polyline_colors(edge, colors, wide + 0.6, true)
	else:
		draw_polyline(edge, Color(color, 0.6 + 0.4 * _lit), wide, true)


## Dificuldade da arma (ADR-174): a palavra e três traços inclinados, no alto do palco.
class Level extends Control:
	const WIDE := 82.0
	const INKS: Array[Color] = [MenuPage.GOOD, MenuPage.GOLD, MenuPage.ALERT]
	var level := 1

	func _init() -> void:
		size = Vector2(WIDE, 12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ink := INKS[level - 1]
		draw_colored_polygon(PackedVector2Array([Vector2(4, 0), Vector2(WIDE, 0), Vector2(WIDE, 12), Vector2(0, 12)]), Color(TitleFrame.PANEL, 0.72))
		draw_string(ThemeDB.fallback_font, Vector2(8, 9), WeaponCatalog.LEVELS[level - 1], HORIZONTAL_ALIGNMENT_RIGHT, 36, 8, ink)
		for i in 3:
			var x := 49.0 + i * 10.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 2, 3), Vector2(x + 9, 3), Vector2(x + 7, 9), Vector2(x, 9)]), ink if i < level else Color(CREAM, 0.2))


## Rótulo, barra ou "antes ▸ depois", e o número à direita.
class Row extends Control:
	var label := ""
	var value := ""
	var before := ""
	var part := -1.0  ## 0 a 1: barra; negativo = sem barra
	var mark := -1.0  ## onde está a arma atual
	var ink := Color.WHITE

	func _init() -> void:
		custom_minimum_size = Vector2(0, 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(0, 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(CREAM, 0.6))
		var bright := ink.lerp(Color.WHITE, 0.35)
		var w := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(font, Vector2(size.x - w, 8), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, bright)
		if before != "":
			var x := size.x - w - 12.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 3, 2.5), Vector2(x + 8, 5.5), Vector2(x + 3, 8.5)]), ink)
			var bw := font.get_string_size(before, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(font, Vector2(x - bw, 8), before, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(CREAM, 0.55))
		if part < 0.0:
			return
		var a := 56.0
		var b := size.x - 62.0
		var lean := 2.0
		var bar := func(x0: float, x1: float, c: Color) -> void:
			draw_colored_polygon(PackedVector2Array([Vector2(x0 + lean, 3), Vector2(x1 + lean, 3), Vector2(x1, 8), Vector2(x0, 8)]), c)
		bar.call(a, b, Color(CREAM, 0.12))
		bar.call(a, lerpf(a, b, clampf(part, 0.04, 1.0)), ink)
		if mark >= 0.0:
			var x := lerpf(a, b, mark)
			draw_line(Vector2(x + lean, 1), Vector2(x, 10), CREAM, 1.5)
