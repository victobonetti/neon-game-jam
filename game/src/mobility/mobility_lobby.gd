class_name MobilityLobby
extends Control
## A página do PvP do NOVA MOBILIDADE TEST (ADR-181): entrar numa sala ou, já dentro, o código dela e a saída.

signal closed
signal left  ## saiu da sala
signal menu  ## menu inicial

var net: MobilityNet
var tune: MobilityTune
var page: MenuPage
var _said: Label
var _nick: LineEdit
var _code: LineEdit
var _asks: Array[Button] = []


func _init(p_net: MobilityNet, p_tune: MobilityTune) -> void:
	net = p_net
	tune = p_tune
	page = MenuPage.new("PVP", "", close)
	add_child(page)
	page.foot.add_child(MenuPage.button("MENU INICIAL", 104.0, func() -> void: menu.emit()))
	page.body.add_theme_constant_override("separation", 10)
	_said = MenuPage.label("", 11, MenuPage.GOLD)
	if net.in_room():
		_inside()
	else:
		_outside()
	page.body.add_child(_said)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	net.failed.connect(_on_failed)


func _inside() -> void:
	page.back.text = "PILOTAR"
	page.subtitle.text = "A luta não para enquanto você está aqui."
	page.body.add_child(MenuPage.label("CÓDIGO DA SALA: %s" % net.code, 18, TitleLogo.CREAM))
	page.body.add_child(MenuPage.label("Quem quiser entrar digita este código em NOVA MOBILIDADE TEST > PVP. Cabem %d." % MobilityRoom.SEATS, 10, Color(TitleLogo.CREAM, 0.7)))
	var row := _row()
	row.add_child(MenuPage.button("COPIAR O CÓDIGO", 130.0, func() -> void:
		DisplayServer.clipboard_set(net.code)
		_tell("Copiado.", MenuPage.GOOD)))
	row.add_child(MenuPage.button("SAIR DA SALA", 130.0, func() -> void:
		left.emit()
		close()))


func _outside() -> void:
	page.subtitle.text = "Todos contra todos, até %d. Vence quem derrubar %d primeiro. Todos com a mesma moto." % [MobilityRoom.SEATS, MobilityRoom.GOAL]
	var who := _row()
	who.add_child(MenuPage.label("SEU NOME", 11, TitleLogo.CREAM))
	_nick = _edit("PILOTO", 150.0, PvpWire.NICK_MAX)
	_nick.text = str(PvpClient.load_pref("nick", ""))
	who.add_child(_nick)
	TouchTextField.attach(_nick)
	var quick := _ask("PARTIDA RÁPIDA", 170.0, func() -> Dictionary: return {"m": "lab_quick"})
	MenuPage.paint(quick, true)
	var first := _row()
	first.add_child(quick)
	first.add_child(MenuPage.label("Com qualquer um que esteja procurando, na moto PLANADOR.", 10, Color(TitleLogo.CREAM, 0.7)))
	var second := _row()
	second.add_child(_ask("CRIAR SALA", 170.0, func() -> Dictionary: return {"m": "lab_create", "tune": tune.code()}))
	second.add_child(MenuPage.label("Só com código. Todos usam o ajuste que você está usando: %s." % tune.title(), 10, Color(TitleLogo.CREAM, 0.7)))
	var third := _row()
	third.add_child(_ask("ENTRAR COM CÓDIGO", 170.0, func() -> Dictionary: return {"m": "lab_join", "code": PvpWire.clean_code(_code.text)}))
	_code = _edit("CÓDIGO", 100.0, 8)
	third.add_child(_code)
	TouchTextField.attach(_code)


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.body.add_child(row)
	return row


func _edit(hint: String, wide: float, most: int) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = hint
	edit.max_length = most
	edit.custom_minimum_size = Vector2(wide, 26.0)
	edit.add_theme_font_size_override("font_size", 12)
	MenuPage.paint_edit(edit)
	return edit


func _ask(text: String, wide: float, wish: Callable) -> Button:
	var b := MenuPage.button(text, wide, func() -> void:
		var d: Dictionary = wish.call()
		if d.m == "lab_join" and str(d.code) == "":
			_tell("Digite o código da sala.", MenuPage.ALERT)
			return
		var nick := PvpWire.clean_nick(_nick.text)
		if nick != str(PvpClient.load_pref("nick", "")):
			PvpClient.save_pref("nick", nick)
		for other in _asks:
			other.disabled = true
		_tell("Conectando. Se o servidor estava parado, leva até um minuto.", MenuPage.GOLD)
		net.ask(d, nick))
	_asks.append(b)
	return b


func _tell(text: String, color: Color) -> void:
	_said.text = text
	_said.add_theme_color_override("font_color", color)


func _on_failed(why: String) -> void:
	for b in _asks:
		b.disabled = false
	_tell(why, MenuPage.ALERT)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_queued_for_deletion():
		return
	if net.busy:
		net.drop()
	closed.emit()
	queue_free()
