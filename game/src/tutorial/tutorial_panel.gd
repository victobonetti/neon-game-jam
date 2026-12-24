class_name TutorialPanel
extends Control
## O cartão da lição (ADR-114): o que fazer, com a tecla do aparelho que está na mão, quanto falta e por quê.
## N (ou SELECT) pula, B volta um passo; no celular há botões.

signal skipped(by: int)
signal again
signal leave

const CREAM := TitleLogo.CREAM
const RED := TitleFrame.RED
const INK := TitleFrame.PANEL
const GOLD := Color(1.0, 0.82, 0.32)
const GREEN := Color(0.45, 1.0, 0.6)
const WIDTH := 330.0
const TOP := 34.0
const CHEERS := ["BOA!", "ISSO!", "É ASSIM!", "PEGOU O JEITO!"]
## A mira não é uma ação só: um nome por aparelho (mouse preso, teclado, controle).
const SKIP_KEYS := [KEY_N, KEY_HOME, KEY_PAGEDOWN]  ## a primeira que não for comando do jogo (ADR-133)
const BACK_KEYS := [KEY_B, KEY_END, KEY_PAGEUP]
const AIM := ["com o mouse", "com {aim_up}", "com o analógico direito"]
const PAD_STICK := {&"steer_left": "o ANALÓGICO ESQUERDO", &"steer_right": "ele"}

const ControlHints := preload("res://src/ui/control_hints.gd")
enum Device { KEYBOARD, GAMEPAD, TOUCH }

var course: TutorialCourse
var device := Device.KEYBOARD
var note := ""  ## aviso passageiro (caiu no duelo, errou o portão)
var _note_left := 0.0
var _card: PanelContainer
var _title: Label
var _place: Label
var _body: RichTextLabel
var _why: Label
var _pips: Control
var _keys: Label
var _touch_row: HBoxContainer
var _cheers := 0
var _pop := 0.0
var _shown := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if MobileMode.active():
		device = Device.TOUCH
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, 0.86)
	box.border_color = RED
	box.border_width_left = 3
	box.set_content_margin_all(7.0)
	box.content_margin_left = 11.0
	_card.add_theme_stylebox_override("panel", box)
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.custom_minimum_size.x = WIDTH
	_card.offset_left = -WIDTH * 0.5
	_card.offset_top = TOP
	add_child(_card)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	_card.add_child(col)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_title = _label(13, CREAM)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_place = _label(9, Color(CREAM, 0.7))
	head.add_child(_place)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_font_size_override("normal_font_size", 11)
	_body.add_theme_color_override("default_color", Color.WHITE)
	col.add_child(_body)
	_pips = Control.new()
	_pips.custom_minimum_size.y = 9.0
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	col.add_child(_pips)
	_why = _label(9, Color(CREAM, 0.8))
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_why)
	_keys = _label(8, Color(CREAM, 0.55))
	col.add_child(_keys)
	_touch_row = HBoxContainer.new()
	_touch_row.add_theme_constant_override("separation", 8)
	col.add_child(_touch_row)
	for item: Array in [["VOLTAR", -1], ["PULAR", 1]]:
		var b := Button.new()
		b.text = item[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 10)
		b.pressed.connect(func() -> void: skipped.emit(item[1]))
		_touch_row.add_child(b)
	refresh()


func _label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func say(text: String, seconds: float = 2.5) -> void:
	note = text
	_note_left = seconds
	refresh()


func _input(event: InputEvent) -> void:
	var was := device
	if event is InputEventScreenTouch:
		device = Device.TOUCH
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		device = Device.GAMEPAD
	elif event is InputEventKey:
		device = Device.KEYBOARD
	if was != device:
		refresh()
	if course == null or course.over:
		return
	var by := 0
	if event is InputEventKey and event.pressed and not event.echo:
		by = {KeyBindings.first_free(SKIP_KEYS): 1, KeyBindings.first_free(BACK_KEYS): -1}.get((event as InputEventKey).physical_keycode, 0)
	elif event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_BACK:
		by = 1
	if by != 0:
		get_viewport().set_input_as_handled()
		skipped.emit(by)


func _process(delta: float) -> void:
	if course == null or course.over:
		return
	var dt := delta / maxf(Engine.time_scale, 0.05)
	if _note_left > 0.0:
		_note_left -= dt
		if _note_left <= 0.0:
			note = ""
	_pop = maxf(0.0, _pop - dt * 3.0)
	refresh()
	_pips.queue_redraw()


func cheer() -> void:
	_cheers += 1
	_pop = 1.0


## `{ação}` vira a tecla; o resto do texto fica como está.
static func spell(text: String, on: int, captured: bool = false) -> String:
	text = text.replace("{aim}", AIM[2 if on == Device.GAMEPAD else (0 if captured else 1)])
	var out := ""
	var rest := text
	while rest.contains("{"):
		out += rest.get_slice("{", 0)
		var action := StringName(rest.substr(rest.find("{") + 1, rest.find("}") - rest.find("{") - 1))
		rest = rest.substr(rest.find("}") + 1)
		if on == Device.GAMEPAD and PAD_STICK.has(action):
			out += PAD_STICK[action]
			continue
		var key := ControlHints.key_label(action, on == Device.GAMEPAD)
		key = {"↑": "SETA PARA CIMA", "R↑": "ANALÓGICO DIREITO"}.get(key, key)
		out += "[bgcolor=#ede0cc][color=#0b0b0d]%s[/color][/bgcolor]" % key
	return out + rest


func instruction() -> String:
	var s := course.step()
	if course.is_exam() and not course.told:
		return "[b]%s[/b]" % s.ask
	var line: String = s.touch if device == Device.TOUCH else (s.pad if device == Device.GAMEPAD and s.has("pad") else s.do)
	return spell(line, device, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)


func refresh() -> void:
	if course == null or _card == null:
		return
	var s := course.step()
	var place := course.place()
	var won := course.cheer > 0.0
	_title.text = CHEERS[_cheers % CHEERS.size()] if won else String(s.title)
	_title.add_theme_color_override("font_color", GREEN if won else CREAM)
	if course.is_exam():
		_place.text = "PERGUNTA %d de %d" % [place.x, place.y]
		if course.time_left < INF and not won:
			_place.text += "   %d s" % ceili(course.time_left)
	else:
		_place.text = "LIÇÃO %d de %d" % [place.x, place.y] if place.y > 1 else "SEM DICAS"
	_place.add_theme_color_override("font_color", RED.lightened(0.3) if course.time_left < 6.0 else Color(CREAM, 0.7))
	var body := instruction()
	if body != _shown:
		_shown = body
		_body.text = body
	var under: String = s.why
	if course.is_exam():
		under = "A resposta era esta. Faça agora; a pergunta volta no fim." if course.told else "Sem a tecla na tela: você já fez isso."
	if course.wants_tip():
		under = "DICA: " + String(s.tip)
	if note != "":
		under = note
	_why.text = under
	_why.visible = under != ""
	_why.add_theme_color_override("font_color", GOLD if note != "" or course.wants_tip() or course.told else Color(CREAM, 0.8))
	_touch_row.visible = device == Device.TOUCH
	_keys.visible = device != Device.TOUCH
	_keys.text = "SELECT  PULAR" if device == Device.GAMEPAD else "%s  PULAR      %s  VOLTAR      ESC  MENU" % [KeyBindings.code_name(KeyBindings.first_free(SKIP_KEYS)), KeyBindings.code_name(KeyBindings.first_free(BACK_KEYS))]
	var loose: bool = device == Device.KEYBOARD and s.has("foe") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	if loose:
		_keys.text = "CLIQUE NA TELA PARA MIRAR COM O MOUSE      " + _keys.text
	_keys.add_theme_color_override("font_color", GOLD if loose else Color(CREAM, 0.55))
	_card.reset_size()


## Quanto falta: uma casa por acerto, ou uma barra nas metas de tempo.
func _draw_pips() -> void:
	var goal := int(course.step().goal)
	var bar: bool = course.step().has("unit")
	var w := 60.0 if bar else 16.0
	for i in 1 if bar else goal:
		var r := Rect2(i * (w + 4.0), 3.0, w, 5.0)
		_pips.draw_rect(r, Color(CREAM, 0.22))
		var full := course.count / goal if bar else clampf(course.count - i, 0.0, 1.0)
		if full > 0.0:
			_pips.draw_rect(Rect2(r.position, Vector2(w * full, 5.0)), GREEN.lerp(Color.WHITE, _pop))


## Fim: o que ficou de fora e para onde ir.
func show_end() -> void:
	_card.visible = false
	var shade := ColorRect.new()
	shade.color = Color(INK, 0.8)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	center.add_child(col)
	for line: Array in [["PRONTO PARA A JUSTA", 26, CREAM], [("Você passou nas %d lições, na prova e no duelo." % TutorialCourse.LESSONS.size()) if course.jumped == 0
			else "Você pulou %d. Dá para refazer quando quiser." % course.jumped, 12, Color.WHITE],
			["No SANDBOX estão as outras armas: bastão, machado, escopeta, metralhadora e nuke.\nNo ROGUELIKE você ganha armas e melhorias a cada luta.", 10, Color(CREAM, 0.8)]]:
		var l := _label(line[1], line[2])
		l.text = line[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	for item: Array in [["VOLTAR AO MENU", leave], ["FAZER DE NOVO", again]]:
		var b := Button.new()
		b.text = item[0]
		b.pressed.connect(func() -> void: (item[1] as Signal).emit())
		row.add_child(b)
		if item[1] == leave:
			b.grab_focus.call_deferred()
