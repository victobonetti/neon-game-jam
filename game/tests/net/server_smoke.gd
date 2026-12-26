extends SceneTree
## Teste de fumaça de um servidor do PvP que já está no ar (ADR-76): cria salas, entra com o código,
## escolhe cartas, larga e manda fotos por alguns segundos, como os jogadores de cada sala.
##
##   godot --headless --path game --script res://tests/net/server_smoke.gd -- --url=ws://localhost:9080 [--rooms=4] [--time=5] [--mode=arena] [--players=4] [--map=metro]
##
## Sai com código 0 se todas as salas lutaram.

class Bot:
	extends RefCounted
	var ws := WebSocketPeer.new()
	var host := false
	var room := {}  ## compartilhado na sala: {code}
	var mode := "duelo"
	var players := 2
	var rules := {"maps": ["torcido"], "order": ["torcido", "serra"], "rounds": 1, "life": 2, "cards": 2}  ## o servidor antigo ignora (ADR-104)
	var began := false
	var said_hello := false
	var joined := false
	var offset := 0.0
	var best_rtt := INF
	var round_msg := {}
	var t0 := INF
	var sent := 0.0
	var snapshots := 0
	var samples := 0
	var ping_at := 0.0

	func say(d: Dictionary) -> void:
		ws.send_text(JSON.stringify(d))

	func step(at: float) -> void:
		ws.poll()
		if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
			return
		if not said_hello:
			said_hello = true
			say({"m": "hello", "v": PvpWire.VERSION, "nick": "FUMAÇA"})
			if host:
				say({"m": "create", "mode": mode, "best_of": 3, "rules": rules})
		if not host and not joined and room.has("code"):
			joined = true
			say({"m": "join", "code": room.code})
		if at > ping_at:
			ping_at = at + 0.3
			say({"m": "ping", "c": at})
		while ws.get_available_packet_count() > 0:
			var data := ws.get_packet()
			if ws.was_string_packet():
				hear(JSON.parse_string(data.get_string_from_utf8()), at)
			elif data[0] == PvpWire.SNAPSHOT:
				snapshots += 1
			else:
				samples += 1
		var clock := at + offset - t0
		if clock > 0.0 and at - sent > 1.0 / 60.0:
			sent = at
			var p := BikeSample.new()
			p.t = clock
			p.s = round_msg.spawns[0][0]
			p.x = round_msg.spawns[0][1]
			p.direction = int(round_msg.spawns[0][2])
			p.weapon = StringName(str(round_msg.runs[0].weapons[0]))
			ws.send(p.write(), WebSocketPeer.WRITE_MODE_BINARY)

	func hear(msg: Dictionary, at: float) -> void:
		match str(msg.m):
			"pong":
				if at - float(msg.c) < best_rtt:
					best_rtt = at - float(msg.c)
					offset = float(msg.s) - (float(msg.c) + at) * 0.5
			"room":
				room["code"] = str(msg.code)
				if host and not began and msg.players.size() == players:
					began = true
					say({"m": "start"})
			"cards":
				if int(msg.picks[0]) > 0:
					say({"m": "pick", "i": 0})
			"round":
				round_msg = msg
				say({"m": "ready", "n": int(msg.n)})
			"go":
				t0 = float(msg.t0)


var bots: Array[Bot] = []
var time := 5.0
var start := 0.0


func _initialize() -> void:
	var url := "ws://127.0.0.1:9080"
	var map := ""
	var rooms := 1
	var mode := "duelo"
	var players := 2
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			url = arg.substr(6)
		elif arg.begins_with("--rooms="):
			rooms = arg.substr(8).to_int()
		elif arg.begins_with("--time="):
			time = arg.substr(7).to_float()
		elif arg.begins_with("--mode="):
			mode = arg.substr(7)
		elif arg.begins_with("--players="):
			players = arg.substr(10).to_int()
		elif arg.begins_with("--map="):
			map = arg.substr(6)
	Engine.max_fps = 120
	for i in rooms:
		var room := {}
		for k in players:
			var b := Bot.new()
			b.mode = mode
			if map != "":
				b.rules.maps = [map]
				b.rules.order = [map]
			b.players = players
			b.host = k == 0
			b.room = room
			b.ws.connect_to_url(url)
			bots.append(b)
	start = Time.get_ticks_usec() / 1e6


func _process(_delta: float) -> bool:
	var at := Time.get_ticks_usec() / 1e6
	for b in bots:
		b.step(at)
	if at - start < time + PvpRoom.COUNTDOWN + 2.0:
		return false
	var ok := bots.all(func(b: Bot) -> bool: return b.snapshots > time * 10.0 and b.samples > time * 25.0)
	print("servidor: %d jogadores, %s (placares %d, fotos %d no primeiro)" % [bots.size(), "tudo certo" if ok else "FALHOU", bots[0].snapshots, bots[0].samples])
	quit(0 if ok else 1)
	return true
