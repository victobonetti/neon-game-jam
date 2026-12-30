class_name PvpRoom
extends Node3D
## Uma sala do servidor (ADR-76, ADR-77, ADR-78): os lugares, a partida e a luta em si.
## Fluxo: ESPERA → CARTAS → CARREGANDO → LUTA → RESULTADO → CARTAS … → FIM (revanche).
##
## Relógio da luta: começa em 0 no "já!" e é o mesmo em todos os clientes. O árbitro roda um pouco
## atrás dele (`delay`), só o bastante para as fotos de todos já terem chegado: cada golpe é
## julgado com a posição de verdade de cada um naquele instante, e ninguém leva vantagem por ter a
## rede melhor.
##
## O lugar de cada um não muda durante a partida. Quem cai da conexão fica fora do round e volta no
## próximo; quem some de vez (`gone`) deixa o lugar vazio e os outros seguem, se ainda der jogo.

const Referee := preload("res://src/net/server_referee.gd")
const STATS := preload("res://src/vehicle/bike_stats_default.tres")
const DT_DUEL := 1.0 / 120.0
const DT_CROWD := 1.0 / 60.0  ## com mais gente, metade dos passos: o servidor é pequeno e os golpes são varridos entre um passo e outro
const MAX_STEPS := 30  ## passos por quadro, para o servidor atrasado não travar
const CARD_TIME := 15.0  ## s por carta a escolher; duas por round (ADR-154)
const OPENING_TIME := 35.0
const LOAD_TIME := 75.0
const COUNTDOWN := 3.0
const RESULT_TIME := 3.2
const RESULT_TIME_CROWD := 5.0  ## tem tabela de pontos para ler
const GRACE := 30.0  ## s para voltar depois de cair a conexão
const SILENCE := 6.0  ## s de luta sem foto: fora do round
static var zone_at := 50.0  ## s de luta até a zona começar a fechar (ADR-124)
const HUNT_EXTRA_TIME := 140.0  ## s a mais na caçada
const DONE_TIME := 90.0
const WAIT_TIME := 1200.0
## Skills (ADR-97): recarga e números no SkillCatalog, os mesmos do roguelike.
const FOCUS_GAP := 6.0  ## s de tempo normal entre duas paradas de tempo, de quem for
const PUBLIC_START := 10.0  ## s que a partida rápida espera por mais gente depois do 2º jogador
const SNAPSHOT_EVERY := 0.05
const MIN_DELAY := 0.03
const MAX_DELAY := 0.3

enum Phase { WAITING, CARDS, LOADING, PLAYING, RESULT, DONE }


class Seat:
	var nick := "PILOTO"
	var skill := SkillCatalog.TEMPO
	var kit := []  ## primária e secundária escolhidas (ADR-140)
	var bike := BikeCatalog.LEAO  ## ADR-189
	var token := ""
	var peer: Object = null  ## tem send_json(Dictionary) e send_bytes(PackedByteArray)
	var gone := false  ## não volta mais nesta partida
	var gone_at := 0.0
	var ready := false
	var rematch := false
	var late := 0.05  ## s: pior atraso recente das fotos
	var bot: PvpBot = null  ## joga sozinho (ADR-155)
	var thin := false  ## alterna as fotos repassadas quando há mais de dois

	func send(d: Dictionary) -> void:
		if peer != null:
			peer.call("send_json", d)


var code := ""
var mode := PvpMatch.DUEL
var public := false  ## partida rápida: qualquer um entra e começa sozinha
var best_of := 5
var train: MetroTrain  ## só na LINHA ZERO (ADR-164)
var rules_set := PvpRules.defaults()  ## mapas e regras do dono (ADR-104)
var by_hand := false  ## o duelo espera o dono apertar COMEÇAR, para dar tempo de acertar as regras
var seats: Array[Seat] = []  ## o primeiro é o dono da sala
var game: PvpMatch
var phase := Phase.WAITING
var deadline := INF
var start_at := INF
var dead := false  ## o servidor tira a sala
var now := 0.0

var track: RingTrack
var rules: JoustRules
var referee: Node
var bikes: Array[ServerBike] = []
var hunt: Hunt
var here: Array[bool] = []  ## quem joga este round
var fell_at: Array[float] = []
var killers: Array[int] = []
var t0 := 0.0
var t := 0.0
var dt := DT_DUEL
var delay := 0.08  ## s de verdade
var slow := SlowClock.new()
var focus: Array[float] = []  ## carga de cada um, 0 a 1
var _slow_by := -1
var _slow_free := 0.0  ## a partir de quando (desde o "já!") outro uso pode começar
var _live := false
var zone: ArenaZone
var _events: Array[Dictionary] = []  ## {e: [nome, args...], n: índices no começo, to: −1 ou só esse lugar, but: menos esse}
var _snapshot_left := 0.0
var _rng := RandomNumberGenerator.new()
var _orb := Vector2.INF  ## (s, x) da esfera na pista
var _orb_left := 0.0
var _crates := {}  ## número → posição no mundo
var _crate_left := 0.0
var _crate_id := 0


func _init() -> void:
	_rng.randomize()


func _exit_tree() -> void:
	_clear_round()


# --- Lugares ------------------------------------------------------------------------------------

func least() -> int:
	return PvpMatch.MODES[mode].min


func most() -> int:
	return PvpMatch.MODES[mode].max


func has_place() -> bool:
	return phase == Phase.WAITING and not dead and seats.size() - bots() < most()


func add_seat(nick: String, token: String, peer: Object, skill: StringName = SkillCatalog.TEMPO, kit: Array = [], bike: StringName = BikeCatalog.LEAO) -> Seat:
	var seat := Seat.new()
	seat.skill = skill
	seat.kit = kit
	seat.bike = BikeCatalog.clean(bike)
	seat.nick = _free_nick(nick)
	seat.token = token
	seat.peer = peer
	if seats.size() >= most():
		seats.pop_back()  # chegou gente: um bot dá o lugar
	seats.insert(people(), seat)  # os bots ficam no fim: o dono é sempre gente
	return seat


func bots() -> int:
	return seats.filter(func(s: Seat) -> bool: return s.bot != null).size()


## Gente que ainda está na partida.
func people() -> int:
	return seats.filter(func(s: Seat) -> bool: return s.bot == null and not s.gone).size()


## O dono pediu `count` bots: entram ou saem até ter essa quantidade, no que couber.
func set_bots(count: int) -> void:
	count = clampi(count, 0, most() - people())
	while bots() > count:
		seats.pop_back()
	while bots() < count:
		var seat := Seat.new()
		seat.bot = PvpBot.new()
		seat.bot.dress(seat)
		seat.peer = seat.bot
		seat.nick = _free_nick(PvpBot.NAMES[bots() % PvpBot.NAMES.size()])
		seats.append(seat)


## Dois com o mesmo nome confundem a tabela: o segundo ganha um número.
func _free_nick(nick: String) -> String:
	var name := nick
	var n := 2
	while seats.any(func(s: Seat) -> bool: return s.nick == name):
		name = "%s %d" % [nick.left(PvpWire.NICK_MAX - 2), n]
		n += 1
	return name


## Entrou ou saiu alguém da espera: avisa todos e vê se já dá para começar.
func waiting_changed(p_now: float) -> void:
	now = p_now
	if phase != Phase.WAITING or dead:
		return
	deadline = now + WAIT_TIME
	if (public or (mode == PvpMatch.DUEL and not by_hand)) and seats.size() == most():
		begin(now)
		return
	start_at = INF
	if public and seats.size() >= maxi(2, least()):
		start_at = now + PUBLIC_START
	for i in seats.size():
		_send_room(i)


func _send_room(i: int) -> void:
	seats[i].send({"m": "room", "code": code, "mode": str(mode), "best_of": best_of, "public": public, "host": i == 0 and not public,
			"players": seats.map(func(s: Seat) -> String: return s.nick), "bots": bots(), "you": i, "least": least(), "most": most(),
			"rules": rules_set, "by_hand": by_hand, "starts": -1.0 if start_at == INF else maxf(0.0, start_at - now)})


func seat_index(peer: Object) -> int:
	for i in seats.size():
		if seats[i].peer == peer and peer != null:
			return i
	return -1


func by_token(token: String) -> int:
	for i in seats.size():
		if token != "" and seats[i].token == token and not seats[i].gone:
			return i
	return -1


func connected() -> int:
	return seats.filter(func(s: Seat) -> bool: return s.peer != null).size()


func remaining() -> int:
	return seats.filter(func(s: Seat) -> bool: return not s.gone).size()


func _tell_others(i: int, d: Dictionary) -> void:
	for j in seats.size():
		if j != i:
			var out := d.duplicate()
			out["i"] = PvpWire.index_for(i, j)
			seats[j].send(out)


func begin(p_now: float) -> void:
	now = p_now
	start_at = INF
	seats = seats.filter(func(s: Seat) -> bool: return not s.gone)
	game = PvpMatch.new(best_of, -1, mode, seats.size(), rules_set)
	for i in seats.size():
		seats[i].rematch = false
		game.runs[i].start_as(seats[i].skill, seats[i].kit, seats[i].bike)
		_send_match(i)
	_open_cards()


## Uma lista por lugar na ordem em que `i` vê os jogadores: ele primeiro.
func _view(i: int, list: Array) -> Array:
	return PvpWire.view_order(i, seats.size()).map(func(k: int) -> Variant: return list[k])


func _send_match(i: int) -> void:
	seats[i].send({"m": "match", "mode": str(mode), "best_of": best_of, "rules": rules_set, "spin": true, "bots": bots(), "code": code, "token": seats[i].token,
			"players": _view(i, seats.map(func(s: Seat) -> String: return s.nick)),
			"online": _view(i, seats.map(func(s: Seat) -> bool: return s.peer != null)),
			"slots": PvpWire.view_order(i, seats.size()), "scores": _view(i, game.scores), "lives": game.lives, "stage": game.stage})


## A conexão caiu. Na luta, fica fora do round; depois tem `GRACE` s para voltar à partida.
func drop(i: int, p_now: float) -> void:
	now = p_now
	if phase == Phase.WAITING:
		_free_seat(i)
		return
	seats[i].peer = null
	seats[i].gone_at = now
	seats[i].ready = false
	if phase == Phase.DONE:
		_abandon(i)
		return
	_tell_others(i, {"m": "rival_offline", "grace": GRACE})
	if phase == Phase.PLAYING:
		_knock_out(i, "queda")


func _free_seat(i: int) -> void:
	seats.remove_at(i)
	if people() == 0:
		dead = true
	else:
		waiting_changed(now)


func rejoin(i: int, peer: Object, p_now: float) -> void:
	now = p_now
	seats[i].peer = peer
	_send_match(i)
	_tell_others(i, {"m": "rival_online"})
	match phase:
		Phase.CARDS:
			_send_cards(i)
		Phase.LOADING:
			if here[i]:
				_send_round(i)
			else:
				seats[i].send({"m": "wait"})
		Phase.PLAYING, Phase.RESULT:
			seats[i].send({"m": "wait"})
			for k in bikes.size():
				if bikes[k].eliminated:
					seats[i].send({"m": "ev", "l": [["down", PvpWire.index_for(k, i), PvpWire.pack(bikes[k].fall_push)]]})


## Saiu porque quis: na partida, não volta mais.
func leave(i: int, p_now: float) -> void:
	now = p_now
	if phase == Phase.WAITING:
		_free_seat(i)
		return
	seats[i].peer = null
	_abandon(i, "desistiu")


## O lugar fica vazio até o fim. Os outros seguem se ainda der jogo.
func _abandon(i: int, reason: String = "sumiu") -> void:
	if seats[i].gone:
		return
	seats[i].gone = true
	seats[i].peer = null
	_tell_others(i, {"m": "rival_left"})
	if people() == 0:
		dead = true
	elif phase == Phase.DONE:
		dead = dead or remaining() < least()
		_try_rematch()
	elif remaining() < least():
		_end_match(_last_one(), reason)
	elif phase == Phase.PLAYING:
		_knock_out(i, "queda")


func _last_one() -> int:
	for i in seats.size():
		if not seats[i].gone:
			return i
	return -1


# --- Mensagens do jogador -----------------------------------------------------------------------

func handle(i: int, msg: Dictionary, p_now: float) -> void:
	now = p_now
	match str(msg.get("m", "")):
		"start":
			if phase == Phase.WAITING and i == 0 and not public and seats.size() >= least():
				begin(now)
		"config":
			if phase == Phase.WAITING and i == 0 and not public:
				configure(msg)
				waiting_changed(now)
		"bots":
			if phase == Phase.WAITING and i == 0 and not public:
				set_bots(_int(msg.get("n")))
				waiting_changed(now)
		"lobby":
			_back_to_room(i)
		"pick":
			if phase == Phase.CARDS and game.pick(i, _int(msg.get("i"))):
				for k in seats.size():
					_send_cards(k)
				_try_open()
		"reroll":
			if phase == Phase.CARDS and game.reroll(i, _int(msg.get("i"))):
				_send_cards(i)
		"ready":
			if phase == Phase.LOADING and here[i] and _int(msg.get("n")) == game.round_index:
				seats[i].ready = true
				_try_go()
		"skill":
			if phase == Phase.WAITING or phase == Phase.DONE:  # no fim, vale para a revanche
				seats[i].skill = SkillCatalog.clean(msg.get("skill", ""))
				seats[i].kit = SkillCatalog.clean_kit(seats[i].skill, msg.get("kit"))
				seats[i].bike = BikeCatalog.clean(msg.get("bike"))
			else:
				_use_skill(i)
		"rematch":
			if phase == Phase.DONE:
				seats[i].rematch = true
				_tell_others(i, {"m": "rematch_wanted"})
				_try_rematch()


## O dono mudou as regras. `best_of` sozinho é de quem ainda está na versão anterior.
func configure(msg: Dictionary) -> void:
	if msg.get("rules") is Dictionary:
		rules_set = PvpRules.clean(msg.rules)
		best_of = PvpRules.value(rules_set, &"rounds")
	elif PvpMatch.BEST_OF.has(_int(msg.get("best_of"))):
		best_of = _int(msg.best_of)
		rules_set.rounds = PvpRules.rounds_index(best_of)


## O dono é o primeiro lugar que ainda tem gente.
func _host() -> int:
	if not public:
		for i in seats.size():
			if not seats[i].gone and seats[i].bot == null:
				return i
	return -1


## Fim de partida: o dono leva todos de volta à sala, para mudar mapas e regras (ADR-104).
func _back_to_room(i: int) -> void:
	if phase != Phase.DONE or dead or i != _host():
		return
	_clear_round()
	phase = Phase.WAITING
	seats = seats.filter(func(s: Seat) -> bool: return not s.gone and s.peer != null)
	waiting_changed(now)


func _try_rematch() -> void:
	if phase == Phase.DONE and not dead and seats.all(func(s: Seat) -> bool: return s.gone or s.rematch):
		begin(now)


static func _int(v: Variant) -> int:
	return int(v) if v is float or v is int else -1


func sample(i: int, data: PackedByteArray, p_now: float) -> bool:
	if phase != Phase.PLAYING or i >= bikes.size() or bikes[i].eliminated:
		return true
	var p := BikeSample.read(data)
	var real := p_now - t0
	var at := slow.at(real)
	if p == null or not bikes[i].receive(p, at):
		return false
	var seat := seats[i]
	seat.late = clampf(maxf(seat.late, real - slow.real_of(p.t, real)), 0.0, MAX_DELAY)
	# Com mais gente, metade das fotos basta para ver os outros; as que trazem acontecimento vão todas.
	seat.thin = not seat.thin and seats.size() > 2
	if seat.thin and p.events == 0:
		return true
	for j in seats.size():
		if j != i and seats[j].peer != null:
			seats[j].peer.call("send_bytes", PvpWire.write_relay(PvpWire.index_for(i, j), data))
	return true


# --- Relógio da sala ----------------------------------------------------------------------------

func tick(p_now: float, real_dt: float) -> void:
	now = p_now
	if phase == Phase.CARDS:
		for i in seats.size():
			if seats[i].bot != null and phase == Phase.CARDS:
				seats[i].bot.choose_cards(self, i, now)
	if phase != Phase.WAITING and phase != Phase.DONE:
		for i in seats.size():
			if seats[i].peer == null and not seats[i].gone and now - seats[i].gone_at > GRACE:
				_abandon(i)
				if dead or phase == Phase.DONE:
					return
	match phase:
		Phase.PLAYING:
			_play(real_dt)
			return
		Phase.CARDS:
			_try_open()
			return
		Phase.LOADING:
			_try_go()
			return
		Phase.WAITING:
			if now >= start_at:
				begin(now)
				return
	if now < deadline:
		return
	if phase == Phase.RESULT:
		if game.is_over():
			_end_match(game.winner(), "placar")
		else:
			_open_cards()
		return
	for seat in seats:
		seat.send({"m": "closed"})
	dead = true


func _open_cards() -> void:
	_clear_round()
	phase = Phase.CARDS
	deadline = now + maxf(OPENING_TIME if game.round_index == 0 else 20.0, CARD_TIME * game.picks_after_open())
	game.open_cards()
	for i in seats.size():
		_send_cards(i)
		if seats[i].bot != null:
			seats[i].bot.open_cards(now)


func _send_cards(i: int) -> void:
	seats[i].send({"m": "cards", "round": game.round_index, "map": str(game.map_id()), "me": game.runs[i].state(true),
			"others": _view(i, game.runs.map(func(r: PvpRun) -> Dictionary: return r.state(false))).slice(1),
			"picks": _view(i, game.picks_left), "left": maxf(0.0, deadline - now), "scores": _view(i, game.scores),
			"bonus": game.bonus[i], "match_point": game.is_match_point(), "stage": game.stage, "lives": game.lives,
			"bosses": game.bosses().map(func(b: StringName) -> String: return str(b))})


## Todos escolheram (ou acabou o tempo) e há gente para jogar.
func _try_open() -> void:
	if connected() < least():
		return
	var done := true
	for i in seats.size():
		done = done and (seats[i].peer == null or game.picks_left[i] <= 0)
	if done or now >= deadline:
		game.pick_for_absent()
		_open_round()


func _spawn(i: int) -> Array:
	var length := track.length()
	if mode == PvpMatch.HUNT:
		return [track.wrap_s(-7.0 * i), [-3.0, 1.0, -5.0, 3.0][i], 1]
	if seats.size() == 2:
		return [0.0, -3.0, 1] if i == 0 else [length * 0.42, 3.0, -1]
	return [length * i / seats.size(), -3.0 if i % 2 == 0 else 3.0, 1 if i % 2 == 0 else -1]


func _open_round() -> void:
	phase = Phase.LOADING
	deadline = now + LOAD_TIME
	_clear_round()
	track = TrackOf.map(game.map_id())
	rules = PvpRun.base_rules(mode)
	referee = Referee.new()
	referee.set("rules", rules)
	here.clear()
	fell_at.clear()
	killers.clear()
	for i in seats.size():
		var bike := ServerBike.new()
		bike.setup(track, STATS, rules, game.runs[i], _spawn(i))
		add_child(bike)
		bikes.append(bike)
		var f: Object = referee.get("fighters")[int(referee.call("add_fighter", bike, Color.WHITE))]
		game.runs[i].apply_to_fighter(f)
		f.set("rider", game.runs[i].stats.max_rider)
		f.set("machine", game.runs[i].stats.max_machine)
		f.set("fire_owned", game.runs[i].weapons.has(WeaponCatalog.FIRE))
		AimHelp.apply(f, true)
		if mode != PvpMatch.HUNT:
			f.set("dmg_out", float(f.get("dmg_out")) * float(PvpRules.value(rules_set, &"damage")))
		if mode == PvpMatch.HUNT:
			f.set("side", 0)
			f.set("assist_in", AimHelp.DAMAGE_IN)  # contra os rivais da casa, como na campanha
		seats[i].ready = false
		seats[i].late = 0.06
		here.append(seats[i].peer != null)
		fell_at.append(INF if here[i] else -1.0)
		killers.append(-1)
		if not here[i]:
			_sit_out(i)
	for name: StringName in PvpWire.RELAYED:
		referee.connect(name, _recorder(name))
	referee.connect("boost_changed", func(i: int, on: bool) -> void:
		if on:
			_push(["boost", i, snappedf(float(referee.get("fighters")[i].get("boost_until")) - t, 0.01)], 1))
	referee.connect("eliminated", _on_eliminated)
	referee.connect("charged", _add_focus)
	referee.connect("skill_used", func(i: int, id: StringName, until: float) -> void: _push(["skill", i, str(id), snappedf(until, 0.001)], 1))
	referee.connect("dragged", func(i: int, rate: float, until: float) -> void: _push(["drag", i, rate, snappedf(until, 0.001)], 1))
	referee.connect("guard_opened", func(i: int, until: float, mult: float) -> void: _push(["open", i, snappedf(until, 0.001), mult], 1))
	referee.connect("drone_launched", func(i: int, id: int, s: float, x: float, high: float, way: int) -> void:
		_push(["drone", i, id, snappedf(s, 0.01), snappedf(x, 0.01), snappedf(high, 0.01), way, snappedf(t, 0.001)], 1))
	t = 0.0
	dt = DT_DUEL if mode == PvpMatch.DUEL else DT_CROWD
	delay = 0.08
	_live = false
	slow.reset()
	_slow_by = -1
	_slow_free = 0.0
	focus.resize(seats.size())
	for i in seats.size():
		focus[i] = SkillCatalog.start_charge(game.runs[i].perks())
	zone = ArenaZone.make(snappedf(_rng.randf() * track.length(), 0.01), track.length(),
			zone_at + HUNT_EXTRA_TIME if mode == PvpMatch.HUNT else zone_at * float(PvpRules.value(rules_set, &"time")))
	train = MetroTrain.make(_rng.randi() & 0xffffff) if track is MetroTrack else null
	referee.set("train", train)
	_events.clear()
	_orb = Vector2.INF
	_orb_left = rules.orb_first_delay / _boost_rate()
	_crates.clear()
	_crate_left = 4.0
	if mode == PvpMatch.HUNT:
		hunt = Hunt.new(self)
		hunt.open(game.bosses(), game.boss_health(), game.boss_damage())
	for i in seats.size():
		if here[i]:
			_send_round(i)
		if seats[i].bot != null:
			seats[i].bot.enter(self, i)
			seats[i].ready = true


func _sit_out(i: int) -> void:
	var f: Object = referee.get("fighters")[i]
	f.set("down", true)
	bikes[i].fall(Vector3.ZERO)


func _on_eliminated(i: int) -> void:
	var push: Vector3 = referee.get("fighters")[i].get("fall_push")
	_push(["down", i, PvpWire.pack(push)], 1)
	if i < fell_at.size():
		fell_at[i] = t
		killers[i] = int(referee.get("fighters")[i].get("last_hit_by"))


## Tira do round quem perdeu a conexão ou parou de mandar fotos.
func _knock_out(i: int, reason: String) -> void:
	if i >= bikes.size() or bikes[i].eliminated:
		return
	_sit_out(i)
	_on_eliminated(i)
	if referee.call("_is_over"):
		_finish(reason)


## Um ouvinte por aviso do árbitro: guarda [nome, args...] já em formato de rede.
func _recorder(name: StringName) -> Callable:
	return func(a: Variant, b: Variant = null, c: Variant = null, d: Variant = null) -> void:
		var out: Array = [str(name)]
		for v: Variant in [a, b, c, d]:
			if v != null:
				out.append(PvpWire.pack(v))
		if name == &"exploded":
			out.append(snappedf(float(referee.get("last_blast_radius")), 0.1))
		_push(out, PvpWire.RELAYED[name])


func _push(event: Array, indices: int, to: int = -1, but: int = -1) -> void:
	_events.append({"e": event, "n": indices, "to": to, "but": but})


func _send_round(i: int) -> void:
	seats[i].send({"m": "round", "n": game.round_index, "map": str(game.map_id()), "spawns": _view(i, range(seats.size()).map(_spawn)),
			"runs": _view(i, game.runs.map(func(r: PvpRun) -> Dictionary: return r.state(false))), "here": _view(i, here),
			"bots": hunt.roster() if hunt != null else [], "scores": _view(i, game.scores), "match_point": game.is_match_point(),
			"stage": game.stage, "lives": game.lives, "crown": PvpWire.index_for(game.leader(), i), "zone": [zone.center, zone.begins], "train": train.seed_value if train != null else 0})


func _try_go() -> void:
	if now >= deadline:
		for i in seats.size():
			if here[i] and not seats[i].ready and not seats[i].gone:
				seats[i].send({"m": "closed"})
				_abandon(i)
				if dead or phase != Phase.LOADING:
					return
	if connected() < least():
		return
	for i in seats.size():
		if here[i] and seats[i].peer != null and not seats[i].ready:
			return
	_go()


func _go() -> void:
	phase = Phase.PLAYING
	deadline = INF
	t0 = now + COUNTDOWN
	for i in seats.size():
		if here[i] and seats[i].ready:
			seats[i].send({"m": "go", "t0": t0})
			_send_focus(i)
		elif here[i]:
			here[i] = false
			_sit_out(i)
			_on_eliminated(i)
			fell_at[i] = -1.0


func _clear_round() -> void:
	if hunt != null:
		hunt.close()
		hunt = null
	for b in bikes:
		b.queue_free()
	bikes.clear()
	if referee != null:
		referee.free()
		referee = null


# --- A luta -------------------------------------------------------------------------------------

func _play(real_dt: float) -> void:
	var real := now - t0
	if real < 0.0:
		return
	for i in focus.size():
		focus[i] = minf(1.0, focus[i] + real_dt / _recharge(i))
	referee.set("slow_by", _slow_by if slow.active(real) else -1)
	if not _live:
		_live = true
		for i in bikes.size():
			if game.runs[i].perks().has(&"largada"):
				referee.call("grant_boost", i)
	var worst := 0.0
	for i in seats.size():
		if not bikes[i].eliminated:
			worst = maxf(worst, seats[i].late)
		seats[i].late = maxf(0.0, seats[i].late - 0.02 * real_dt)
	var want := clampf(worst + 0.02, MIN_DELAY, MAX_DELAY)
	delay = minf(want, delay + 0.25 * real_dt) if want > delay else maxf(want, delay - 0.04 * real_dt)
	for seat in seats:
		if seat.bot != null:
			seat.bot.play(slow.at(real))
	var steps := 0
	var until := slow.at(real - delay)
	while t + dt <= until and steps < MAX_STEPS and not bool(referee.get("over")):
		steps += 1
		t += dt
		_step()
	if hunt != null:
		hunt.send()
	_snapshot_left -= real_dt
	if not _events.is_empty() or _snapshot_left <= 0.0:
		_flush()
	if bool(referee.get("over")):
		_finish("luta")
		return
	for i in bikes.size():
		if not bikes[i].eliminated and slow.at(real) - maxf(bikes[i].last_t, 0.0) > SILENCE:
			_knock_out(i, "parou")
			if phase != Phase.PLAYING:
				return


func skills_on() -> bool:
	return mode == PvpMatch.HUNT or bool(PvpRules.value(rules_set, &"skill"))


func _recharge(i: int) -> float:
	return SkillCatalog.recharge(game.runs[i].skill, float(game.runs[i].stats.skill_recharge))


## Apertou o botão da skill (ADR-97). A parada de tempo começa daqui a um instante, para o aviso chegar a
## todos antes; as outras, no próximo passo.
func _use_skill(i: int) -> void:
	var real := now - t0
	if phase != Phase.PLAYING or real < 0.0 or bikes[i].eliminated or bool(referee.get("over")):
		return
	if not skills_on():
		return
	var run := game.runs[i]
	var cost := float(run.stats.skill_cost)
	var stops := run.skill == SkillCatalog.TEMPO
	if focus[i] < cost - 0.03 or (stops and real < _slow_free) or bool(referee.call("skill_active", i)):
		_send_focus(i)  # os relógios divergiram um pouco: acerta o mostrador dele
		return
	focus[i] = maxf(0.0, focus[i] - cost)
	if not stops:
		referee.call("cast", i)
		_send_focus(i)
		return
	var at := real + clampf(delay, 0.06, 0.2)
	var hold := SlowClock.HOLD * SkillCatalog.slow_stretch(run.perks())
	slow.begin(at, hold)
	_slow_by = i
	_slow_free = slow.last_end() + FOCUS_GAP
	for j in seats.size():
		seats[j].send({"m": "slow", "i": PvpWire.index_for(i, j), "at": at, "hold": hold, "free": _slow_free})
	_send_focus(i)


func _add_focus(i: int, amount: float) -> void:
	if i < focus.size() and amount > 0.0:
		focus[i] = minf(1.0, focus[i] + amount)
		_send_focus(i)


func _send_focus(i: int) -> void:
	seats[i].send({"m": "focus", "v": focus[i], "at": maxf(0.0, now - t0), "cost": game.runs[i].stats.skill_cost, "full": _recharge(i)})


func _step() -> void:
	var fighters: Array = referee.get("fighters")
	for i in bikes.size():
		var bike := bikes[i]
		if bike.eliminated:
			continue
		var f: Object = fighters[i]
		bike.advance(t, dt)
		if bike.swapped and f.call("has_perk", &"troca_rapida"):
			f.set("swap_until", t + 3.0)
		(referee.get("fighters")[i] as Object).set("aim_locked", bike.aim_locked)
		for shot in bike.ready_shots:
			_fire(i, shot)
	if hunt != null:
		hunt.step(dt)
	referee.call("step", dt)
	_step_pickups()
	_step_zone(fighters)
	for i in bikes.size():
		for kick in bikes[i].sim.kicks:
			_push(["kick", i, kick.map(PvpWire.pack)], 1, i)
		bikes[i].sim.kicks.clear()
		for hit in bikes[i].impacts:
			_push(["impact", i, PvpWire.pack(hit[0]), PvpWire.pack(hit[1])], 1)
		bikes[i].impacts.clear()


func _fire(i: int, shot: Dictionary) -> void:
	var origin: Vector3 = shot.origin
	var dir: Vector3 = shot.dir
	match int(shot.kind):
		BikeSample.Shot.ROCKET:
			referee.call("fire_rocket", i, origin, dir)
		BikeSample.Shot.WAVE:
			for d in wave_fan(dir, bikes[i].sim.surface_up()):
				referee.call("fire", i, origin, d, shot.damage, WeaponCatalog.SWORD, true)
		BikeSample.Shot.SHOTGUN, BikeSample.Shot.SHOTGUN_AIR:
			referee.call("fire_volley", i, origin, dir, shot.damage)
		BikeSample.Shot.SHIELD:
			referee.call("throw_shield", i, origin, dir, shot.damage)
		BikeSample.Shot.NUKE:
			referee.call("call_nuke", i, origin)
		BikeSample.Shot.FLASH:
			(referee.call("gadgets") as Gadgets).throw_flash(i, origin, dir)
		BikeSample.Shot.BOLT:
			referee.call("fire", i, origin, dir, shot.damage, WeaponCatalog.CROSSBOW)
		BikeSample.Shot.DRONE:
			(referee.call("gadgets") as Gadgets).launch(i, origin, dir)
		BikeSample.Shot.MACHINE_GUN:
			referee.call("fire", i, origin, dir, shot.damage, WeaponCatalog.MACHINE_GUN)
		_:
			referee.call("fire", i, origin, dir, shot.damage)
	_push(["shot", i, int(shot.kind), PvpWire.pack(origin), [snappedf(dir.x, 0.0001), snappedf(dir.y, 0.0001), snappedf(dir.z, 0.0001)], snappedf(t, 0.001), snappedf(shot.damage, 0.01)], 1, -1, i)


## ONDA CORTANTE (ADR-73): 7 riscos de luz em leque.
static func wave_fan(dir: Vector3, up: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in 7:
		out.append(dir.rotated(up, deg_to_rad((k - 3) * 3.0)))
	return out


## Quantas vezes mais esferas de boost aparecem; quase zero = nenhuma.
func _boost_rate() -> float:
	return maxf(1e-6, float(PvpRules.value(rules_set, &"boost"))) if mode != PvpMatch.HUNT else 1.0


## Esfera de boost e caixas de munição: uma só pista, quem chegar primeiro leva.
func _step_pickups() -> void:
	var fighters: Array = referee.get("fighters")
	if _orb == Vector2.INF:
		_orb_left -= dt
		if _orb_left <= 0.0:
			var orb_s := zone.inside(_far_s(), t)
			_orb = Vector2(orb_s, track.item_x(orb_s, _rng, 0.55))
			_push(["orb", snappedf(_orb.x, 0.01), snappedf(_orb.y, 0.01)], 0)
	else:
		var at := track.to_world(_orb.x, _orb.y) + track.surface_normal(_orb.x, _orb.y) * 1.3
		for i in bikes.size():
			var reach := rules.orb_pickup_radius * (2.0 if fighters[i].has_perk(&"ima") else 1.0)
			if not fighters[i].down and (bikes[i].sim.pose() * Vector3(0, 1, 0)).distance_to(at) < reach:
				_orb = Vector2.INF
				_orb_left = rules.orb_respawn / _boost_rate() * (0.5 if game.runs.any(func(r: PvpRun) -> bool: return r.perks().has(&"ima")) else 1.0)
				_push(["orb_taken", i], 1)
				referee.call("grant_boost", i)
				break
	var heavy: Array[int] = []
	for i in bikes.size():
		if bikes[i].has_heavy() and not fighters[i].down:
			heavy.append(i)
	if heavy.is_empty():
		return
	_crate_left -= dt
	var most := 0
	var every := INF
	for i in heavy:
		var own := bikes[i].rules_of(game.runs[i].weapon_in(WeaponCatalog.HEAVY))
		most += own.crate_max
		every = minf(every, own.crate_every)
	if _crate_left <= 0.0 and _crates.size() < most:
		_crate_left = every / heavy.size()
		var owner := bikes[heavy[_rng.randi() % heavy.size()]].sim
		var s_at := zone.inside(owner.s + _rng.randf_range(60.0, 200.0) * owner.direction, t)
		var x_at := _rng.randf_range(-0.6, 0.5) * track.half_width
		_crate_id += 1
		_crates[_crate_id] = track.to_world(s_at, x_at) + track.surface_normal(s_at, x_at)
		_push(["crate", _crate_id, PvpWire.pack(_crates[_crate_id])], 0)
	for id: int in _crates.keys():
		for i in heavy:
			if (bikes[i].sim.world_position() + bikes[i].sim.world_up() * 0.9).distance_to(_crates[id]) < rules.crate_radius and bikes[i].take_crate():
				if fighters[i].has_perk(&"intendente"):
					fighters[i].heal(0.0, 10.0)
				_push(["crate_taken", i, id], 1)
				_crates.erase(id)
				break


## Um ponto da pista longe de todos.
func _far_s() -> float:
	var best := 0.0
	var best_d := -1.0
	for k in 12:
		var s_at := _rng.randf() * track.length()
		var d := INF
		for b in bikes:
			if not b.eliminated:
				d = minf(d, absf(wrapf(s_at - b.sim.s, -track.length() * 0.5, track.length() * 0.5)))
		if d > best_d:
			best_d = d
			best = s_at
	return best


## Fora da zona a tempestade fere. Na caçada ela começa bem mais tarde e só pega os jogadores.
func _step_zone(fighters: Array) -> void:
	for i in bikes.size():
		var f: Object = fighters[i]
		if not bikes[i].eliminated and zone.outside(bikes[i].sim.s, t):
			f.set("rider", float(f.get("rider")) - float(f.get("max_rider")) * zone.hurt(t) * dt)


func _flush() -> void:
	_snapshot_left = SNAPSHOT_EVERY
	for i in seats.size():
		if seats[i].peer == null:
			continue
		seats[i].peer.call("send_bytes", PvpWire.write_snapshot(referee.get("fighters"), t, delay, i, seats.size()))
		var list := []
		for e in _events:
			if (e.to == -1 or e.to == i) and e.but != i:
				list.append(PvpWire.seen_by(e.e, i, e.n))
		if not list.is_empty():
			seats[i].send({"m": "ev", "l": list})
	_events.clear()


## O round acabou: conta os pontos e avisa.
func _finish(reason: String) -> void:
	if phase != Phase.PLAYING:
		return
	_flush()
	var up: Array[int] = []
	for i in bikes.size():
		if here[i] and not bikes[i].eliminated:
			up.append(i)
	var dealt := range(seats.size()).map(func(i: int) -> float: return referee.get("dealt").get(i, 0.0))
	var top := -1
	match mode:
		PvpMatch.HUNT:
			top = 0 if not up.is_empty() else -1
			game.finish_hunt(not up.is_empty(), hunt.killers(seats.size()), dealt)
		PvpMatch.ARENA:
			top = up[0] if up.size() == 1 else -1
			game.finish_arena(fell_at, killers, dealt, here)
		_:
			top = up[0] if up.size() == 1 else -1
			game.finish_round(top)
	phase = Phase.RESULT
	deadline = now + (RESULT_TIME if mode == PvpMatch.DUEL else RESULT_TIME_CROWD)
	for i in seats.size():
		seats[i].send({"m": "round_end", "winner": 0 if mode == PvpMatch.HUNT and top == 0 else PvpWire.index_for(top, i), "reason": reason,
				"scores": _view(i, game.scores), "gain": _view(i, game.last_gain), "lives": game.lives, "stage": game.stage})


func _end_match(winner: int, reason: String) -> void:
	_clear_round()
	phase = Phase.DONE
	deadline = now + DONE_TIME
	var ranks := game.ranking()
	for i in seats.size():
		seats[i].rematch = seats[i].bot != null
		seats[i].send({"m": "match_end", "winner": winner if mode == PvpMatch.HUNT else PvpWire.index_for(winner, i), "reason": reason,
				"scores": _view(i, game.scores), "kills": _view(i, game.kills), "damage": _view(i, game.damage.map(roundi)),
				"ranks": ranks.map(func(k: int) -> int: return PvpWire.index_for(k, i)), "stage": game.stage, "lives": game.lives, "host": i == _host()})
	# Quem saiu da conexão agora não volta: a revanche é com quem está.
	for i in seats.size():
		if seats[i].peer == null:
			seats[i].gone = true
	if remaining() < least():
		dead = true
