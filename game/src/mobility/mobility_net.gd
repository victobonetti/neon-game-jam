class_name MobilityNet
extends Node
## A ligação do NOVA MOBILIDADE TEST com o servidor (ADR-181). Usa o endereço do online do jogo e mensagens
## próprias (`lab_*`); as partidas do jogo não passam por aqui.

signal joined
signal changed
signal failed(why: String)
signal spawned(i: int, at: Array)
signal hit(i: int, by: int, hp: int)
signal killed(i: int, by: int)
signal ended(winner: int)
signal shot(i: int, to: Vector3)
signal moved(i: int, v: PackedFloat32Array)

const WAKE := 80.0  ## s: a hospedagem dorme e demora a acordar
const ANSWER := 8.0  ## s para o servidor responder ao pedido
const EVERY := 1.0 / 30.0

var code := ""
var you := -1
var tune := ""
var goal := 10
var players := {}  ## lugar → {nick, k, d, hp}
var busy := false  ## conectando ou esperando a sala
var _ws: WebSocketPeer
var _wish := {}
var _nick := ""
var _since := 0.0
var _asked := false
var _said := false
var _send_in := 0.0


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func in_room() -> bool:
	return you >= 0


func ask(wish: Dictionary, nick: String) -> void:
	drop()
	var url := PvpClient.default_url()
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 262144
	_ws.max_queued_packets = 4096
	if url == "" or _ws.connect_to_url(url) != OK:
		_end("Sem conexão com o servidor.")
		return
	_wish = wish
	_nick = nick
	busy = true


## Sai sem avisar ninguém na tela.
func drop() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	busy = false
	you = -1
	players = {}
	_since = 0.0
	_asked = false
	_said = false


func _end(why: String) -> void:
	drop()
	failed.emit(why)


func _exit_tree() -> void:
	drop()


func say(d: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))


func fire(to: Vector3, who: int) -> void:
	say({"m": "lab_fire", "to": [to.x, to.y, to.z], "hit": who})


func send_state(v: PackedFloat32Array, delta: float) -> void:
	_send_in -= delta
	if _send_in <= 0.0 and _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send_in = maxf(_send_in + EVERY, 0.0)
		_ws.send(v.to_byte_array(), WebSocketPeer.WRITE_MODE_BINARY)


func _process(delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		_end("A conexão caiu." if in_room() else "Não deu para conectar. Tente de novo.")
		return
	_since += delta
	if not in_room() and _since > (ANSWER if _asked else WAKE):
		_end("O servidor ainda não conhece este modo. Tente de novo em alguns minutos." if _asked else "O servidor não respondeu. Tente de novo.")
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	if not _said:
		_said = true
		say({"m": "hello", "v": PvpWire.VERSION, "nick": _nick})
	while _ws != null and _ws.get_available_packet_count() > 0:
		var data := _ws.get_packet()
		if _ws.was_string_packet():
			var msg: Variant = JSON.parse_string(data.get_string_from_utf8())
			if msg is Dictionary:
				_hear(msg)
		elif data.size() == 1 + MobilityRoom.FLOATS * 4:
			moved.emit(data[0], data.slice(1).to_float32_array())


func _hear(msg: Dictionary) -> void:
	match str(msg.get("m")):
		"welcome":
			_asked = true
			_since = 0.0
			say(_wish)
		"error":
			_end({"versao": "O jogo mudou de versão. Recarregue a página.", "sala": "Sala não encontrada ou cheia."}.get(str(msg.get("code")), "O servidor recusou."))
		"lab_room":
			var first := not in_room()
			code = str(msg.code)
			you = int(msg.you)
			tune = str(msg.tune)
			goal = int(msg.goal)
			players = {}
			for p: Dictionary in msg.players:
				players[int(p.i)] = {"nick": str(p.nick), "k": int(p.k), "d": int(p.d), "hp": int(p.hp)}
			busy = false
			if first:
				joined.emit()
			changed.emit()
		"lab_spawn":
			if players.has(int(msg.i)):
				players[int(msg.i)].hp = MobilityRoom.HEALTH
			spawned.emit(int(msg.i), msg.at)
		"lab_hit":
			if players.has(int(msg.i)):
				players[int(msg.i)].hp = int(msg.hp)
			hit.emit(int(msg.i), int(msg.by), int(msg.hp))
		"lab_kill":
			killed.emit(int(msg.i), int(msg.by))
		"lab_end":
			ended.emit(int(msg.winner))
		"lab_shot":
			shot.emit(int(msg.i), Vector3(msg.to[0], msg.to[1], msg.to[2]))
