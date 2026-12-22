extends Control
## Entrada do duelo online (ADR-77): apelido, partida rápida, criar sala (melhor de 3, 5 ou 7) ou
## entrar com o código. Um link com `?sala=ABCD` já entra na sala do amigo.

const CYAN := Color(0.31, 1.0, 0.88)
const GOLD := Color(1.0, 0.82, 0.32)
const RED := Color(1.0, 0.34, 0.24)
const INK := Color(0.95, 0.93, 0.88)
const MESSAGES := {
	"sem_servidor": "Nenhum servidor configurado. Digite o endereço em SERVIDOR.",
	"conexao": "Não deu para falar com o servidor.",
	"caiu": "A conexão caiu e a partida acabou.",
	"sala": "Sala não encontrada ou já cheia.",
	"versao": "O servidor é de outra versão do jogo. Recarregue a página.",
	"fechou": "A sala fechou por falta de movimento.",
	"volta": "",
}

static var link_used := false  ## o convite do link só vale na primeira vez

var client: PvpClient
var _nick: LineEdit
var _code: LineEdit
var _server: LineEdit
var _status: Label
var _menu: Control
var _wait: Control
var _wait_title: Label
var _wait_text: Label
var _copy: Button
var _best_of := 5
var _best_buttons: Array[Button] = []
var _since := 0.0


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
	Sfx.warm_next()
	if client.state == PvpClient.State.CONNECTING:
		_since += delta
		_wait_text.text = "Falando com o servidor..." if _since < 5.0 else "Acordando o servidor: pode levar até um minuto (%d s)" % int(_since)
	else:
		_since = 0.0


func _build() -> void:
	var back := ColorRect.new()
	back.color = Color(0.039, 0.047, 0.106)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	center.add_child(box)
	box.add_child(_label("DUELO ONLINE", 32, RED))
	box.add_child(_label("Um contra um. Cartas entre os rounds. Quem vencer a maioria leva.", 11, CYAN))
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 7)
	box.add_child(_menu)
	var name_row := _row(_menu)
	name_row.add_child(_label("SEU NOME", 11, INK))
	_nick = _edit("PILOTO", 130, PvpWire.NICK_MAX)
	_nick.text = str(PvpClient.load_pref("nick", ""))
	name_row.add_child(_nick)
	var quick_row := _row(_menu)
	quick_row.add_child(_button("PARTIDA RÁPIDA", 220, func() -> void: _ask({"m": "quick"})))
	var make_row := _row(_menu)
	make_row.add_child(_button("CRIAR SALA", 110, func() -> void: _ask({"m": "create", "best_of": _best_of})))
	make_row.add_child(_label("MELHOR DE", 10, INK))
	for n in PvpMatch.BEST_OF:
		var b := _button(str(n), 28, _set_best.bind(n))
		b.toggle_mode = true
		_best_buttons.append(b)
		make_row.add_child(b)
	_set_best(5)
	var join_row := _row(_menu)
	_code = _edit("CÓDIGO", 90, PvpWire.CODE_SIZE)
	_code.text_submitted.connect(func(_t: String) -> void: _join())
	join_row.add_child(_code)
	join_row.add_child(_button("ENTRAR NA SALA", 130, _join))
	var server_row := _row(_menu)
	server_row.add_child(_label("SERVIDOR", 9, Color(INK, 0.6)))
	_server = _edit("wss://...", 230, 200)
	_server.add_theme_font_size_override("font_size", 9)
	_server.text = client.url
	server_row.add_child(_server)

	_wait = VBoxContainer.new()
	_wait.add_theme_constant_override("separation", 8)
	box.add_child(_wait)
	_wait_title = _label("", 36, GOLD)
	_wait.add_child(_wait_title)
	_wait_text = _label("", 11, INK)
	_wait.add_child(_wait_text)
	var wait_row := _row(_wait)
	_copy = _button("COPIAR CONVITE", 130, _copy_link)
	wait_row.add_child(_copy)
	wait_row.add_child(_button("CANCELAR", 100, func() -> void: client.leave()))

	_status = _label("", 11, RED)
	box.add_child(_status)
	var back_row := _row(box)
	back_row.add_child(_button("VOLTAR AO MENU", 130, _back))


func _refresh() -> void:
	var s := client.state
	var waiting := s == PvpClient.State.CONNECTING or s == PvpClient.State.QUEUE or s == PvpClient.State.ROOM
	_menu.visible = not waiting
	_wait.visible = waiting
	_copy.visible = s == PvpClient.State.ROOM
	_copy.text = "COPIAR CONVITE"
	match s:
		PvpClient.State.CONNECTING:
			_wait_title.text = "CONECTANDO"
		PvpClient.State.QUEUE:
			_wait_title.text = "PROCURANDO RIVAL"
			_wait_text.text = "%d na arena agora. Ou crie uma sala e chame alguém." % client.online
		PvpClient.State.ROOM:
			_wait_title.text = client.code
			_wait_text.text = "Passe este código para o rival. Melhor de %d." % client.best_of
	if waiting:
		_status.text = ""


func _on_failed(why: String) -> void:
	_status.text = MESSAGES.get(why, why)


func _set_best(n: int) -> void:
	_best_of = n
	for i in _best_buttons.size():
		_best_buttons[i].set_pressed_no_signal(PvpMatch.BEST_OF[i] == n)


func _join() -> void:
	var code := PvpWire.clean_code(_code.text)
	if code.length() < PvpWire.CODE_SIZE:
		_status.text = "O código tem %d letras." % PvpWire.CODE_SIZE
		return
	_ask({"m": "join", "code": code})


func _ask(wish: Dictionary) -> void:
	_status.text = ""
	var nick := PvpWire.clean_nick(_nick.text)
	var url := PvpClient.clean_url(_server.text)
	if nick != str(PvpClient.load_pref("nick", "")):
		PvpClient.save_pref("nick", nick)
	if url != client.url:
		PvpClient.save_pref("server", url)
	if (url != client.url or nick != client.nick) and client.state == PvpClient.State.MENU:
		client.disconnect_now()
	client.url = url
	client.nick = nick
	client.ask(wish)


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
	return e


func _button(text: String, width: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 26)
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(action)
	return b
