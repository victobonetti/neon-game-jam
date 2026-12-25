class_name PvpMatch
extends RefCounted
## Placar, etapas e cartas de uma partida online (ADR-77, ADR-78), em lógica pura. A sala do
## servidor (PvpRoom) cuida do tempo e da rede. Três modos:
## - DUELO: 1 contra 1, melhor de X;
## - ARENA: 2 a 4, cada um por si, X rounds por pontos, o último vale o dobro;
## - CAÇADA: 1 a 4 juntos contra chefes reforçados, com três vidas para a equipe toda.

const DUEL := &"duelo"
const ARENA := &"arena"
const HUNT := &"cacada"
const MODES := {
	DUEL: {"name": "DUELO", "min": 2, "max": 2, "desc": "1 contra 1. Na sala com amigos, vocês escolhem mapas e regras."},
	ARENA: {"name": "ARENA", "min": 2, "max": 4, "desc": "De 2 a 4, cada um por si. Na sala com amigos, mapas e regras à escolha."},
	HUNT: {"name": "CAÇADA", "min": 1, "max": 4, "desc": "De 1 a 4 juntos contra chefes reforçados."},
}
const BEST_OF: Array[int] = [1, 3, 5, 7]
const WEAPON_CAP := 2  ## cartas que uma arma pode ter na partida (× a regra CARTAS); sem limite na caçada (ADR-154)
## Raridade das cartas por round (a mesma para todos): [PRATA, OURO, PRISMÁTICA].
const TIERS := [[70.0, 27.0, 3.0], [55.0, 38.0, 7.0], [35.0, 48.0, 17.0], [15.0, 55.0, 30.0]]
const MATCH_POINT_TIERS := [0.0, 65.0, 35.0]  ## o próximo round pode decidir
const MAX_ROUNDS_OVER := 3  ## empates do duelo: depois disso, quem está na frente leva

# Arena: 1 ponto por adversário que caiu antes de você, mais:
const KILL_POINTS := 1
const CROWN_POINTS := 1  ## a mais por derrubar quem lidera sozinho
const DAMAGE_POINTS := 1  ## quem mais causou dano (com 3 ou mais na pista)
const LAST_ROUND_MULT := 2

# Caçada
const LIVES := 3
const MINI_BOSSES: Array[StringName] = [&"ariete", &"rainha", &"sahur"]
const BOSS_GROWTH := [0.85, 1.05, 1.25, 1.35, 1.0]  ## vida por etapa
const DUO_HEALTH := 0.75  ## na última etapa são dois chefes ao mesmo tempo

var mode := DUEL
var players := 2
var best_of := 5
var scores: Array[int] = []  ## duelo: rounds; arena: pontos; caçada: dano causado
var kills: Array[int] = []
var damage: Array[float] = []
var firsts: Array[int] = []  ## rounds em que ficou em primeiro (desempate da arena)
var round_index := 0
var runs: Array[PvpRun] = []
var picks_left: Array[int] = []
var tiers: Array[int] = []  ## raridade de cada mão desta fase, a mesma para todos
var bonus: Array[int] = []  ## trocas a mais por carta nesta rodada
var last_gain: Array[int] = []
var maps: Array[StringName] = []
var rules := {}  ## escolhas do dono da sala (PvpRules, ADR-104)
var rng := RandomNumberGenerator.new()
var stage := 0
var lives := LIVES
var stages: Array[Array] = []  ## chefes de cada etapa
var _won_stage := false


func _init(p_best_of: int = 5, p_seed: int = -1, p_mode: StringName = DUEL, p_players: int = 2, p_rules: Dictionary = {}) -> void:
	rules = PvpRules.clean(p_rules)
	mode = p_mode if MODES.has(p_mode) else DUEL
	players = clampi(p_players, 1, 4)
	best_of = p_best_of if BEST_OF.has(p_best_of) else 5
	if p_seed >= 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	for i in players:
		var run := PvpRun.new()
		run.use_rules(rules if mode != HUNT else PvpRules.defaults(), mode, players)
		run.weapon_cap = WEAPON_CAP * maxi(1, int(PvpRules.value(rules, &"cards"))) if mode != HUNT else 0
		run.rng.seed = rng.randi()
		runs.append(run)
		firsts.append(0)
		damage.append(0.0)
	for list: Array[int] in [scores, kills, picks_left, bonus, last_gain]:
		list.resize(players)
		list.fill(0)
	var chosen: Array = rules.order
	for m: String in (rules.maps if chosen.is_empty() else chosen):
		maps.append(StringName(m))
	if chosen.is_empty():
		_shuffle(maps)
	var bosses := MINI_BOSSES.duplicate()
	_shuffle(bosses)
	for b in bosses:
		stages.append([b])
	stages.append([&"blindado"])
	_shuffle(bosses)
	stages.append([bosses[0], bosses[1]])


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var m: Variant = list[i]
		list[i] = list[j]
		list[j] = m


func needed() -> int:
	return best_of / 2 + 1


func map_id() -> StringName:
	return maps[(stage if mode == HUNT else round_index) % maps.size()]


func bosses() -> Array:
	return stages[mini(stage, stages.size() - 1)] if mode == HUNT else []


## Vida dos chefes desta etapa × isto: cresce com a etapa e com o tamanho da equipe.
func boss_health() -> float:
	var team := 0.75 + 0.45 * (players - 1)
	return team * BOSS_GROWTH[mini(stage, BOSS_GROWTH.size() - 1)] * (DUO_HEALTH if bosses().size() > 1 else 1.0)


## O dano cresce pouco: quem apanha é um de cada vez.
func boss_damage() -> float:
	return 0.85 + 0.05 * (players - 1) + 0.08 * stage


## O próximo round pode decidir a partida (no duelo e na arena); na caçada, a última etapa.
func is_match_point() -> bool:
	match mode:
		ARENA:
			return round_index >= best_of - 1
		HUNT:
			return stage >= stages.size() - 1
	return scores.max() == needed() - 1


# --- Cartas -------------------------------------------------------------------------------------

## As mãos desta fase, iguais para todos (ADR-154): uma de arma e uma geral por round (a regra CARTAS tira ou dobra).
## A de arma gira: primária, secundária, a escolha da pesada, a pesada, e daí uma opção de cada arma.
func hands_now() -> Array[StringName]:
	var out: Array[StringName] = []
	var each := int(PvpRules.value(rules, &"cards")) if mode != HUNT else 1
	if heavy_time() and runs[0].weapon_in(WeaponCatalog.HEAVY) == &"" and not runs[0].weapon_options(WeaponCatalog.HEAVY).is_empty():
		out.append(CampaignRun.CHOICE)  # mesmo sem cartas, a pesada vem
	elif mode != HUNT or _won_stage or round_index == 0:  # na caçada, repetir a etapa dá só a geral
		for k in each:
			out.append(_arm_now())
	for k in each:
		out.append(CampaignRun.GENERAL)
	return out


func _arm_now() -> StringName:
	var step := stage if mode == HUNT else round_index
	var heavy_step := stages.size() / 2 if mode == HUNT else best_of / 2
	if step == 0:
		return WeaponCatalog.PHYSICAL
	if step == 1 and heavy_step > 1:
		return WeaponCatalog.LIGHT
	if step == heavy_step + 1 and heavy_step > 1 and runs[0].weapon_in(WeaponCatalog.HEAVY) != &"":
		return WeaponCatalog.HEAVY
	return CampaignRun.ARMS


func picks_after_open() -> int:
	return hands_now().size()


## Da metade em diante cada um escolhe a pesada: 2º round na melhor de 3, 3º na de 5, 4º na de 7; na
## caçada, a etapa do meio (ADR-140).
func heavy_time() -> bool:
	return stage >= stages.size() / 2 if mode == HUNT else round_index >= best_of / 2


## Começa a fase de cartas do round atual. A raridade de cada mão sai uma vez, para todos.
func open_cards() -> void:
	var hands := hands_now()
	tiers.clear()
	for h in hands:
		tiers.append(_roll_tier())
	picks_left.fill(hands.size())
	for run in runs:
		run.hands = hands.duplicate()
		run.hands_total = hands.size()
	if not hands.is_empty():
		for slot in players:
			_deal(slot)


func _deal(slot: int) -> void:
	var at := clampi(tiers.size() - picks_left[slot], 0, tiers.size() - 1)
	runs[slot].forced_tier = tiers[at] if not tiers.is_empty() else UpgradeCatalog.GOLD
	runs[slot].extra_rerolls = bonus[slot]
	runs[slot].deal()


func _roll_tier() -> int:
	var step := round_index if mode != HUNT else stage
	var weights: Array = MATCH_POINT_TIERS if is_match_point() else TIERS[mini(step, TIERS.size() - 1)]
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
		_deal(slot)
	return true


func reroll(slot: int, i: int) -> bool:
	return picks_left[slot] > 0 and runs[slot].reroll(i)


## Acabou o tempo: escolhe por quem não escolheu.
func pick_for_absent() -> void:
	for slot in players:
		while picks_left[slot] > 0:
			var n := runs[slot].cards.size()
			if n == 0 or not pick(slot, rng.randi() % n):
				picks_left[slot] = 0


func cards_done() -> bool:
	return picks_left.max() <= 0


# --- Fim de round -------------------------------------------------------------------------------

## Duelo. `winner`: 0, 1 ou −1 (caíram juntos: ninguém pontua).
func finish_round(winner: int) -> void:
	last_gain.fill(0)
	bonus.fill(0)
	if winner >= 0:
		scores[winner] += 1
		last_gain[winner] = 1
		bonus[1 - winner] = 1
	round_index += 1


## Quem lidera a arena sozinho; −1 se ninguém ou se há empate.
func leader() -> int:
	var best: int = scores.max()
	return scores.find(best) if mode == ARENA and best > 0 and scores.count(best) == 1 else -1


## Arena. `fell_at`: instante em que cada um caiu (INF = de pé); `killers`: quem derrubou cada um
## (−1 = ninguém); `dealt`: dano causado; `here`: quem jogou o round.
func finish_arena(fell_at: Array, killers: Array, dealt: Array, here: Array) -> void:
	var crown := leader()
	var gain: Array[int] = []
	gain.resize(players)
	gain.fill(0)
	var top := -1
	for i in players:
		if not here[i]:
			continue
		for j in players:
			# Caíram no mesmo instante: ninguém passou ninguém.
			if j != i and here[j] and float(fell_at[j]) < float(fell_at[i]):
				gain[i] += 1
		if float(dealt[i]) > 0.0 and (top < 0 or float(dealt[i]) > float(dealt[top])):
			top = i
		var by := int(killers[i])
		if fell_at[i] != INF and by >= 0 and by != i:
			gain[by] += KILL_POINTS + (CROWN_POINTS if i == crown else 0)
			kills[by] += 1
		damage[i] += float(dealt[i])
	if top >= 0 and here.count(true) >= 3:
		gain[top] += DAMAGE_POINTS
	var last := round_index >= best_of - 1
	for i in players:
		if last:
			gain[i] *= LAST_ROUND_MULT
		scores[i] += gain[i]
		if here[i] and fell_at[i] == INF:
			firsts[i] += 1
	last_gain = gain
	round_index += 1
	# Quem está atrás troca mais cartas: o último, duas vezes a mais; o penúltimo de 3 ou 4, uma.
	bonus.fill(0)
	for i in players:
		var above := scores.filter(func(v: int) -> bool: return v > scores[i]).size()
		if above == players - 1:
			bonus[i] = 2 if players > 2 else 1
		elif above > 0 and above == players - 2:
			bonus[i] = 1


## Caçada: venceu a etapa ou a equipe toda caiu.
func finish_hunt(won: bool, killers: Array, dealt: Array) -> void:
	for i in players:
		damage[i] += float(dealt[i])
		last_gain[i] = roundi(float(dealt[i]))
		scores[i] = roundi(damage[i])
	for by: int in killers:
		if by >= 0:
			kills[by] += 1
	_won_stage = won
	bonus.fill(0 if won else 1)
	if won:
		stage += 1
	else:
		lives -= 1
	round_index += 1


## A partida acabou?
func is_over() -> bool:
	match mode:
		HUNT:
			return stage >= stages.size() or lives <= 0
		ARENA:
			return round_index >= best_of
	return winner() >= 0


## Quem ganhou; −1 enquanto a partida segue (na caçada ganha a equipe: 0) ou se perderam.
func winner() -> int:
	match mode:
		HUNT:
			return 0 if stage >= stages.size() else -1
		ARENA:
			return ranking()[0] if round_index >= best_of else -1
	for slot in players:
		if scores[slot] >= needed():
			return slot
	if round_index >= best_of + MAX_ROUNDS_OVER:
		return 0 if scores[0] >= scores[1] else 1
	return -1


## Lugares do primeiro ao último: pontos, depois rounds vencidos, depois dano.
func ranking() -> Array:
	var order := range(players)
	order.sort_custom(func(a: int, b: int) -> bool:
		if scores[a] != scores[b]:
			return scores[a] > scores[b]
		if firsts[a] != firsts[b]:
			return firsts[a] > firsts[b]
		return damage[a] > damage[b] if damage[a] != damage[b] else a < b)
	return order
