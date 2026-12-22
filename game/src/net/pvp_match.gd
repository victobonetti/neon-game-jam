class_name PvpMatch
extends RefCounted
## Placar e cartas de uma partida PvP (ADR-77), em lógica pura: melhor de X, qual mapa, quantas
## escolhas cada um tem e quem já escolheu. A sala do servidor (PvpRoom) cuida do tempo e da rede.

const BEST_OF: Array[int] = [3, 5, 7]
const OPENING_PICKS := 2  ## antes do 1º round cada um escolhe duas vezes
## Raridade das cartas por round (a mesma para os dois): [PRATA, OURO, PRISMÁTICA].
const TIERS := [[70.0, 27.0, 3.0], [55.0, 38.0, 7.0], [35.0, 48.0, 17.0], [15.0, 55.0, 30.0]]
const MATCH_POINT_TIERS := [0.0, 65.0, 35.0]  ## alguém está a uma vitória de ganhar
const MAX_ROUNDS_OVER := 3  ## empates: depois disso, quem está na frente leva

var best_of := 5
var scores: Array[int] = [0, 0]
var round_index := 0
var runs: Array[PvpRun] = []
var picks_left: Array[int] = [0, 0]
var last_loser := -1
var maps: Array[StringName] = []
var rng := RandomNumberGenerator.new()


func _init(p_best_of: int = 5, p_seed: int = -1) -> void:
	best_of = p_best_of if BEST_OF.has(p_best_of) else 5
	if p_seed >= 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	for i in 2:
		var run := PvpRun.new()
		run.rng.seed = rng.randi()
		runs.append(run)
	maps = CampaignRun.MAP_ORDER.duplicate()
	for i in range(maps.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var m := maps[i]
		maps[i] = maps[j]
		maps[j] = m


func needed() -> int:
	return best_of / 2 + 1


func map_id() -> StringName:
	return maps[round_index % maps.size()]


func is_match_point() -> bool:
	return maxi(scores[0], scores[1]) == needed() - 1


## Começa a fase de cartas do round atual.
func open_cards() -> void:
	picks_left.fill(OPENING_PICKS if round_index == 0 else 1)
	_deal([0, 1])


func _deal(slots: Array) -> void:
	var tier := _roll_tier()
	for slot: int in slots:
		runs[slot].forced_tier = tier
		runs[slot].extra_rerolls = 1 if slot == last_loser else 0
		runs[slot].deal()


func _roll_tier() -> int:
	var weights: Array = MATCH_POINT_TIERS if is_match_point() else TIERS[mini(round_index, TIERS.size() - 1)]
	var roll := rng.randf() * 100.0
	for t in weights.size():
		roll -= weights[t]
		if roll < 0.0:
			return t
	return UpgradeCatalog.GOLD


## O jogador `slot` ficou com a carta `i`. Falso se não dava.
func pick(slot: int, i: int) -> bool:
	var run := runs[slot]
	if picks_left[slot] <= 0 or i < 0 or i >= run.cards.size():
		return false
	run.take(run.cards[i])
	picks_left[slot] -= 1
	if picks_left[slot] > 0:
		_deal([slot])
	return true


func reroll(slot: int, i: int) -> bool:
	return picks_left[slot] > 0 and runs[slot].reroll(i)


## Acabou o tempo: escolhe por quem não escolheu.
func pick_for_absent() -> void:
	for slot in 2:
		while picks_left[slot] > 0:
			var n := runs[slot].cards.size()
			if n == 0 or not pick(slot, rng.randi() % n):
				picks_left[slot] = 0


func cards_done() -> bool:
	return picks_left[0] <= 0 and picks_left[1] <= 0


## Fecha o round. `winner`: 0, 1 ou −1 (caíram juntos: ninguém pontua).
func finish_round(winner: int) -> void:
	if winner >= 0:
		scores[winner] += 1
		last_loser = 1 - winner
	round_index += 1


## Quem ganhou a partida; −1 enquanto ela segue.
func winner() -> int:
	for slot in 2:
		if scores[slot] >= needed():
			return slot
	if round_index >= best_of + MAX_ROUNDS_OVER:
		return 0 if scores[0] >= scores[1] else 1
	return -1
