class_name FlashKind
extends RefCounted
## Os tipos da granada (ADR-158). Cada carta dela muda o tipo e soma um atributo que fica. Com mais de uma, vale o
## tipo da mais rara; no empate, o da última escolhida. O número é a posição na lista e viaja nas regras da arma.

const LIGHT := 0
const BLAST := 5
const GRAVITY := 6
const SHORT := 7
const DARK := 8
## `card`: a melhoria; `lines`: quantas linhas acesas (FlashModel); `mods`: só enquanto ela for deste tipo.
const LIST: Array[Dictionary] = [
	{"card": &"", "name": "LUZ", "color": Color(1.0, 0.88, 0.5), "lines": 1},
	{"card": &"rapida", "name": "RÁPIDA", "color": Color(0.36, 1.0, 0.4), "lines": 2},
	{"card": &"sugador", "name": "DRENO", "color": Color(1.0, 0.3, 0.72), "lines": 2},
	{"card": &"magnesio", "name": "MAGNÉSIO", "color": Color(0.72, 0.9, 1.0), "lines": 3},
	{"card": &"presa_facil", "name": "ALVO", "color": Color(1.0, 0.16, 0.12), "lines": 3},
	{"card": &"estrondo", "name": "ESTRONDO", "color": Color(1.0, 0.45, 0.04), "lines": 4, "mods": [["flash_time", "*", 0.5]]},
	{"card": &"poco", "name": "GRAVIDADE", "color": Color(0.22, 0.4, 1.0), "lines": 4},
	{"card": &"curto", "name": "CURTO", "color": Color(0.1, 1.0, 0.92), "lines": 5},
	{"card": &"antimateria", "name": "ANTIMATÉRIA", "color": Color(0.62, 0.3, 1.0), "lines": 5},
]


static func color_of(kind: int) -> Color:
	return LIST[clampi(kind, 0, DARK)].color


## O tipo com as cartas `ids`, na ordem em que saíram. `dark` falso: o das granadas que não são a da antimatéria.
static func of(ids: Array, dark: bool = true) -> int:
	var out := LIGHT
	var best := -1
	for id: StringName in ids:
		for k in range(1, LIST.size() if dark else DARK):
			if LIST[k].card == id and int(UpgradeCatalog.find(id).tier) >= best:
				best = int(UpgradeCatalog.find(id).tier)
				out = k
	return out


## A força do buraco negro: 0 sem antimatéria, 1 só com ela, 2 com mais uma prata, 3 com mais um ouro ou duas pratas.
static func hole_power(ids: Array) -> int:
	if not ids.has(LIST[DARK].card):
		return 0
	var n := 1
	for k in range(1, DARK):
		if ids.has(LIST[k].card):
			n += 1 + mini(1, int(UpgradeCatalog.find(LIST[k].card).tier))
	return mini(n, 3)
