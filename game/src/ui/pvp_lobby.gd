extends Control
## Entrada do jogo online (ADR-77 a ADR-79): nome, modo e jogar. Partida rápida junta quem estiver
## procurando; sala fechada tem código e link. Um link com `?sala=ABCD` já entra na sala do amigo.

const CYAN := Color(0.31, 1.0, 0.88)
const GOLD := Color(1.0, 0.82, 0.32)
const RED := Color(1.0, 0.34, 0.24)
const INK := Color(0.95, 0.93, 0.88)
const MESSAGES := {
	"sem_servidor": "Esta versão do jogo não tem servidor.",
	"conexao": "Não deu para falar com o servidor. Tente de novo em um minuto.",
	"caiu": "A conexão caiu e a partida acabou.",
	"sala": "Sala não encontrada, cheia ou já em jogo.",
	"versao": "O jogo foi atualizado. Recarregue a página.",
	"fechou": "A sala fechou por falta de movimento.",
	"volta": "",
}

static var link_used := false  ## o convite do link só vale na primeira vez

var client: PvpClient
var _nick: LineEdit
var _code: LineEdit
var _status: Label
var _menu: Control
var _wait: Control
var _wait_title: Label
var _wait_text: Label
var _wait_note: Label
var _rounds: Control
var _panel: RoomRules
var _panel_code := ""  ## sala que o painel mostra: o dono só recebe as regras uma vez, o resto é dele
var _title: Label
var _back_row: Control
var _copy: Button
var _start: Button
var _skill: Button
var _mode := PvpMatch.DUEL
var _mode_buttons := {}
var _mode_text: Label
var _best_buttons: Array[Button] = []
var _since := 0.0
var _starts := -1.0  ## s até a partida rápida começar


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	client = PvpClient.get_client(get_tree())
	if client.url == "":
		client.url = PvpClient.default_url()
	client.changed.connect(_refresh)
	client.failed.connect(_on_failed)
	_build()
	_refresh()
	var room := PvpWire.clean_code(PvpClient.web_param("sala"))
	if room != "" and not link_used:
		link_used = true
		_code.text = room
		_ask({"m": "join", "code": room})
	else:
		client.resume()


func _process(delta: float) -> void:
	if not Sfx.warm_next():
		MatchLoader.warm_next()
	if client.state == PvpClient.State.CONNECTING:
		_since += delta
		_wait_text.text = "Falando com o servidor..." if _since < 5.0 else "Acordando o servidor: pode levar até um minuto (%d s)" % int(_since)
	else:
		_since = 0.0
	if client.state == PvpClient.State.ROOM and _starts >= 0.0:
		_starts = maxf(0.0, _starts - delta)
		_wait_note.text = "Começa em %d s, ou assim que a sala encher." % ceili(_starts)


func _build() -> void:
	var back := ColorRect.new()
	back.color = Color(0.039, 0.047, 0.106)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)
	_title = _label("ONLINE", 32, RED)
	box.add_child(_title)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 9)
	box.add_child(_menu)
	var name_row := _row(_menu)
	name_row.add_child(_label("SEU NOME", 11, INK))
	_nick = _edit("PILOTO", 150, PvpWire.NICK_MAX)
	_nick.text = str(PvpClient.load_pref("nick", ""))
	name_row.add_child(_nick)
	var mode_row := _row(_menu)
	for id: StringName in PvpMatch.MODES:
		var b := _button(PvpMatch.MODES[id].name, 124, _set_mode.bind(id))
		b.toggle_mode = true
		b.custom_minimum_size.y = 34
		_mode_buttons[id] = b
		mode_row.add_child(b)
	_mode_text = _label("", 11, CYAN)
	_menu.add_child(_mode_text)
	var saved := StringName(str(PvpClient.load_pref("mode", "")))
	_set_mode(saved if PvpMatch.MODES.has(saved) else PvpMatch.DUEL)
	var play_row := _row(_menu)
	play_row.add_child(_button("JOGAR AGORA", 190, func() -> void: _ask({"m": "quick", "mode": str(_mode)})))
	play_row.add_child(_button("SALA COM AMIGOS", 190, func() -> void: _ask({"m": "create", "mode": str(_mode), "best_of": 5, "rules": RoomRules.saved()})))
	var join_row := _row(_menu)
	join_row.add_child(_label("TEM UM CÓDIGO?", 11, INK))
	_code = _edit("ABCD", 70, PvpWire.CODE_SIZE)
	_code.text_submitted.connect(func(_t: String) -> void: _join())
	join_row.add_child(_code)
	join_row.add_child(_button("ENTRAR", 80, _join))

	_wait = VBoxContainer.new()
	_wait.add_theme_constant_override("separation", 6)
	box.add_child(_wait)
	_wait_title = _label("", 34, GOLD)
	_wait.add_child(_wait_title)
	_wait_text = _label("", 12, INK)
	_wait.add_child(_wait_text)
	_rounds = _row(_wait)
	_rounds.add_child(_label("ROUNDS", 10, INK))
	for n in PvpMatch.BEST_OF:
		var b := _button(str(n), 28, func() -> void: client.send({"m": "config", "best_of": n}))
		b.toggle_mode = true
		_best_buttons.append(b)
		_rounds.add_child(b)
	_panel = RoomRules.new()
	_panel.changed.connect(func(rules: Dictionary) -> void:
		PvpClient.save_pref("rules", JSON.stringify(rules))
		client.send({"m": "config", "rules": rules}))
	_wait.add_child(_panel)
	_wait_note = _label("", 11, CYAN)
	_wait.add_child(_wait_note)
	var wait_row := _row(_wait)
	_start = _button("COMEÇAR", 110, func() -> void: client.send({"m": "start"}))
	wait_row.add_child(_start)
	_copy = _button("COPIAR CONVITE", 130, _copy_link)
	wait_row.add_child(_copy)
	_skill = _button("", 150, func() -> void:
		SkillSelect.open(self, func() -> void:
			client.send({"m": "skill", "skill": str(SkillCatalog.chosen)})
			_refresh()))
	wait_row.add_child(_skill)
	wait_row.add_child(_button("CANCELAR", 100, func() -> void: client.leave()))

	_status = _label("", 11, RED)
	box.add_child(_status)
	_back_row = _row(box)
	_back_row.add_child(_button("VOLTAR AO MENU", 130, _back))


func _refresh() -> void:
	var s := client.state
	var in_room := s == PvpClient.State.ROOM and not client.room.is_empty()
	var waiting := s == PvpClient.State.CONNECTING or in_room
	_menu.visible = not waiting
	_wait.visible = waiting
	_start.visible = false
	_rounds.visible = false
	_panel.visible = false
	_title.visible = true
	_back_row.visible = true
	_wait_title.add_theme_font_size_override("font_size", 34)
	if not in_room:
		_panel_code = ""
	_copy.visible = in_room
	_skill.visible = in_room
	_skill.text = "SKILL: %s" % SkillCatalog.DATA[SkillCatalog.chosen].short
	_copy.text = "COPIAR CONVITE"
	_wait_note.text = ""
	_starts = -1.0
	if waiting:
		_status.text = ""
	if s == PvpClient.State.CONNECTING:
		_wait_title.text = "CONECTANDO"
	if not in_room:
		return
	var room := client.room
	var names: Array = room.players
	var public := bool(room.public)
	_wait_title.text = "%s: PROCURANDO" % PvpMatch.MODES[client.mode].name if public else "%s  %s" % [PvpMatch.MODES[client.mode].name, client.code]
	_wait_text.text = "Na sala (%d de %d): %s" % [names.size(), int(room.most), ", ".join(names)]
	_starts = float(room.starts)
	if not public:
		var enough := names.size() >= int(room.least)
		var by_hand := int(room.most) > 2 or bool(room.get("by_hand", false))
		_start.visible = bool(room.host) and by_hand
		_start.disabled = not enough
		_light(_start, enough)
		_skill.visible = client.skills_on()
		var custom := room.has("rules")  # o servidor já conhece as regras da sala (ADR-104)
		_rounds.visible = bool(room.host) and client.mode != PvpMatch.HUNT and not custom
		if custom:
			_panel.visible = true
			_title.visible = false
			_back_row.visible = false
			_wait_title.add_theme_font_size_override("font_size", 20)
			if not bool(room.host) or _panel_code != client.code:
				_panel_code = client.code
				_panel.show_rules(client.rules, client.mode, bool(room.host))
		for i in _best_buttons.size():
			_best_buttons[i].set_pressed_no_signal(PvpMatch.BEST_OF[i] == client.best_of)
			_light(_best_buttons[i], PvpMatch.BEST_OF[i] == client.best_of)
		if not by_hand:
			_wait_note.text = "Mande o convite: começa quando o rival entrar."
		elif bool(room.host):
			_wait_note.text = ("Os mapas acesos entram no sorteio. Comece quando todos chegarem." if custom else "Comece quando todos chegarem.") if enough else "Mande o convite. Os mapas acesos entram no sorteio." if custom else "Mande o convite: precisa de mais gente para começar."
		else:
			_wait_note.text = "Esperando %s começar." % names[0]
	elif names.size() < 2:
		_wait_note.text = "Esperando mais gente. O convite também funciona."


func _on_failed(why: String) -> void:
	_status.text = MESSAGES.get(why, why)


## O escolhido fica dourado: o apertado do tema quase não aparece no fundo escuro.
func _light(b: Button, on: bool) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		if not on:
			b.remove_theme_stylebox_override(state)
			continue
		var style := StyleBoxFlat.new()
		style.bg_color = GOLD
		b.add_theme_stylebox_override(state, style)
	for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		if on:
			b.add_theme_color_override(color, Color(0.08, 0.06, 0.02))
		else:
			b.remove_theme_color_override(color)


func _set_mode(id: StringName) -> void:
	_mode = id
	_mode_text.text = PvpMatch.MODES[id].desc
	for key: StringName in _mode_buttons:
		(_mode_buttons[key] as Button).set_pressed_no_signal(key == id)
		_light(_mode_buttons[key], key == id)
	PvpClient.save_pref("mode", str(id))


func _join() -> void:
	var code := PvpWire.clean_code(_code.text)
	if code.length() < PvpWire.CODE_SIZE:
		_status.text = "O código tem %d letras." % PvpWire.CODE_SIZE
		return
	_ask({"m": "join", "code": code})


func _ask(wish: Dictionary) -> void:
	_status.text = ""
	var nick := PvpWire.clean_nick(_nick.text)
	if nick != str(PvpClient.load_pref("nick", "")):
		PvpClient.save_pref("nick", nick)
	if nick != client.nick and client.state == PvpClient.State.MENU:
		client.disconnect_now()
	client.nick = nick
	# A skill da partida (ADR-97): escolhida antes de entrar; na espera ainda dá para trocar.
	SkillSelect.open(self, func() -> void:
		wish["skill"] = str(SkillCatalog.chosen)
		client.ask(wish))


func _copy_link() -> void:
	DisplayServer.clipboard_set(client.invite_link())
	_copy.text = "COPIADO!"


func _back() -> void:
	client.shut_down()
	get_tree().change_scene_to_file("res://src/boot/boot.tscn")


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _edit(hint: String, width: float, longest: int) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.custom_minimum_size = Vector2(width, 0)
	e.max_length = longest
	e.add_theme_font_size_override("font_size", 12)
	TouchTextField.attach(e)  # no celular (ADR-88)
	return e


func _button(text: String, width: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 26)
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(action)
	return b
