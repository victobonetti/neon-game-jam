class_name PvpClient
extends Node
## A ligação do jogador com o servidor do PvP (ADR-76). Fica na raiz e atravessa as trocas de
## cena: guarda a sala, o placar, as melhorias dos dois, o relógio do servidor e a tela por cima
## (cartas, contagem, resultado). Caiu a conexão no meio da partida: tenta voltar sozinho.

signal changed  ## situação ou dados da sala mudaram
signal failed(code: String)
signal started(t0: float)
signal slowed(who: int)  ## alguém ligou a câmera lenta
signal events_received(list: Array)
signal snapshot_received(data: Dictionary)
signal sample_received(data: Dictionary)  ## {index, sample, …} (PvpWire.read_relay)
signal round_ended(winner: int)

enum State { OFFLINE, CONNECTING, MENU, ROOM, MATCH }
const PvpOverlay := preload("res://src/ui/pvp_overlay.gd")
const SESSION := "res://src/core/pvp_session.tscn"
const LOBBY := "res://src/ui/pvp_lobby.tscn"
const CONFIG := "user://pvp.cfg"
const SETTING := "neon/pvp/server_url"
const CONNECT_TIME := 80.0  ## s: hospedagem gratuita dorme e leva até um minuto para acordar
const RETRY_EVERY := 1.5

static var instance: PvpClient

var state := State.OFFLINE
var url := ""
var nick := ""
var online := 0
var code := ""
var best_of := 5
var bots := 0  ## quantos dos rivais são bots (ADR-155)
var can_spin := false  ## o servidor conhece o giro das armas de golpe (ADR-106)
var rules := PvpRules.defaults()  ## regras da sala (ADR-104)
var token := ""
var mode := PvpMatch.DUEL
var room := {}  ## a sala de espera, como o servidor mandou
## Listas por jogador, na ordem em que você os vê: você é o 0.
var nicks: Array[String] = ["", "RIVAL"]
var slots: Array[int] = [0, 1]  ## lugar de cada um na sala: dá a cor da moto
var online_flags: Array[bool] = [true, true]
var runs: Array[PvpRun] = [PvpRun.new(), PvpRun.new()]
var scores: Array[int] = [0, 0]
var lives := 0
var stage := 0
var round_index := 0
var round_data := {}
var cards_data := {}
var run: PvpRun:
	get:
		return runs[0]
var slow := SlowClock.new()  ## a câmera lenta da luta (ADR-81)
var slow_free := 0.0  ## s desde o "já!" em que outro uso pode começar
var focus_cost := 1.0
var focus_full := 20.0  ## s do zero ao cheio
var _focus := 0.0
var _focus_at := 0.0
var t0 := INF  ## relógio do servidor no "já!"
var rtt := 0.0
var overlay: Control
var _ended := false  ## a partida já entrou no histórico
var _ws: WebSocketPeer
var _since := 0.0  ## s nesta tentativa de conexão
var _retry := 0.0
var _lost_at := -1.0
var _wish := {}  ## o que pedir assim que conectar
var _offset := 0.0
var _pings: Array[Vector2] = []  ## (rtt, diferença de relógio) das últimas medições
var _ping_left := 0.0


## O cliente único, criado na primeira vez.
static func get_client(tree: SceneTree) -> PvpClient:
	if instance == null or not is_instance_valid(instance):
		instance = PvpClient.new()
		instance.name = "PvpClient"
		tree.root.add_child.call_deferred(instance)
	return instance


static func active() -> bool:
	return instance != null and is_instance_valid(instance)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	overlay = PvpOverlay.new()
	overlay.set("client", self)
	layer.add_child(overlay)


# --- Endereço e preferências --------------------------------------------------------------------

## O servidor é fixo, em `project.godot` (ADR-79). `?servidor=` no link troca, para testes.
static func default_url() -> String:
	var from_link := web_param("servidor")
	if from_link != "":
		return clean_url(from_link)
	return clean_url(str(ProjectSettings.get_setting(SETTING, "")))


## Aceita "https://x", "wss://x" ou só "x"; sem protocolo, criptografado (menos na própria máquina).
static func clean_url(text: String) -> String:
	var u := text.strip_edges()
	if u == "":
		return ""
	if u.begins_with("https://"):
		u = "wss://" + u.substr(8)
	elif u.begins_with("http://"):
		u = "ws://" + u.substr(7)
	elif not u.begins_with("ws://") and not u.begins_with("wss://"):
		u = ("ws://" if u.begins_with("localhost") or u.begins_with("127.") else "wss://") + u
	return u.trim_suffix("/")


static func web_param(name: String) -> String:
	if not OS.has_feature("web"):
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--%s=" % name):
				return arg.substr(name.length() + 3)
		return ""
	var v: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s') || ''" % name, true)
	return str(v) if v != null else ""


static func load_pref(key: String, fallback: Variant) -> Variant:
	var file := ConfigFile.new()
	return file.get_value("pvp", key, fallback) if file.load(CONFIG) == OK else fallback


static func save_pref(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load(CONFIG)
	file.set_value("pvp", key, value)
	file.save(CONFIG)


## Link para chamar um amigo direto para a sala.
func invite_link() -> String:
	if not OS.has_feature("web"):
		return code
	var base := str(JavaScriptBridge.eval("location.origin + location.pathname", true))
	var link := "%s?sala=%s" % [base, code]
	if web_param("servidor") != "":
		link += "&servidor=" + web_param("servidor").uri_encode()
	return link


# --- Conexão ------------------------------------------------------------------------------------

## Conecta (se preciso) e faz o pedido: {"m": "quick"}, {"m": "create", …} ou {"m": "join", …}.
func ask(wish: Dictionary) -> void:
	if state == State.MENU:
		send(wish)
		return
	_wish = wish
	if state != State.CONNECTING:
		_open()


## Recarregou a página no meio de uma partida: volta para ela, se ainda existir.
func resume() -> void:
	token = str(load_pref("token", ""))
	if state == State.OFFLINE and token != "" and url != "":
		_open()


func _open() -> void:
	if url == "":
		failed.emit("sem_servidor")
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 262144
	_ws.max_queued_packets = 4096
	_since = 0.0
	_pings.clear()
	_ping_left = 0.0
	if state != State.MATCH:
		_set_state(State.CONNECTING)
	if _ws.connect_to_url(url) != OK:
		_ws = null
		if state != State.MATCH:
			_fail("conexao")


func _set_state(s: State) -> void:
	state = s
	changed.emit()


func _fail(why: String) -> void:
	_ws = null
	_wish = {}
	_set_state(State.OFFLINE)
	failed.emit(why)


func send(d: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))


func send_sample(s: BikeSample) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send(s.write(), WebSocketPeer.WRITE_MODE_BINARY)


## Relógio do servidor, estimado daqui.
func now() -> float:
	return Time.get_ticks_usec() / 1e6 + _offset


## Tempo de verdade desde o "já!", e o relógio da luta, que a câmera lenta atrasa.
func real() -> float:
	return now() - t0


func clock() -> float:
	return slow.at(real())


func focus() -> float:
	return clampf(_focus + (real() - _focus_at) / focus_full, 0.0, 1.0) if t0 != INF else 0.0


func skills_on() -> bool:
	return mode == PvpMatch.HUNT or bool(PvpRules.value(rules, &"skill"))


## Quanto falta para poder usar a skill, em s (0 = já dá).
func skill_wait() -> float:
	return maxf(0.0, maxf(slow_free - real() if run.skill == SkillCatalog.TEMPO else 0.0, (focus_cost - focus()) * focus_full))


## Sai da sala ou da partida e volta ao menu do PvP.
func leave() -> void:
	send({"m": "leave"})
	_forget_match()
	if _ws != null and state != State.CONNECTING:
		_set_state(State.MENU)
	else:
		_ws = null
		_wish = {}
		_set_state(State.OFFLINE)


## Larga a conexão sem barulho (trocou de nome ou de servidor).
func disconnect_now() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	state = State.OFFLINE


## Fecha tudo (voltar ao menu principal).
func shut_down() -> void:
	send({"m": "leave"})
	if _ws != null:
		_ws.poll()
		_ws.close()
	instance = null
	queue_free()


func _forget_match() -> void:
	if state == State.MATCH and not _ended:  # saiu ou caiu no meio (ADR-134)
		_ended = true
		if bots == 0:  # treino não entra no histórico
			History.add_match(mode, nicks, scores)
	token = ""
	code = ""
	t0 = INF
	online_flags.fill(true)
	room = {}
	_lost_at = -1.0
	save_pref("token", "")
	overlay.call("clear")


func _process(delta: float) -> void:
	if _ws == null:
		if state == State.MATCH:
			_retry_later(delta)
		return
	_since += delta
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			if _since > CONNECT_TIME:
				_ws.close()
				_fail("conexao")
		WebSocketPeer.STATE_OPEN:
			if _ping_left == 0.0 and _pings.is_empty():
				if not OS.has_feature("web"):
					_ws.set_no_delay(true)
				send({"m": "hello", "v": PvpWire.VERSION, "nick": nick, "token": token})
			_ping_left -= delta
			if _ping_left <= 0.0:
				_ping_left = 0.25 if _pings.size() < 6 else 2.0
				send({"m": "ping", "c": Time.get_ticks_usec() / 1e6})
			while _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN and _ws.get_available_packet_count() > 0:
				var data := _ws.get_packet()
				if _ws.was_string_packet():
					var msg: Variant = JSON.parse_string(data.get_string_from_utf8())
					if msg is Dictionary:
						_handle(msg)
				else:
					_handle_bytes(data)
		WebSocketPeer.STATE_CLOSED:
			_ws = null
			if state != State.MATCH:
				_fail("conexao")
			elif _lost_at < 0.0:
				_lost_at = 0.0
				_retry = 0.0
				changed.emit()


## Caiu no meio da partida: insiste até o servidor desistir do lugar.
func _retry_later(delta: float) -> void:
	if _lost_at < 0.0:
		return
	_lost_at += delta
	if _lost_at > PvpRoom.GRACE:
		_forget_match()
		_fail("caiu")
		_to_lobby()
		return
	_retry -= delta
	if _retry <= 0.0:
		_retry = RETRY_EVERY
		_open()


func lost() -> bool:
	return _lost_at >= 0.0


# --- O que chega --------------------------------------------------------------------------------

func _handle(msg: Dictionary) -> void:
	match str(msg.get("m", "")):
		"pong":
			_clock(float(msg.c), float(msg.s))
		"welcome":
			online = int(msg.online)
			if state == State.CONNECTING:
				_set_state(State.MENU)
				if not _wish.is_empty():
					send(_wish)
					_wish = {}
		"error":
			_on_error(str(msg.code))
		"room":
			room = msg
			code = str(msg.code)
			mode = StringName(str(msg.mode))
			best_of = int(msg.best_of)
			rules = PvpRules.clean(msg.get("rules"))
			var from_match := state == State.MATCH
			if from_match:  # o dono levou todos de volta à sala
				save_pref("token", "")
				token = ""
				t0 = INF
				overlay.call("clear")
			_set_state(State.ROOM)
			if from_match:
				_to_lobby()
		"match":
			token = str(msg.token)
			save_pref("token", token)
			mode = StringName(str(msg.mode))
			nicks.assign(msg.players)
			slots.assign((msg.slots as Array).map(func(v: Variant) -> int: return int(v)))
			online_flags.assign(msg.online)
			best_of = int(msg.best_of)
			can_spin = msg.has("spin")
			bots = int(msg.get("bots", 0))
			rules = PvpRules.clean(msg.get("rules"))
			_lost_at = -1.0
			_ended = false
			_read_scores(msg)
			_set_state(State.MATCH)
		"cards":
			cards_data = msg
			round_index = int(msg.round)
			_read_scores(msg)
			_read_runs([msg.me] + (msg.others as Array))
			t0 = INF
			overlay.call("show_cards")
		"round":
			round_data = msg
			round_index = int(msg.n)
			_read_scores(msg)
			_read_runs(msg.runs)
			t0 = INF
			overlay.call("close_panel")
			get_tree().paused = false
			var map := StringName(str(msg.get("map", "anel")))
			MatchLoader.go(get_tree(), SESSION, map if CampaignRun.MAPS.has(map) else &"anel")
		"go":
			t0 = float(msg.t0)
			slow.reset()
			slow_free = 0.0
			started.emit(t0)
		"slow":
			slow.begin(float(msg.at), float(msg.hold))
			slow_free = float(msg.free)
			slowed.emit(int(msg.i))
		"focus":
			_focus = float(msg.v)
			_focus_at = float(msg.at)
			focus_cost = float(msg.cost)
			focus_full = maxf(1.0, float(msg.full))
		"ev":
			events_received.emit(msg.l)
		"round_end":
			_read_scores(msg)
			round_ended.emit(int(msg.winner))
			overlay.call("show_round_end", msg)
		"match_end":
			_read_scores(msg)
			save_pref("token", "")
			_ended = true
			if bots == 0:
				History.add_match(mode, nicks, scores, msg)
			overlay.call("show_match_end", msg)
		"rival_offline":
			online_flags[int(msg.i)] = false
			changed.emit()
		"rival_online":
			online_flags[int(msg.i)] = true
			changed.emit()
		"rival_left":
			online_flags[int(msg.i)] = true
			overlay.call("rival_left", nicks[int(msg.i)])
		"rematch_wanted":
			overlay.call("note", "%s QUER REVANCHE" % nicks[int(msg.i)])
		"wait":
			overlay.call("show_wait")
		"closed":
			_forget_match()
			_set_state(State.MENU)
			failed.emit("fechou")
			_to_lobby()


func _on_error(why: String) -> void:
	match why:
		"volta":  # a partida guardada já acabou
			save_pref("token", "")
			token = ""
			if state == State.MATCH:
				_forget_match()
				_fail("caiu")
				_to_lobby()
		"ocupado":
			if state == State.MATCH:
				_ws.close()  # o servidor ainda não notou a queda: tenta de novo daqui a pouco
				_ws = null
			else:
				token = ""
		"versao":
			_fail(why)
		_:
			failed.emit(why)


func _to_lobby() -> void:
	get_tree().paused = false
	MatchLoader.cancel()
	get_tree().change_scene_to_file(LOBBY)


func _read_scores(msg: Dictionary) -> void:
	scores.assign((msg.scores as Array).map(func(v: Variant) -> int: return int(v)))
	lives = int(msg.get("lives", 0))
	stage = int(msg.get("stage", 0))


func _read_runs(states: Array) -> void:
	while runs.size() < states.size():
		runs.append(PvpRun.new())
	runs.resize(states.size())
	for i in states.size():
		runs[i].banned = PvpRun.banned_in(mode, states.size())
		runs[i].load_state(states[i])


func _handle_bytes(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	if data[0] == PvpWire.RELAY or data[0] == PvpWire.BOT:
		var got := PvpWire.read_relay(data)
		if not got.is_empty():
			sample_received.emit(got)
	elif data[0] == PvpWire.SNAPSHOT:
		var snap := PvpWire.read_snapshot(data)
		if not snap.is_empty():
			snapshot_received.emit(snap)


## Vale a medição que foi e voltou mais rápido: é a que tem menos fila no caminho.
func _clock(sent: float, server: float) -> void:
	var local := Time.get_ticks_usec() / 1e6
	_pings.append(Vector2(local - sent, server - (sent + local) * 0.5))
	if _pings.size() > 12:
		_pings.pop_front()
	var best := _pings[0]
	for p in _pings:
		if p.x < best.x:
			best = p
	rtt = best.x
	_offset = best.y
