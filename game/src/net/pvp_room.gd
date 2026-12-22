class_name PvpRoom
extends Node3D
## Uma sala do servidor (ADR-76, ADR-77): dois lugares, a partida melhor de X e a luta em si.
## Fluxo: ESPERA → CARTAS → CARREGANDO → LUTA → RESULTADO → CARTAS … → FIM (revanche).
##
## Relógio da luta: começa em 0 no "já!" e é o mesmo nos dois clientes. O árbitro roda um pouco
## atrás dele (`delay`), só o bastante para as fotos dos dois já terem chegado: cada golpe é
## julgado com a posição de verdade de cada um naquele instante, e nenhum dos lados leva
## vantagem por ter a rede melhor.

const Referee := preload("res://src/net/server_referee.gd")
const STATS := preload("res://src/vehicle/bike_stats_default.tres")
const DT := 1.0 / 120.0
const MAX_STEPS := 30  ## passos por quadro, para o servidor atrasado não travar
const CARD_TIME := 35.0
const OPENING_TIME := 60.0
const LOAD_TIME := 75.0
const COUNTDOWN := 3.6
const RESULT_TIME := 4.5
const GRACE := 30.0  ## s para voltar depois de cair a conexão
const SILENCE := 6.0  ## s de luta sem foto: perdeu o round
static var sudden_at := 100.0  ## s de luta até a arena começar a machucar os dois
const SUDDEN_RATE := 0.02  ## fração da vida por s, subindo com o tempo
const DONE_TIME := 90.0
const WAIT_TIME := 1200.0
const SNAPSHOT_EVERY := 0.05
const MIN_DELAY := 0.03
const MAX_DELAY := 0.3

enum Phase { WAITING, CARDS, LOADING, PLAYING, RESULT, DONE }


class Seat:
	var nick := "PILOTO"
	var token := ""
	var peer: Object = null  ## tem send_json(Dictionary) e send_bytes(PackedByteArray)
	var gone_at := 0.0
	var ready := false
	var rematch := false
	var late := 0.05  ## s: pior atraso recente das fotos

	func send(d: Dictionary) -> void:
		if peer != null:
			peer.call("send_json", d)


var code := ""
var best_of := 5
var seats: Array[Seat] = []
var game: PvpMatch
var phase := Phase.WAITING
var deadline := INF
var dead := false  ## o servidor tira a sala
var now := 0.0

var track: RingTrack
var rules: JoustRules
var referee: Node
var bikes: Array[ServerBike] = []
var t0 := 0.0
var t := 0.0
var delay := 0.08
var _live := false
var _sudden := false
var _events: Array[Dictionary] = []  ## {e: [nome, args...], n: índices no começo, to: −1 ou o lugar}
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

func add_seat(nick: String, token: String, peer: Object) -> Seat:
	var seat := Seat.new()
	seat.nick = nick
	seat.token = token
	seat.peer = peer
	seats.append(seat)
	return seat


func seat_index(peer: Object) -> int:
	for i in seats.size():
		if seats[i].peer == peer and peer != null:
			return i
	return -1


func by_token(token: String) -> int:
	for i in seats.size():
		if token != "" and seats[i].token == token:
			return i
	return -1


func begin(p_now: float) -> void:
	now = p_now
	game = PvpMatch.new(best_of)
	for i in seats.size():
		seats[i].rematch = false
		_send_match(i)
	_open_cards()


func _send_match(i: int) -> void:
	seats[i].send({"m": "match", "best_of": best_of, "code": code, "token": seats[i].token, "me": seats[i].nick, "rival": seats[1 - i].nick,
			"scores": _scores(i)})


func _scores(i: int) -> Array:
	return [game.scores[i], game.scores[1 - i]]


## A conexão caiu. Na luta, perde o round; depois tem `GRACE` s para voltar à partida.
func drop(i: int, p_now: float) -> void:
	now = p_now
	seats[i].peer = null
	seats[i].gone_at = now
	seats[i].ready = false
	if phase == Phase.WAITING or seats.size() < 2:
		dead = true
		return
	if phase == Phase.DONE:
		seats[1 - i].send({"m": "rival_left"})
		dead = true
		return
	seats[1 - i].send({"m": "rival_offline", "grace": GRACE})
	if phase == Phase.PLAYING:
		_end_round(1 - i, "queda")


func rejoin(i: int, peer: Object, p_now: float) -> void:
	now = p_now
	seats[i].peer = peer
	_send_match(i)
	seats[1 - i].send({"m": "rival_online"})
	match phase:
		Phase.CARDS:
			_send_cards(i)
		Phase.LOADING:
			_send_round(i)


## Saiu porque quis: entrega a partida.
func leave(i: int, p_now: float) -> void:
	now = p_now
	if phase == Phase.WAITING or seats.size() < 2:
		dead = true
	elif phase == Phase.DONE:
		seats[1 - i].send({"m": "rival_left"})
		dead = true
	else:
		seats[i].peer = null
		_end_match(1 - i, "desistiu")
		dead = true


# --- Mensagens do jogador -----------------------------------------------------------------------

func handle(i: int, msg: Dictionary, p_now: float) -> void:
	now = p_now
	match str(msg.get("m", "")):
		"pick":
			if phase == Phase.CARDS and game.pick(i, _int(msg.get("i"))):
				_send_cards(i)
				_send_cards(1 - i)
				if game.cards_done():
					_open_round()
		"reroll":
			if phase == Phase.CARDS and game.reroll(i, _int(msg.get("i"))):
				_send_cards(i)
		"ready":
			if phase == Phase.LOADING and _int(msg.get("n")) == game.round_index:
				seats[i].ready = true
				if seats[0].ready and seats[1].ready:
					_go()
		"rematch":
			if phase == Phase.DONE:
				seats[i].rematch = true
				seats[1 - i].send({"m": "rematch_wanted"})
				if seats[0].rematch and seats[1].rematch:
					begin(now)


static func _int(v: Variant) -> int:
	return int(v) if v is float or v is int else -1


func sample(i: int, data: PackedByteArray, p_now: float) -> bool:
	if phase != Phase.PLAYING or bikes.size() < 2:
		return true
	var p := BikeSample.read(data)
	var at := p_now - t0
	if p == null or not bikes[i].receive(p, at):
		return false
	seats[i].late = clampf(maxf(seats[i].late, at - p.t), 0.0, MAX_DELAY)
	var other := seats[1 - i].peer
	if other != null:
		other.call("send_bytes", data)
	return true


# --- Relógio da sala ----------------------------------------------------------------------------

func tick(p_now: float, real_dt: float) -> void:
	now = p_now
	if phase != Phase.WAITING and phase != Phase.DONE:
		for i in seats.size():
			if seats[i].peer == null and now - seats[i].gone_at > GRACE:
				if seats[1 - i].peer == null:
					dead = true
				else:
					_end_match(1 - i, "sumiu")
				return
	if phase == Phase.PLAYING:
		_play(real_dt)
		return
	if now < deadline:
		return
	match phase:
		Phase.CARDS:
			game.pick_for_absent()
			_open_round()
		Phase.LOADING:
			for i in 2:
				if not seats[i].ready:
					_end_match(1 - i, "sumiu")
					return
		Phase.RESULT:
			if game.winner() >= 0:
				_end_match(game.winner(), "placar")
			else:
				_open_cards()
		_:
			for seat in seats:
				seat.send({"m": "closed"})
			dead = true


func _open_cards() -> void:
	_clear_round()
	phase = Phase.CARDS
	deadline = now + (OPENING_TIME if game.round_index == 0 else CARD_TIME)
	game.open_cards()
	for i in 2:
		_send_cards(i)


func _send_cards(i: int) -> void:
	seats[i].send({"m": "cards", "round": game.round_index, "map": str(game.map_id()), "me": game.runs[i].state(true), "rival": game.runs[1 - i].state(false),
			"picks": game.picks_left[i], "rival_picks": game.picks_left[1 - i], "left": maxf(0.0, deadline - now), "scores": _scores(i),
			"bonus": game.last_loser == i, "match_point": game.is_match_point()})


func _spawn(i: int) -> Array:
	return [0.0, -3.0, 1] if i == 0 else [track.length() * 0.42, 3.0, -1]


func _open_round() -> void:
	phase = Phase.LOADING
	deadline = now + LOAD_TIME
	_clear_round()
	match game.map_id():
		&"serra":
			track = SerraTrack.new()
		&"brejo":
			track = BrejoTrack.new()
		_:
			track = RingTrack.new()
	rules = PvpRun.base_rules()
	referee = Referee.new()
	referee.set("rules", rules)
	for i in 2:
		var bike := ServerBike.new()
		bike.setup(track, STATS, rules, game.runs[i], _spawn(i))
		add_child(bike)
		bikes.append(bike)
		var f: Object = referee.get("fighters")[int(referee.call("add_fighter", bike, Color.WHITE))]
		game.runs[i].apply_to_fighter(f)
		f.set("rider", game.runs[i].stats.max_rider)
		f.set("machine", game.runs[i].stats.max_machine)
		f.set("fire_owned", game.runs[i].weapons.has(WeaponCatalog.FIRE))
		seats[i].ready = false
		seats[i].late = 0.06
	for name: StringName in PvpWire.RELAYED:
		referee.connect(name, _recorder(name))
	referee.connect("boost_changed", func(i: int, on: bool) -> void:
		if on:
			_push(["boost", i, snappedf(float(referee.get("fighters")[i].get("boost_until")) - t, 0.01)], 1))
	referee.connect("eliminated", func(i: int) -> void:
		_push(["down", i, PvpWire.pack(bikes[i].fall_push)], 1))
	t = 0.0
	delay = 0.08
	_live = false
	_sudden = false
	_events.clear()
	_orb = Vector2.INF
	_orb_left = rules.orb_first_delay
	_crates.clear()
	_crate_left = 4.0
	for i in 2:
		_send_round(i)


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


func _push(event: Array, indices: int, to: int = -1) -> void:
	_events.append({"e": event, "n": indices, "to": to})


func _send_round(i: int) -> void:
	seats[i].send({"m": "round", "n": game.round_index, "map": str(game.map_id()), "spawn": _spawn(i), "rival_spawn": _spawn(1 - i),
			"me": game.runs[i].state(false), "rival": game.runs[1 - i].state(false), "scores": _scores(i), "match_point": game.is_match_point()})


func _go() -> void:
	phase = Phase.PLAYING
	deadline = INF
	t0 = now + COUNTDOWN
	for seat in seats:
		seat.send({"m": "go", "t0": t0})


func _clear_round() -> void:
	for b in bikes:
		b.queue_free()
	bikes.clear()
	if referee != null:
		referee.free()
		referee = null


# --- A luta -------------------------------------------------------------------------------------

func _play(real_dt: float) -> void:
	var at := now - t0
	if at < 0.0:
		return
	if not _live:
		_live = true
		for i in 2:
			if game.runs[i].perks().has(&"largada"):
				referee.call("grant_boost", i)
	var worst := maxf(seats[0].late, seats[1].late) + 0.02
	for seat in seats:
		seat.late = maxf(0.0, seat.late - 0.02 * real_dt)
	var want := clampf(worst, MIN_DELAY, MAX_DELAY)
	delay = minf(want, delay + 0.25 * real_dt) if want > delay else maxf(want, delay - 0.04 * real_dt)
	var steps := 0
	while t + DT <= at - delay and steps < MAX_STEPS and not bool(referee.get("over")):
		steps += 1
		t += DT
		_step()
	_snapshot_left -= real_dt
	if not _events.is_empty() or _snapshot_left <= 0.0:
		_flush()
	if bool(referee.get("over")):
		var down := [bool(referee.get("fighters")[0].get("down")), bool(referee.get("fighters")[1].get("down"))]
		_end_round(-1 if down[0] and down[1] else (1 if down[0] else 0), "luta")
		return
	for i in 2:
		if at - maxf(bikes[i].last_t, 0.0) > SILENCE:
			_end_round(1 - i, "parou")
			return


func _step() -> void:
	var fighters: Array = referee.get("fighters")
	for i in 2:
		var bike := bikes[i]
		var f: Object = fighters[i]
		bike.advance(t, DT)
		if bike.swapped and f.call("has_perk", &"troca_rapida"):
			f.set("swap_until", t + 3.0)
		for shot in bike.ready_shots:
			_fire(i, shot)
	referee.call("step", DT)
	_step_pickups()
	_step_sudden(fighters)
	for i in 2:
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
		BikeSample.Shot.MACHINE_GUN:
			referee.call("fire", i, origin, dir, shot.damage, WeaponCatalog.MACHINE_GUN)
		_:
			referee.call("fire", i, origin, dir, shot.damage)
	_push(["shot", i, int(shot.kind), PvpWire.pack(origin), [snappedf(dir.x, 0.0001), snappedf(dir.y, 0.0001), snappedf(dir.z, 0.0001)], snappedf(t, 0.001)], 1, 1 - i)


## ONDA CORTANTE (ADR-73): 7 riscos de luz em leque.
static func wave_fan(dir: Vector3, up: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k in 7:
		out.append(dir.rotated(up, deg_to_rad((k - 3) * 3.0)))
	return out


## Esfera de boost e caixas de munição: uma só pista, quem chegar primeiro leva.
func _step_pickups() -> void:
	var fighters: Array = referee.get("fighters")
	if _orb == Vector2.INF:
		_orb_left -= DT
		if _orb_left <= 0.0:
			_orb = Vector2(_far_s(), _rng.randf_range(-0.55, 0.55) * track.half_width)
			_push(["orb", snappedf(_orb.x, 0.01), snappedf(_orb.y, 0.01)], 0)
	else:
		var at := track.to_world(_orb.x, _orb.y) + track.surface_normal(_orb.x, _orb.y) * 1.3
		for i in 2:
			var reach := rules.orb_pickup_radius * (2.0 if fighters[i].has_perk(&"ima") else 1.0)
			if not fighters[i].down and (bikes[i].sim.pose() * Vector3(0, 1, 0)).distance_to(at) < reach:
				_orb = Vector2.INF
				_orb_left = rules.orb_respawn * (0.5 if fighters[0].has_perk(&"ima") or fighters[1].has_perk(&"ima") else 1.0)
				_push(["orb_taken", i], 1)
				referee.call("grant_boost", i)
				break
	var heavy: Array[int] = []
	for i in 2:
		if bikes[i].has_heavy() and not fighters[i].down:
			heavy.append(i)
	if heavy.is_empty():
		return
	_crate_left -= DT
	var most := 0
	var every := INF
	for i in heavy:
		var own := bikes[i].rules_of(game.runs[i].weapon_in(WeaponCatalog.HEAVY))
		most += own.crate_max
		every = minf(every, own.crate_every)
	if _crate_left <= 0.0 and _crates.size() < most:
		_crate_left = every / heavy.size()
		var owner := bikes[heavy[_rng.randi() % heavy.size()]].sim
		var s_at := track.wrap_s(owner.s + _rng.randf_range(60.0, 200.0) * owner.direction)
		var x_at := _rng.randf_range(-0.6, 0.5) * track.half_width
		_crate_id += 1
		_crates[_crate_id] = track.to_world(s_at, x_at) + track.surface_normal(s_at, x_at)
		_push(["crate", _crate_id, PvpWire.pack(_crates[_crate_id])], 0)
	for id: int in _crates.keys():
		for i in heavy:
			if (bikes[i].sim.world_position() + Vector3.UP * 0.9).distance_to(_crates[id]) < rules.crate_radius and bikes[i].take_crate():
				if fighters[i].has_perk(&"intendente"):
					fighters[i].heal(0.0, 10.0)
				_push(["crate_taken", i, id], 1)
				_crates.erase(id)
				break


## Um ponto da pista longe dos dois.
func _far_s() -> float:
	var best := 0.0
	var best_d := -1.0
	for k in 8:
		var s_at := _rng.randf() * track.length()
		var d := INF
		for b in bikes:
			d = minf(d, absf(wrapf(s_at - b.sim.s, -track.length() * 0.5, track.length() * 0.5)))
		if d > best_d:
			best_d = d
			best = s_at
	return best


## MORTE SÚBITA: ninguém ganha fugindo.
func _step_sudden(fighters: Array) -> void:
	if t < sudden_at:
		return
	if not _sudden:
		_sudden = true
		_push(["sudden"], 0)
	var k := SUDDEN_RATE * (1.0 + (t - sudden_at) / 10.0) * DT
	for f: Object in fighters:
		f.set("rider", float(f.get("rider")) - float(f.get("max_rider")) * k)


func _flush() -> void:
	_snapshot_left = SNAPSHOT_EVERY
	for i in 2:
		if seats[i].peer == null:
			continue
		seats[i].peer.call("send_bytes", PvpWire.write_snapshot(referee.get("fighters"), t, delay, i))
		var list := []
		for e in _events:
			if e.to == -1 or e.to == i:
				list.append(PvpWire.seen_by(e.e, i, e.n))
		if not list.is_empty():
			seats[i].send({"m": "ev", "l": list})
	_events.clear()


func _end_round(winner: int, reason: String) -> void:
	if phase != Phase.PLAYING:
		return
	_flush()
	game.finish_round(winner)
	phase = Phase.RESULT
	deadline = now + RESULT_TIME
	for i in 2:
		seats[i].send({"m": "round_end", "winner": -1 if winner < 0 else (0 if winner == i else 1), "reason": reason, "scores": _scores(i)})


func _end_match(winner: int, reason: String) -> void:
	_clear_round()
	phase = Phase.DONE
	deadline = now + DONE_TIME
	for i in 2:
		seats[i].send({"m": "match_end", "winner": 0 if winner == i else 1, "reason": reason, "scores": _scores(i)})
	if seats[0].peer == null or seats[1].peer == null:
		dead = true
