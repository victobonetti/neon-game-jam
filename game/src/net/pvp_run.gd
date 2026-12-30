class_name PvpRun
extends CampaignRun
## A progressão de um jogador numa partida PvP (ADR-77): as mesmas cartas e melhorias do
## roguelike, com os ajustes do duelo: mais vida, mais difícil de derrubar com um golpe só, sem as
## melhorias que não servem num 1 contra 1, e raridade igual para os dois lados.
## O servidor tem a de verdade; cada cliente guarda um espelho (`load_state`).

const HEALTH := 180.0
const UNSEAT := 0.6  ## capacete em alta não derruba no primeiro golpe; no segundo, sim
## Fora do jogo online: cura entre lutas (todo round começa cheio).
const BANNED: Array[StringName] = [&"remendo", &"kit", &"sobrevivente"]
const NEEDS_CROWD: Array[StringName] = [&"ferro_velho", &"folego", &"frenesi", &"cercado", &"reacao", &"ricochete", &"atravessa"]
const NEEDS_BOSS: Array[StringName] = [&"caca_chefes"]

var forced_tier := UpgradeCatalog.SILVER
var health := HEALTH  ## vida de cada um, pela regra da sala (ADR-104)
var melee := MELEE  ## × dano corpo a corpo deste modo, para as fichas (ADR-124)
var extra_rerolls := 0  ## trocas a mais por carta (quem perdeu o round anterior)
var _extra: Array[int] = []


func _init() -> void:
	banned = banned_in(PvpMatch.DUEL, 2)
	_reset_stats()


## O que não entra nas cartas de cada modo.
static func banned_in(mode: StringName, players: int) -> Array[StringName]:
	var out := BANNED.duplicate()
	if mode != PvpMatch.HUNT:
		out.append_array(NEEDS_BOSS)
		if players <= 2:
			out.append_array(NEEDS_CROWD)
	return out


func _reset_stats() -> void:
	stats.merge({"max_rider": health, "max_machine": health, "unseat": UNSEAT}, true)
	rider = health
	machine = health


## As regras da sala que valem para quem corre: vida, armas e melhorias.
func use_rules(rules: Dictionary, mode: StringName, players: int) -> void:
	health = HEALTH * float(PvpRules.value(rules, &"life"))
	melee = base_rules(mode).melee_scale
	banned = banned_in(mode, players)
	banned.append_array(PvpRules.banned_upgrades(rules))
	banned_weapons = PvpRules.banned_weapons(rules)
	_reset_stats()


func fresh_stats() -> Dictionary:
	return super().merged({"max_rider": health, "max_machine": health}, true)


func card_rules() -> JoustRules:
	var r := JoustRules.new()
	r.melee_scale = melee
	return r


func _roll_tier() -> int:
	return forced_tier


## Quem monta a fila de mãos é a partida (PvpMatch).
func plan() -> Array[StringName]:
	return [GENERAL]


func deal() -> Array[Dictionary]:
	var out := super()
	_extra = []
	for c in out:
		_extra.append(extra_rerolls)
	return out


func reroll(i: int) -> bool:
	if not super(i):
		return false
	if _extra[i] > 0:
		_extra[i] -= 1
		rerolled[i] = false
	return true


## O que o dono (`with_cards`) e o rival podem ver.
func state(with_cards: bool) -> Dictionary:
	var d := {"skill": str(skill), "bike": str(bike), "hp": health, "melee": melee, "weapons": weapons.map(func(w: StringName) -> String: return str(w)),
			"taken": taken.map(func(u: StringName) -> String: return str(u))}
	if with_cards:
		d["cards"] = cards.map(func(c: Dictionary) -> String: return "w:" + str(c.weapon_id) if c.has("weapon_id") else str(c.id))
		d["rerolled"] = rerolled.duplicate()
		d["hands"] = hands.map(func(h: StringName) -> String: return str(h))
		d["hands_total"] = hands_total
	return d


## Monta o espelho a partir do que o servidor mandou. Refaz os números do zero; as melhorias que
## vieram de sorteios (PACTO, PILHAGEM) já estão na lista.
func load_state(d: Dictionary) -> void:
	stats = super.fresh_stats()
	health = float(d.get("hp", HEALTH))
	melee = float(d.get("melee", 1.0))
	_reset_stats()
	skill = SkillCatalog.clean(d.get("skill", ""))
	bike = BikeCatalog.clean(d.get("bike", ""))
	BikeCatalog.toughen(stats, bike)
	weapons.clear()
	for w: Variant in d.get("weapons", []):
		if WeaponCatalog.DATA.has(StringName(str(w))):
			weapons.append(StringName(str(w)))
	taken.clear()
	for id: Variant in d.get("taken", []):
		var u := UpgradeCatalog.find(StringName(str(id)))
		if u.is_empty():
			continue
		taken.append(u.id)
		for m: Array in u.get("stats", []):
			stats[m[0]] = WeaponStats.apply_op(stats[m[0]], m[1], m[2])
	rider = stats.max_rider
	machine = stats.max_machine
	cards.clear()
	rerolled.clear()
	for c: Variant in d.get("cards", []):
		var text := str(c)
		var card: Dictionary = {"weapon_id": StringName(text.substr(2))} if text.begins_with("w:") else UpgradeCatalog.find(StringName(text))
		if not card.is_empty():
			cards.append(card)
	for r: Variant in d.get("rerolled", []):
		rerolled.append(bool(r))
	hands.assign((d.get("hands", []) as Array).map(func(h: Variant) -> StringName: return StringName(str(h))))
	hands_total = int(d.get("hands_total", 0))
	while rerolled.size() < cards.size():
		rerolled.append(true)


const MELEE := 0.75  ## entre jogadores, toda arma corpo a corpo fere menos (ADR-124)


## Regras base da luta no PvP, iguais no servidor e nos clientes. Contra os chefes o golpe vale inteiro.
static func base_rules(mode: StringName = PvpMatch.DUEL) -> JoustRules:
	var r := JoustRules.new()
	r.melee_scale = MELEE if mode != PvpMatch.HUNT else 1.0
	r.orb_first_delay = 14.0
	r.orb_respawn = 26.0
	return r
