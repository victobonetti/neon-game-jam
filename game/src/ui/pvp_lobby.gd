extends Control
## Entrada do jogo online (ADR-77 a ADR-79): nome, modo e jogar. Partida rápida junta quem estiver
## procurando; sala fechada tem código e link. Um link com `?sala=ABCD` já entra na sala do amigo.

const GOLD := MenuPage.GOLD
const LEFT := 64.0  ## a coluna dos itens, a mesma da tela de início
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
var _back_drop: TitleBackdrop
var _logo: Control
var _say: Label  ## a linha de texto embaixo do título: modo, espera ou erro
var _error := ""
var _names := ""
var _nick: LineEdit
var _code: LineEdit
var _menu: Control
var _quick: Button
var _wait: Control
var _wait_title: Label
var _wait_skill: Button
var _wait_copy: Button
var _cancel: Button
var _page: MenuPage
var _seats: SeatRow
var _note: Label
var _rounds: Control
var _panel: RoomRules
var _panel_code := ""  ## sala que o painel mostra: o dono só recebe as regras uma vez, o resto é dele
var _copy: Button
var _start: Button
var _skill: Button
var _mode := PvpMatch.DUEL
var _mode_buttons := {}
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
		# Depois do foco adiado do menu: aberta antes, a escolha da classe perdia o foco e o Enter acionava o menu.
		_ask.call_deferred({"m": "join", "code": room})
	else:
		client.resume()


func _process(delta: float) -> void:
	if not Sfx.warm_next():
		MatchLoader.warm_next()
	if client.state == PvpClient.State.CONNECTING:
		_since += delta
		_tell("Falando com o servidor..." if _since < 5.0 else "Acordando o servidor: pode levar até um minuto (%d s)" % int(_since))
	else:
		_since = 0.0
	if client.state == PvpClient.State.ROOM and _starts >= 0.0:
		_starts = maxf(0.0, _starts - delta)
		_tell("%s\nComeça em %d s, ou assim que a sala encher." % [_names, ceili(_starts)])


## Três telas sobre o fundo da tela de início: o menu, a espera (painel estreito, itens grandes) e a
## sala com amigos (painel aberto, com as regras).
func _build() -> void:
	_back_drop = TitleBackdrop.new()
	add_child(_back_drop)
	var logo := TitleLogo.new()
	logo.text = "ONLINE"
	logo.position = Vector2(26, 22)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo = logo
	add_child(logo)
	_say = MenuPage.label("", 10, Color(TitleLogo.CREAM, 0.75))
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.position = Vector2(LEFT, 133)
	_say.add_theme_constant_override("line_spacing", -1)
	_say.size = Vector2(238, 30)
	add_child(_say)
	_build_menu()
	_build_wait()
	_build_room()
	add_child(GearButton.make(func() -> void:
		if not SettingsPanel.is_open(get_tree()):
			SettingsPanel.open(self)))


func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu)
	var tabs := _row(_menu)
	tabs.position = Vector2(LEFT, 105)
	tabs.add_theme_constant_override("separation", 4)
	for id: StringName in PvpMatch.MODES:
		var b := Button.new()
		b.text = PvpMatch.MODES[id].name
		b.custom_minimum_size = Vector2(76, 24)
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(_set_mode.bind(id))
		b.focus_entered.connect(func() -> void: _back_drop.frame.point(null))
		_mode_buttons[id] = b
		tabs.add_child(b)
	var saved := StringName(str(PvpClient.load_pref("mode", "")))
	_set_mode(saved if PvpMatch.MODES.has(saved) else PvpMatch.DUEL)
	var list := _items(_menu, 161.0)
	list.add_theme_constant_override("separation", 0)  # cinco itens até o campo do nome
	_quick = _item(list, "PARTIDA RÁPIDA", func() -> void: _ask({"m": "quick", "mode": str(_mode)}))
	_item(list, "SALA COM AMIGOS", func() -> void: _ask({"m": "create", "mode": str(_mode), "best_of": 5, "rules": RoomRules.saved()}))
	_item(list, "CONTRA BOTS", func() -> void: _ask({"m": "create", "mode": str(_mode), "best_of": 5, "rules": RoomRules.saved(), "bots": int(PvpMatch.MODES[_mode].max) - 1}))
	var join_row := _row(list)
	join_row.add_theme_constant_override("separation", 26)
	var enter := _item(join_row, "ENTRAR", _join)
	_code = _edit("CÓDIGO", 84, PvpWire.CODE_SIZE)
	_code.text_submitted.connect(func(_t: String) -> void: _join())
	_code.focus_entered.connect(func() -> void: _back_drop.frame.point(enter))
	join_row.add_child(_code)
	_item(list, "VOLTAR", _go_back)
	var name_row := _row(_menu)
	name_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	name_row.offset_left = LEFT
	name_row.offset_top = -56.0
	name_row.offset_bottom = -30.0
	var hint := MenuPage.label("SEU NOME", 10, Color(TitleLogo.CREAM, 0.7))
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(hint)
	_nick = _edit("PILOTO", 142, PvpWire.NICK_MAX)
	_nick.text = str(PvpClient.load_pref("nick", ""))
	_nick.focus_entered.connect(func() -> void: _back_drop.frame.point(null))
	name_row.add_child(_nick)
	_quick.grab_focus.call_deferred()


## Conectando ou procurando gente: o que se pode fazer enquanto isso.
func _build_wait() -> void:
	_wait = Control.new()
	_wait.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wait)
	_wait_title = MenuPage.label("", 17, TitleLogo.CREAM)
	_wait_title.position = Vector2(LEFT, 106)
	_wait.add_child(_wait_title)
	var list := _items(_wait, 196.0)
	_wait_skill = _item(list, "", _pick_skill)
	_wait_copy = _item(list, "COPIAR CONVITE", _copy_link)
	_cancel = _item(list, "CANCELAR", _go_back)


func _build_room() -> void:
	_page = MenuPage.new("", "", _go_back, TitleFrame.PANEL, true)
	add_child(_page)
	_page.back.text = "SAIR DA SALA"
	_seats = SeatRow.new()
	_seats.position = Vector2(MenuPage.ON_FRAME, 49)
	_seats.size = Vector2(MenuPage.WIDTH, 20)
	_seats.bots_wanted.connect(func(n: int) -> void: client.send({"m": "bots", "n": n}))
	_page.add_child(_seats)
	_rounds = _row(_page.body)
	var hint := MenuPage.label("ROUNDS", 10, Color(TitleLogo.CREAM, 0.7))
	hint.custom_minimum_size.x = 92.0
	_rounds.add_child(hint)
	for n in PvpMatch.BEST_OF:
		var b := MenuPage.button(str(n), 40, func() -> void: client.send({"m": "config", "best_of": n}))
		_best_buttons.append(b)
		_rounds.add_child(b)
	_panel = RoomRules.new()
	_panel.changed.connect(func(rules: Dictionary) -> void:
		PvpClient.save_pref("rules", JSON.stringify(rules))
		client.send({"m": "config", "rules": rules}))
	_page.body.add_child(_panel)
	_note = MenuPage.label("", 11, GOLD)
	_page.body.add_child(_note)
	_skill = MenuPage.button("", 150, _pick_skill)
	_page.foot.add_child(_skill)
	_copy = MenuPage.button("COPIAR CONVITE", 124, _copy_link)
	_page.foot.add_child(_copy)
	_start = MenuPage.button("COMEÇAR", 0, func() -> void: client.send({"m": "start"}))
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.foot.add_child(_start)


func _pick_skill() -> void:
	SkillSelect.open(self, func() -> void:
		var pick := SkillCatalog.wish()
		pick["m"] = "skill"
		client.send(pick)
		_refresh()).sample = _sample(client.mode)


## Os números das armas como valem neste modo.
func _sample(mode: StringName) -> PvpRun:
	var run := PvpRun.new()
	run.use_rules(PvpRules.defaults(), mode, 2)
	return run


func _items(parent: Control, y: float) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.position = Vector2(LEFT, y)
	list.add_theme_constant_override("separation", 3)
	parent.add_child(list)
	return list


## Um item como os da tela de início.
func _item(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back_drop.frame.dress(b)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## O mesmo botão, no mesmo lugar: sai da sala ou volta ao menu.
func _go_back() -> void:
	if client.state == PvpClient.State.CONNECTING or client.state == PvpClient.State.ROOM:
		client.leave()
	else:
		_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()


func _refresh() -> void:
	var s := client.state
	var in_room := s == PvpClient.State.ROOM and not client.room.is_empty()
	var public := in_room and bool(client.room.public)
	var private := in_room and not public
	var waiting := s == PvpClient.State.CONNECTING or public
	var was: Array[bool] = [_menu.visible, _wait.visible]
	_menu.visible = not waiting and not private
	_wait.visible = waiting
	_page.visible = private
	_logo.visible = not private
	_say.visible = not private
	_back_drop.widen(private)
	_wait_skill.visible = public
	_wait_copy.visible = public
	for b: Button in [_wait_copy, _copy]:
		b.text = "COPIAR CONVITE"
	_wait_skill.text = "TROCAR CLASSE E MOTO"
	_skill.text = "%s  •  %s" % [SkillCatalog.DATA[SkillCatalog.chosen].short, BikeCatalog.name_of(BikeCatalog.chosen)]
	_note.text = ""
	_starts = -1.0
	if not private:
		_panel_code = ""
	if _menu.visible:
		_tell(_error if _error != "" else str(PvpMatch.MODES[_mode].desc), _error != "")
		if not was[0]:
			_quick.grab_focus()
	else:
		_error = ""
	if _wait.visible and not was[1]:
		_cancel.grab_focus()
	if s == PvpClient.State.CONNECTING:
		_wait_title.text = "CONECTANDO"
	if public:
		_show_search()
	elif private:
		_show_room()


func _show_search() -> void:
	var names: Array = client.room.players
	_wait_title.text = "%s: PROCURANDO" % PvpMatch.MODES[client.mode].name
	_starts = float(client.room.starts)
	_names = "Na sala (%d de %d): %s" % [names.size(), int(client.room.most), ", ".join(names)]
	_tell(_names + ("\nO convite também funciona." if names.size() < 2 else ""))


func _show_room() -> void:
	var room := client.room
	var names: Array = room.players
	var host := bool(room.host)
	var enough := names.size() >= int(room.least)
	var by_hand := int(room.most) > 2 or bool(room.get("by_hand", false))
	var custom := room.has("rules")  # o servidor já conhece as regras da sala (ADR-104)
	_page.title.text = "%s  %s" % [PvpMatch.MODES[client.mode].name, client.code]
	_seats.show_seats(names, int(room.most), int(room.get("bots", 0)), host and room.has("bots"))
	_start.visible = host and by_hand
	_start.disabled = not enough
	MenuPage.paint(_start, enough)
	_rounds.visible = host and client.mode != PvpMatch.HUNT and not custom
	_panel.visible = custom
	if custom and (not host or _panel_code != client.code):
		_panel_code = client.code
		_panel.show_rules(client.rules, client.mode, host, room.rules.has("order"))
	for i in _best_buttons.size():
		MenuPage.paint(_best_buttons[i], PvpMatch.BEST_OF[i] == client.best_of)
	if not by_hand:
		_note.text = "Mande o convite: começa quando o rival entrar."
	elif host:
		_note.text = "Comece quando todos chegarem." if enough else "Mande o convite ou toque num lugar vazio para pôr um bot."
	else:
		_note.text = "Esperando %s começar." % names[0]


func _tell(text: String, bad: bool = false) -> void:
	_say.text = text
	_say.add_theme_color_override("font_color", MenuPage.ALERT if bad else Color(TitleLogo.CREAM, 0.75))


func _on_failed(why: String) -> void:
	_error = MESSAGES.get(why, why)
	_refresh()


func _set_mode(id: StringName) -> void:
	_mode = id
	_error = ""
	_tell(PvpMatch.MODES[id].desc)
	for key: StringName in _mode_buttons:
		_paint_tab(_mode_buttons[key], key == id)
	PvpClient.save_pref("mode", str(id))


## Aba inclinada como o corte do painel; a escolhida é clara.
func _paint_tab(b: Button, on: bool) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
		var s := StyleBoxFlat.new()
		var hot := state == &"focus" or state == &"hover" or state == &"hover_pressed"
		s.skew = Vector2(0.28, 0.0)
		s.bg_color = TitleLogo.CREAM if on else MenuPage.FIELD
		s.draw_center = state != &"focus"
		s.set_border_width_all(2 if hot else 0)
		s.border_color = TitleLogo.RED
		b.add_theme_stylebox_override(state, s)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(c, TitleFrame.PANEL if on else TitleLogo.CREAM)


func _join() -> void:
	var code := PvpWire.clean_code(_code.text)
	if code.length() < PvpWire.CODE_SIZE:
		_error = "O código tem %d letras." % PvpWire.CODE_SIZE
		_refresh()
		_code.grab_focus()
		return
	_ask({"m": "join", "code": code})


func _ask(wish: Dictionary) -> void:
	_error = ""
	var nick := PvpWire.clean_nick(_nick.text)
	if nick != str(PvpClient.load_pref("nick", "")):
		PvpClient.save_pref("nick", nick)
	if nick != client.nick and client.state == PvpClient.State.MENU:
		client.disconnect_now()
	client.nick = nick
	# A classe, a moto e as armas da partida (ADR-97, ADR-140, ADR-189): escolhidas antes de entrar; na espera ainda dá para trocar.
	SkillSelect.open(self, func() -> void:
		wish.merge(SkillCatalog.wish(), true)
		client.ask(wish)).sample = _sample(StringName(str(wish.get("mode", _mode))))


func _copy_link() -> void:
	DisplayServer.clipboard_set(client.invite_link())
	_copy.text = "COPIADO!"
	_wait_copy.text = "COPIADO!"


func _back() -> void:
	client.shut_down()
	get_tree().change_scene_to_file("res://src/boot/boot.tscn")


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _edit(hint: String, width: float, longest: int) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.custom_minimum_size = Vector2(width, 0)
	e.max_length = longest
	e.custom_minimum_size.y = 26
	e.add_theme_font_size_override("font_size", 12)
	MenuPage.paint_edit(e)
	TouchTextField.attach(e)  # no celular (ADR-88)
	return e


## Os lugares da sala, inclinados como o painel: cheios com o nome, vazios só no contorno.
class SeatRow extends Control:
	signal bots_wanted(count: int)
	var _names: Array = []
	var _most := 2
	var _bots := 0
	var _open := false  ## o dono põe e tira bots tocando nos lugares (ADR-155)

	func show_seats(names: Array, most: int, bots: int = 0, open: bool = false) -> void:
		_names = names
		_most = most
		_bots = bots
		_open = open
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if open else CURSOR_ARROW
		queue_redraw()

	## Um pouco mais alto que o desenho, para o dedo.
	func _has_point(p: Vector2) -> bool:
		return Rect2(0.0, -7.0, _most * 130.0, size.y + 14.0).has_point(p)

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if not _open or click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		var i := int(click.position.x / 130.0)
		if i >= _names.size():
			bots_wanted.emit(_bots + 1)
		elif i >= _names.size() - _bots:
			bots_wanted.emit(_bots - 1)

	func _draw() -> void:
		var font := get_theme_default_font()
		for i in _most:
			var a := Vector2(i * 130.0, 0.0)
			var shape := PackedVector2Array([a + Vector2(6, 0), a + Vector2(122, 0), a + Vector2(116, size.y), a + Vector2(0, size.y)])
			var here := i < _names.size()
			if here:
				draw_colored_polygon(shape, TitleLogo.CREAM)
			else:
				shape.append(shape[0])
				draw_polyline(shape, TitleFrame.LINE, 1.0)
			draw_string(font, a + Vector2(8, size.y * 0.5 + 4.0), (str(_names[i]) + ("  ×" if _open and i >= _names.size() - _bots else "")) if here else ("+ BOT" if _open else "VAZIO"), HORIZONTAL_ALIGNMENT_CENTER, 106.0, 11,
					TitleFrame.PANEL if here else Color(TitleLogo.CREAM, 0.45))
