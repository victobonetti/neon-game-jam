extends Node
## Servidor do PvP (ADR-76): o próprio jogo, sem tela, falando WebSocket.
##
##   godot --headless --path game res://src/net/pvp_server.tscn
##
## Porta: variável PORT (hospedagens usam) ou `-- --port=9080`. Fala ws:// puro; o https/wss fica
## com a hospedagem na frente. Cuida das conexões e das salas; cada sala é um PvpRoom.

const DEFAULT_PORT := 9080
const MAX_CLIENTS := 200
const HELLO_TIME := 10.0  ## s para se apresentar
const IDLE_TIME := 45.0  ## s sem dizer nada
const STALE_TIME := 3.5  ## s sem notícia: a conexão antiga conta como caída (o cliente fala a cada 2 s)
const MAX_TEXT := 2048
const MAX_BINARY := 1024
const MAX_PER_SECOND := 260
const MAX_BAD := 240  ## fotos recusadas até ser desligado
const BUSY_FPS := 120
const IDLE_FPS := 30


class Client:
	extends RefCounted
	var ws := WebSocketPeer.new()
	var ready := false  ## já mandou o `hello`
	var skill := SkillCatalog.TEMPO
	var kit := []
	var nick := "PILOTO"
	var room: PvpRoom = null
	var lab: MobilityRoom = null  ## sala do NOVA MOBILIDADE TEST (ADR-181)
	var opened := 0.0
	var heard := 0.0
	var window := 0.0
	var count := 0
	var bad := 0

	func send_json(d: Dictionary) -> void:
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.send_text(JSON.stringify(d))

	func send_bytes(b: PackedByteArray) -> void:
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.send(b, WebSocketPeer.WRITE_MODE_BINARY)


var port := DEFAULT_PORT
var clients: Array[Client] = []
var rooms: Array[PvpRoom] = []
var labs: Array[MobilityRoom] = []
var _tcp := TCPServer.new()
var _last := 0.0
var _crypto := Crypto.new()


static func now() -> float:
	return Time.get_ticks_usec() / 1e6


func _ready() -> void:
	var music := get_node_or_null(^"/root/Music")
	if music != null:
		music.queue_free()
	if OS.get_environment("PORT").is_valid_int():
		port = OS.get_environment("PORT").to_int()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = arg.get_slice("=", 1).to_int()
	Engine.physics_ticks_per_second = 10
	Engine.max_fps = IDLE_FPS
	_last = now()
	var err := _tcp.listen(port)
	if err != OK:
		printerr("PvP: não abriu a porta %d (%s)" % [port, error_string(err)])
		get_tree().quit(1)
		return
	print("PvP: servidor v%d na porta %d" % [PvpWire.VERSION, port])


func _process(_delta: float) -> void:
	var at := now()
	var dt := minf(at - _last, 0.25)
	_last = at
	while _tcp.is_connection_available():
		_accept(_tcp.take_connection(), at)
	for c: Client in clients.duplicate():
		_poll(c, at)
	var busy := false
	for room: PvpRoom in rooms.duplicate():
		if not room.dead:
			room.tick(at, dt)
		busy = busy or room.phase == PvpRoom.Phase.PLAYING
		if room.dead:
			_close_room(room)
	for lab: MobilityRoom in labs.duplicate():
		lab.tick(at)
		busy = busy or lab.count() > 1
		if lab.count() == 0:
			labs.erase(lab)
	Engine.max_fps = BUSY_FPS if busy else IDLE_FPS


func _accept(stream: StreamPeerTCP, at: float) -> void:
	if stream == null or clients.size() >= MAX_CLIENTS:
		return
	stream.set_no_delay(true)
	var c := Client.new()
	c.ws.inbound_buffer_size = 32768
	c.ws.outbound_buffer_size = 262144
	c.ws.max_queued_packets = 1024
	c.opened = at
	c.heard = at
	if c.ws.accept_stream(stream) == OK:
		clients.append(c)


func _poll(c: Client, at: float) -> void:
	c.ws.poll()
	var state := c.ws.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED:
		_gone(c, at)
		return
	if (not c.ready and at - c.opened > HELLO_TIME) or at - c.heard > IDLE_TIME:
		if state == WebSocketPeer.STATE_OPEN:
			c.ws.close(1000, "silêncio")
		c.heard = at
		c.opened = at
		_gone(c, at)
		return
	while c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN and c.ws.get_available_packet_count() > 0:
		var data := c.ws.get_packet()
		var text := c.ws.was_string_packet()
		c.heard = at
		if at - c.window >= 1.0:
			c.window = at
			c.count = 0
		c.count += 1
		if c.count > MAX_PER_SECOND or data.size() > (MAX_TEXT if text else MAX_BINARY) or c.bad > MAX_BAD:
			c.ws.close(1008, "abuso")
			_gone(c, at)
			return
		if text:
			var json := JSON.new()
			if json.parse(data.get_string_from_utf8()) != OK or not json.data is Dictionary:
				c.bad += 20
				continue
			_message(c, json.data, at)
		elif c.lab != null:
			if not c.lab.state(c, data):
				c.bad += 1
		elif c.room != null:
			var seat := c.room.seat_index(c)
			if seat < 0 or not c.room.sample(seat, data, at):
				c.bad += 1


func _message(c: Client, msg: Dictionary, at: float) -> void:
	var kind := str(msg.get("m", ""))
	if kind == "ping":
		c.send_json({"m": "pong", "c": msg.get("c", 0.0), "s": at})
		return
	if kind == "hello":
		if PvpRoom._int(msg.get("v")) != PvpWire.VERSION:
			c.send_json({"m": "error", "code": "versao"})
			return
		c.ready = true
		var nick := PvpWire.clean_nick(str(msg.get("nick", "")).left(40))
		c.nick = nick if nick != "" else "PILOTO %d" % (randi() % 900 + 100)
		c.send_json({"m": "welcome", "nick": c.nick, "online": clients.size(), "s": at})
		if c.room == null and str(msg.get("token", "")) != "":
			_rejoin(c, str(msg.token), at)
		return
	if not c.ready:
		return
	if kind.begins_with("lab_"):
		_lab(c, kind, msg, at)
		return
	if c.lab != null:
		return
	if c.room != null and c.room.seat_index(c) < 0:
		c.room = null  # perdeu o lugar (não carregou a tempo)
	if msg.has("skill"):
		c.skill = SkillCatalog.clean(msg.skill)
		c.kit = SkillCatalog.clean_kit(c.skill, msg.get("kit"))
	match kind:
		"quick":
			if c.room == null:
				_quick(c, _mode(msg), at)
		"create":
			if c.room == null:
				var fresh := _new_room(_mode(msg), at)
				fresh.configure(msg)
				fresh.by_hand = msg.has("rules")
				fresh.set_bots(PvpRoom._int(msg.get("bots")))
				_enter(c, fresh, at)
		"join":
			if c.room == null:
				_join(c, PvpWire.clean_code(str(msg.get("code", "")).left(20)), at)
		"leave":
			if c.room != null:
				var room := c.room
				c.room = null
				var seat := room.seat_index(c)
				if seat >= 0:
					room.leave(seat, at)
		_:
			if c.room != null and c.room.seat_index(c) >= 0:
				c.room.handle(c.room.seat_index(c), msg, at)


## As salas do NOVA MOBILIDADE TEST (ADR-181): mensagens próprias, longe das partidas do jogo.
func _lab(c: Client, kind: String, msg: Dictionary, at: float) -> void:
	if c.lab != null:
		match kind:
			"lab_fire":
				c.lab.fire(c, msg, at)
			"lab_leave":
				c.lab.leave(c)
				c.lab = null
		return
	if c.room != null:
		return
	var found: MobilityRoom = null
	match kind:
		"lab_quick":
			for lab in labs:
				if lab.public and lab.has_place():
					found = lab
					break
			if found == null:
				found = _new_lab(MobilityTune.profile(MobilityTune.HOVERING).code())
				found.public = true
		"lab_create":
			var tune := MobilityTune.profile(MobilityTune.HOVERING)
			tune.read(str(msg.get("tune", "")).left(1500))  # o que não vale fica no padrão
			found = _new_lab(tune.code())
		"lab_join":
			var code := PvpWire.clean_code(str(msg.get("code", "")).left(20))
			for lab in labs:
				if lab.code == code and lab.has_place():
					found = lab
			if found == null:
				c.send_json({"m": "error", "code": "sala"})
	if found != null:
		c.lab = found
		found.enter(c, c.nick, at)


func _new_lab(tune: String) -> MobilityRoom:
	var lab := MobilityRoom.new()
	lab.tune = tune
	while lab.code == "" or labs.any(func(r: MobilityRoom) -> bool: return r.code == lab.code):
		lab.code = ""
		for i in PvpWire.CODE_SIZE:
			lab.code += PvpWire.CODE_CHARS[randi() % PvpWire.CODE_CHARS.length()]
	labs.append(lab)
	return lab


func _token() -> String:
	return _crypto.generate_random_bytes(12).hex_encode()


static func _mode(msg: Dictionary) -> StringName:
	var mode := StringName(str(msg.get("mode", "")).left(20))
	return mode if PvpMatch.MODES.has(mode) else PvpMatch.DUEL


func _new_room(mode: StringName, at: float) -> PvpRoom:
	var room := PvpRoom.new()
	room.mode = mode
	room.deadline = at + PvpRoom.WAIT_TIME
	while room.code == "" or rooms.any(func(r: PvpRoom) -> bool: return r.code == room.code):
		room.code = ""
		for i in PvpWire.CODE_SIZE:
			room.code += PvpWire.CODE_CHARS[randi() % PvpWire.CODE_CHARS.length()]
	rooms.append(room)
	add_child(room)
	return room


func _enter(c: Client, room: PvpRoom, at: float) -> void:
	room.add_seat(c.nick, _token(), c, c.skill, c.kit)
	c.room = room
	room.waiting_changed(at)


## Partida rápida: a primeira sala pública deste modo com lugar, ou uma nova.
func _quick(c: Client, mode: StringName, at: float) -> void:
	for room in rooms:
		if room.public and room.mode == mode and room.has_place():
			_enter(c, room, at)
			return
	var fresh := _new_room(mode, at)
	fresh.public = true
	_enter(c, fresh, at)


func _join(c: Client, code: String, at: float) -> void:
	for room in rooms:
		if room.code == code and room.has_place():
			_enter(c, room, at)
			return
	c.send_json({"m": "error", "code": "sala"})


func _rejoin(c: Client, token: String, at: float) -> void:
	for room in rooms:
		var seat := room.by_token(token)
		if seat >= 0 and not room.dead and room.phase != PvpRoom.Phase.WAITING:
			var old := room.seats[seat].peer as Client
			if old != null and at - old.heard < STALE_TIME:
				c.send_json({"m": "error", "code": "ocupado"})  # o lugar está em uso (outra aba, talvez)
				return
			if old != null:  # a conexão antiga ainda não tinha caído para o servidor
				old.room = null
				old.ws.close(1000, "voltou por outra conexão")
				room.drop(seat, at)
			if room.dead:
				break
			c.room = room
			room.rejoin(seat, c, at)
			return
	c.send_json({"m": "error", "code": "volta"})


func _gone(c: Client, at: float) -> void:
	clients.erase(c)
	if c.lab != null:
		c.lab.leave(c)
		c.lab = null
	if c.room != null:
		var seat := c.room.seat_index(c)
		if seat >= 0:
			c.room.drop(seat, at)
		c.room = null


func _close_room(room: PvpRoom) -> void:
	rooms.erase(room)
	for c in clients:
		if c.room == room:
			c.room = null
	room.queue_free()
