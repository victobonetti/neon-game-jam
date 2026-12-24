class_name WeaponCatalog
extends RefCounted
## Catálogo das armas (ADR-54; categorias no ADR-72, revistas no ADR-73). Cada arma tem uma
## CATEGORIA, e cada categoria é um coldre (`Loadout`): PRIMÁRIA (bastonete medieval, bastão
## tung tung, espada de luz, machado do vazio), SECUNDÁRIA (pistola, escopeta, chamas) e PESADA (metralhadora, bazuca, nuke).
## O bastonete é a primária padrão: outra primária entra no lugar dele. Os números das armas
## ficam em `WeaponStats`. Arma nova = uma entrada aqui, outra lá + o que ela faz em `bike.gd`.

const LANCE := &"lanca"
const GUN := &"pistola"
const FIRE := &"rastro"  ## pós-combustor (ADR-72; antes, lança-chamas na mão)
const BAZOOKA := &"bazuca"
const SWORD := &"espada"
const BAT := &"bastao"
const AXE := &"machado"  ## Machado do Vazio (ADR-89)
const MACHINE_GUN := &"metralhadora"
const SHOTGUN := &"escopeta"  ## ADR-91
const NUKE := &"nuke"  ## ADR-92

const PHYSICAL := &"fisica"
const LIGHT := &"leve"
const HEAVY := &"pesada"
const CATEGORIES: Array[StringName] = [&"fisica", &"leve", &"pesada"]
const CATEGORY_NAMES := {&"fisica": "PRIMÁRIA", &"leve": "SECUNDÁRIA", &"pesada": "PESADA"}

## id → nome na tela, nome curto (barra de armas), categoria, cor e o que faz.
const DATA := {
	&"lanca": {"name": "BASTONETE MEDIEVAL", "short": "BASTONETE", "slot": &"fisica", "color": Color(1.0, 0.34, 0.24),
		"desc": "Segure o clique: baixa e acerta quem vem de frente. Quebra no capacete ou no 2º golpe no peito e se refaz em 4 s."},
	&"bastao": {"name": "BASTÃO TUNG TUNG", "short": "BASTÃO", "slot": &"fisica", "color": Color(0.85, 0.62, 0.36),
		"desc": "Taco pesado, carrega sozinho. Clique: joga longe. Segure: gira sem parar."},
	&"espada": {"name": "ESPADA DE LUZ", "short": "ESPADA", "slot": &"fisica", "color": Color(0.3, 1.0, 0.95),
		"desc": "Raspa no chão e carrega. Clique: corte rápido pela esquerda. Segure: gira sem parar. Corta balas."},
	&"machado": {"name": "MACHADO DO VAZIO", "short": "MACHADO", "slot": &"fisica", "color": Color(0.72, 0.32, 1.0),
		"desc": "Clique: varre 180° à frente. Segure: vai e volta sem parar. Aparado, parte do dano passa."},
	&"pistola": {"name": "PISTOLA", "short": "PISTOLA", "slot": &"leve", "color": Color(1.0, 0.75, 0.3),
		"desc": "Clique: tiro. F: mirar. Recarrega sozinha, munição sem fim."},
	&"escopeta": {"name": "ESCOPETA REMENDADA", "short": "ESCOPETA", "slot": &"leve", "color": Color(0.95, 0.5, 0.35),
		"desc": "Dois tiros colados, arrasadores de perto. F: mirar. Recarrega com um malabarismo."},
	&"rastro": {"name": "CHAMAS", "short": "CHAMAS", "slot": &"leve", "color": Color(1.0, 0.5, 0.12),
		"desc": "Segure o clique: o escapamento cospe fogo para trás e deixa um rastro na pista."},
	&"metralhadora": {"name": "METRALHADORA", "short": "METRAL.", "slot": &"pesada", "color": Color(0.95, 0.85, 0.55),
		"desc": "Segure o clique: rajada contínua. F: mirar. Pentes só nas caixas da pista."},
	&"bazuca": {"name": "BAZUCA", "short": "BAZUCA", "slot": &"pesada", "color": Color(0.75, 0.85, 0.3),
		"desc": "Explosão que joga todo mundo longe; dois em cheio derrubam. F: mirar. Foguetes só nas caixas da pista."},
	&"nuke": {"name": "NUKE", "short": "NUKE", "slot": &"pesada", "color": Color(1.0, 0.9, 0.2),
		"desc": "Só um botão. O círculo mostra onde: aperte, e a maior explosão do jogo cai do céu e fura a couraça. Mais bombas nas caixas."},
}


## Primária de golpe (`SwordState`): bastão, espada e machado. O bastonete é estocada.
static func is_swung(id: StringName) -> bool:
	return slot_of(id) == PHYSICAL and id != LANCE


## Carrega sozinha na mão, sem raspar no chão (ADR-72, ADR-89).
static func self_charging(id: StringName) -> bool:
	return id == BAT or id == AXE


static func name_of(id: StringName) -> String:
	return DATA.get(id, {}).get("name", str(id).to_upper())


static func short_of(id: StringName) -> String:
	return DATA.get(id, {}).get("short", str(id).to_upper())


static func color_of(id: StringName) -> Color:
	return DATA.get(id, {}).get("color", Color.WHITE)


static func desc_of(id: StringName) -> String:
	return DATA.get(id, {}).get("desc", "")


## Categoria (coldre) da arma; vazia para armas desconhecidas.
static func slot_of(id: StringName) -> StringName:
	return DATA.get(id, {}).get("slot", &"")


static func category_name(slot: StringName) -> String:
	return CATEGORY_NAMES.get(slot, "")
