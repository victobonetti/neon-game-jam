class_name MobilityRoom
extends RefCounted
## Uma sala do PvP do NOVA MOBILIDADE TEST, no servidor (ADR-181). Separada das salas do jogo (`PvpRoom`): sem
## cartas, bots nem rounds. Cada um pilota no próprio aparelho e manda onde está; a sala repassa, conta a vida e
## o placar. Quem atira diz se acertou, e a sala só recusa o que não pode ser.

const SEATS := 4
const GOAL := 10  ## derrubadas para vencer
const HEALTH := 100
const DAMAGE := 20
const FIRE_GAP := 0.12  ## s entre dois tiros
const DOWN_TIME := 2.5
const SAFE_TIME := 1.5  ## s sem levar dano ao voltar
const REST_TIME := 6.0  ## s com o resultado na tela
const FLOATS := 9  ## x, z, rumo, inclinação, arfagem, vx, vz, mira (guinada, arfagem)
const FAR := 10.0  ## m que o acerto pode errar o último lugar conhecido do alvo
const SPAWNS := 8
const SPAWN_R := 64.0
const LIMIT := 120.0  ## m do centro: além disso não é um lugar da arena

var code := ""
var public := false
var tune := ""  ## o ajuste de quem criou vale para todos
var seats: Array = []  ## por lugar: null ou {peer, nick, hp, k, d, back, safe, shot, at}
var _rest_until := -1.0
var _winner := -1


func _init() -> void:
	seats.resize(SEATS)


func count() -> int:
	return seats.filter(func(s: Variant) -> bool: return s != null).size()


func has_place() -> bool:
	return count() < SEATS


func seat_of(peer: Object) -> int:
	for i in SEATS:
		if seats[i] != null and seats[i].peer == peer:
			return i
	return -1


func enter(peer: Object, nick: String, at: float) -> void:
	var i := seats.find(null)
	if i < 0:
		return
	seats[i] = {"peer": peer, "nick": nick, "hp": 0, "k": 0, "d": 0, "back": INF, "safe": 0.0, "shot": -1.0, "at": Vector2.ZERO}
	_tell_room()
	if _winner < 0:
		_spawn(i, at)


func leave(peer: Object) -> void:
	var i := seat_of(peer)
	if i >= 0:
		seats[i] = null
		_tell_room()


func tick(at: float) -> void:
	if _winner >= 0:
		if at < _rest_until:
			return
		_winner = -1
		for s: Variant in seats:
			if s != null:
				s.k = 0
				s.d = 0
				s.back = at
		_tell_room()
	for i in SEATS:
		if seats[i] != null and at >= float(seats[i].back):
			_spawn(i, at)


## A foto de quem pilota: conferida e repassada na hora. Falso se não valer.
func state(peer: Object, data: PackedByteArray) -> bool:
	var i := seat_of(peer)
	if i < 0 or data.size() != FLOATS * 4:
		return false
	var v := data.to_float32_array()
	for f in v:
		if not is_finite(f) or absf(f) > 1000.0:
			return false
	if maxf(absf(v[0]), absf(v[1])) > LIMIT:
		return false
	if int(seats[i].hp) <= 0:
		return true  # caiu: não aparece para ninguém
	seats[i].at = Vector2(v[0], v[1])
	var out := PackedByteArray([i])
	out.append_array(data)
	for j in SEATS:
		if j != i and seats[j] != null:
			seats[j].peer.send_bytes(out)
	return true


## `msg`: {to: [x, y, z], hit: lugar ou −1}.
func fire(peer: Object, msg: Dictionary, at: float) -> void:
	var i := seat_of(peer)
	if i < 0 or _winner >= 0 or int(seats[i].hp) <= 0 or at - float(seats[i].shot) < FIRE_GAP:
		return
	var to: Variant = msg.get("to")
	if not to is Array or to.size() != 3 or not to.all(func(n: Variant) -> bool: return (n is float or n is int) and is_finite(n) and absf(n) < 1000.0):
		return
	seats[i].shot = at
	seats[i].safe = 0.0  # atirou: acabou a proteção
	_all({"m": "lab_shot", "i": i, "to": to}, i)
	var said: Variant = msg.get("hit", -1)
	var hit := int(said) if said is float or said is int else -1
	if hit < 0 or hit >= SEATS or hit == i or seats[hit] == null or int(seats[hit].hp) <= 0 or at < float(seats[hit].safe):
		return
	if (seats[hit].at as Vector2).distance_to(Vector2(to[0], to[2])) > FAR:
		return
	seats[hit].hp = maxi(0, int(seats[hit].hp) - DAMAGE)
	_all({"m": "lab_hit", "i": hit, "by": i, "hp": seats[hit].hp})
	if int(seats[hit].hp) > 0:
		return
	seats[hit].d += 1
	seats[hit].back = at + DOWN_TIME
	seats[i].k += 1
	_all({"m": "lab_kill", "i": hit, "by": i})
	_tell_room()
	if int(seats[i].k) >= GOAL:
		_winner = i
		_rest_until = at + REST_TIME
		for s: Variant in seats:
			if s != null:
				s.back = INF
				s.hp = 0
		_all({"m": "lab_end", "winner": i})


## Os lugares de largada, virados para o meio: [x, z, rumo].
static func spawn(i: int) -> Array:
	var a := TAU * (i + 0.5) / SPAWNS
	var at := Vector2.from_angle(a) * SPAWN_R
	return [at.x, at.y, atan2(-at.x, at.y)]


## Volta no lugar mais longe de quem está de pé.
func _spawn(i: int, at: float) -> void:
	var best := 0
	var best_far := -1.0
	for k in SPAWNS:
		var p := spawn((k + i * 2) % SPAWNS)
		var near := 1000.0
		for j in SEATS:
			if j != i and seats[j] != null and int(seats[j].hp) > 0:
				near = minf(near, (seats[j].at as Vector2).distance_to(Vector2(p[0], p[1])))
		if near > best_far:
			best_far = near
			best = (k + i * 2) % SPAWNS
	var place := spawn(best)
	seats[i].hp = HEALTH
	seats[i].back = INF
	seats[i].safe = at + SAFE_TIME
	seats[i].at = Vector2(place[0], place[1])
	_all({"m": "lab_spawn", "i": i, "at": place})


func _tell_room() -> void:
	var list := []
	for i in SEATS:
		if seats[i] != null:
			list.append({"i": i, "nick": seats[i].nick, "k": seats[i].k, "d": seats[i].d, "hp": seats[i].hp})
	for i in SEATS:
		if seats[i] != null:
			seats[i].peer.send_json({"m": "lab_room", "code": code, "you": i, "tune": tune, "goal": GOAL, "players": list})


func _all(d: Dictionary, but := -1) -> void:
	for i in SEATS:
		if i != but and seats[i] != null:
			seats[i].peer.send_json(d)
