class_name PvpRules
extends RefCounted
## As regras que o dono da sala escolhe (ADR-104). Pela rede vai um dicionário: `maps` (ids) e, para
## cada opção, o número do valor na lista dela. `order`: o mapa de cada round, ou vazio para sortear
## entre os `maps` (ADR-105). `clean` aceita qualquer coisa e devolve regras válidas:
## o servidor passa por ela tudo o que chega.

## `values`: [texto, valor]. `at`: o padrão, que é o jogo de sempre (e o da partida rápida).
const OPTIONS := {
	&"rounds": {"name": "ROUNDS", "at": 2, "values": [["1", 1], ["3", 3], ["5", 5], ["7", 7]]},
	&"life": {"name": "VIDA", "at": 1, "values": [["FRÁGIL 60%", 0.6], ["NORMAL", 1.0], ["DURA 150%", 1.5], ["TANQUE 200%", 2.0]]},
	&"damage": {"name": "DANO", "at": 1, "values": [["LEVE 70%", 0.7], ["NORMAL", 1.0], ["FORTE 150%", 1.5], ["BRUTAL 250%", 2.5]]},
	&"cards": {"name": "CARTAS", "at": 1, "values": [["SEM CARTAS", 0], ["NORMAL", 1], ["EM DOBRO", 2]]},
	&"arsenal": {"name": "ARSENAL", "at": 0, "values": [["TODAS AS ARMAS", &""], ["SÓ CORPO A CORPO", &"corpo"], ["SEM PESADAS", &"leves"], ["SEM NUKE", &"sem_nuke"], ["SÓ BASTONETE", &"bastonete"]]},
	&"skill": {"name": "SKILLS", "at": 0, "values": [["LIGADAS", true], ["DESLIGADAS", false]]},
	&"boost": {"name": "BOOST NA PISTA", "at": 1, "values": [["NENHUM", 0.0], ["NORMAL", 1.0], ["MUITO", 3.0]]},
	&"time": {"name": "ZONA FECHA", "at": 1, "values": [["CEDO", 0.55], ["NORMAL", 1.0], ["TARDE", 2.0]]},
}
const ORDER_SIZE := 7  ## a lista cobre a partida mais longa; os rounds a mais (empates) recomeçam dela
## Atalhos: só o que muda do padrão.
const PRESETS := {
	"PADRÃO": {},
	"JUSTA CLÁSSICA": {&"cards": 0, &"arsenal": 4, &"skill": 1, &"boost": 0},
	"LÂMINAS": {&"arsenal": 1, &"life": 2},
	"CAOS": {&"cards": 2, &"damage": 2, &"life": 2, &"boost": 2},
}


static func defaults() -> Dictionary:
	var out := {"maps": all_maps(), "order": []}
	for id: StringName in OPTIONS:
		out[str(id)] = int(OPTIONS[id].at)
	return out


## Só do online e do sandbox por enquanto (ADR-164): a corrida tem quatro atos, um por mapa.
const METRO := &"metro"


static func all_maps() -> Array:
	return (CampaignRun.MAP_ORDER + [METRO] as Array[StringName]).map(func(m: StringName) -> String: return str(m))


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	for id: StringName in OPTIONS:
		var v: Variant = raw.get(str(id))
		if (v is float or v is int) and int(v) >= 0 and int(v) < OPTIONS[id].values.size():
			out[str(id)] = int(v)
	if raw.get("maps") is Array:
		var asked: Array = raw.maps
		var some := all_maps().filter(func(m: String) -> bool: return asked.has(m))
		if not some.is_empty():
			out.maps = some
	if raw.get("order") is Array:
		out.order = (raw.order as Array).slice(0, ORDER_SIZE).filter(func(m: Variant) -> bool: return m is String and all_maps().has(m))
	return out


## Uma ordem completa a partir dos mapas acesos: é por onde o dono começa a mexer.
static func first_order(rules: Dictionary) -> Array:
	return range(ORDER_SIZE).map(func(i: int) -> String: return rules.maps[i % rules.maps.size()])


static func value(rules: Dictionary, id: StringName) -> Variant:
	return OPTIONS[id].values[int(rules.get(str(id), OPTIONS[id].at))][1]


static func text(rules: Dictionary, id: StringName) -> String:
	return OPTIONS[id].values[int(rules.get(str(id), OPTIONS[id].at))][0]


## Número do valor de ROUNDS para um "melhor de" (−1 = não existe).
static func rounds_index(best_of: int) -> int:
	return PvpMatch.BEST_OF.find(best_of)


## As regras com o atalho `preset`; os mapas, a ordem e os rounds ficam como estavam.
static func with_preset(rules: Dictionary, preset: String) -> Dictionary:
	var out := defaults()
	out.maps = rules.maps
	out.order = rules.order
	out.rounds = rules.rounds
	for id: StringName in PRESETS[preset]:
		out[str(id)] = PRESETS[preset][id]
	return out


static func preset_of(rules: Dictionary) -> String:
	for name: String in PRESETS:
		if with_preset(rules, name) == rules:
			return name
	return ""


## Armas fora das cartas com este arsenal.
static func banned_weapons(rules: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	var kind: StringName = value(rules, &"arsenal")
	for id: StringName in WeaponCatalog.DATA:
		var slot := WeaponCatalog.slot_of(id)
		if (kind == &"corpo" and slot != WeaponCatalog.PHYSICAL) or (kind == &"leves" and slot == WeaponCatalog.HEAVY) or (kind == &"sem_nuke" and id == WeaponCatalog.NUKE) or (kind == &"bastonete" and id != WeaponCatalog.LANCE):
			out.append(id)
	return out


## Melhorias que estas regras deixam sem uso.
static func banned_upgrades(rules: Dictionary) -> Array[StringName]:
	var out: Array[StringName] = []
	if not value(rules, &"skill"):
		for u: Dictionary in UpgradeCatalog.ALL:
			if u.has("skill"):
				out.append(u.id)
	if is_zero_approx(value(rules, &"boost")):
		out.append(&"ima")
	return out


## O que muda do padrão, para mostrar em uma linha.
static func summary(rules: Dictionary) -> String:
	var out: Array[String] = []
	for id: StringName in OPTIONS:
		if id != &"rounds" and int(rules[str(id)]) != int(OPTIONS[id].at):
			out.append("%s: %s" % [OPTIONS[id].name, text(rules, id)])
	return "   •   ".join(out)
