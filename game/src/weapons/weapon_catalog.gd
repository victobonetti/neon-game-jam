class_name WeaponCatalog
extends RefCounted
## Catálogo das armas (ADR-54; categorias no ADR-72, revistas no ADR-73). Cada arma tem uma
## CATEGORIA, e cada categoria é um coldre (`Loadout`): PRIMÁRIA (bastonete medieval, bastão
## tung tung, espada de luz, machado do vazio, escudo de choque), SECUNDÁRIA (pistola, escopeta, chamas, granada
## de luz, besta) e PESADA (metralhadora, bazuca, nuke, drone).
## O bastonete é a primária padrão: outra primária entra no lugar dele. Os números das armas
## ficam em `WeaponStats`. Arma nova = uma entrada aqui, outra lá + o que ela faz em `bike.gd`.

const LANCE := &"lanca"
const GUN := &"pistola"
const FIRE := &"rastro"  ## pós-combustor (ADR-72; antes, lança-chamas na mão)
const BAZOOKA := &"bazuca"
const SWORD := &"espada"
const BAT := &"bastao"
const AXE := &"machado"  ## Machado do Vazio (ADR-89)
const SHIELD := &"escudo"  ## Escudo de choque (ADR-136)
const MACHINE_GUN := &"metralhadora"
const SHOTGUN := &"escopeta"  ## ADR-91
const NUKE := &"nuke"  ## ADR-92
const FLASH := &"granada"  ## Granada de luz (ADR-142)
const CROSSBOW := &"besta"  ## Besta de neon (ADR-142)
const DRONE := &"drone"  ## ADR-142

const PHYSICAL := &"fisica"
const LIGHT := &"leve"
const HEAVY := &"pesada"
const CATEGORIES: Array[StringName] = [&"fisica", &"leve", &"pesada"]
const CATEGORY_NAMES := {&"fisica": "PRIMÁRIA", &"leve": "SECUNDÁRIA", &"pesada": "PESADA"}

## Quanto a arma pede de quem joga (ADR-174): mira, tempo certo e o que acontece quando se erra.
## Não mede a força dela.
const LEVELS: Array[String] = ["FÁCIL", "MÉDIA", "DIFÍCIL"]

## id → nome na tela, nome curto (barra de armas), categoria, dificuldade (1 a 3), cor e o que faz.
const DATA := {
	&"lanca": {"name": "BASTONETE MEDIEVAL", "short": "BASTONETE", "slot": &"fisica", "level": 2, "color": Color(1.0, 0.34, 0.24),
		"desc": "A mais longa. Segure o clique: acerta quem vem de frente. Quebra no capacete ou no 2º golpe no peito e se refaz em 4 s."},
	&"bastao": {"name": "BASTÃO TUNG TUNG", "short": "BASTÃO", "slot": &"fisica", "level": 1, "color": Color(0.85, 0.62, 0.36),
		"desc": "Taco pesado, carrega sozinho. Clique: joga longe. Segure: gira até cansar."},
	&"espada": {"name": "ESPADA DE LUZ", "short": "ESPADA", "slot": &"fisica", "level": 2, "color": Color(0.3, 1.0, 0.95),
		"desc": "Raspa no chão e carrega. Clique: corte rápido. Segure: gira. Corta balas."},
	&"machado": {"name": "MACHADO DO VAZIO", "short": "MACHADO", "slot": &"fisica", "level": 1, "color": Color(0.72, 0.32, 1.0),
		"desc": "Clique: varre 180° à frente. Segure: vai e volta sem parar. Aparado, parte do dano passa."},
	&"pistola": {"name": "PISTOLA", "short": "PISTOLA", "slot": &"leve", "level": 2, "color": Color(1.0, 0.75, 0.3),
		"desc": "Clique: tiro. Aparar: mira. Recarrega sozinha, munição sem fim."},
	&"escopeta": {"name": "ESCOPETA REMENDADA", "short": "ESCOPETA", "slot": &"leve", "level": 2, "color": Color(0.95, 0.5, 0.35),
		"desc": "Dois tiros colados, arrasadores de perto. Aparar: mira."},
	&"rastro": {"name": "CHAMAS", "short": "CHAMAS", "slot": &"leve", "level": 1, "color": Color(1.0, 0.5, 0.12),
		"desc": "Segure o clique: o escapamento cospe fogo para trás e deixa um rastro na pista."},
	&"metralhadora": {"name": "METRALHADORA", "short": "METRAL.", "slot": &"pesada", "level": 2, "color": Color(0.95, 0.85, 0.55),
		"desc": "Segure o clique: rajada contínua. Aparar: mira. Pentes só nas caixas da pista."},
	&"bazuca": {"name": "BAZUCA", "short": "BAZUCA", "slot": &"pesada", "level": 2, "color": Color(0.75, 0.85, 0.3),
		"desc": "Explosão que joga todo mundo longe; dois em cheio derrubam. Aparar: mira. Foguetes só nas caixas da pista."},
	&"nuke": {"name": "NUKE", "short": "NUKE", "slot": &"pesada", "level": 3, "color": Color(1.0, 0.9, 0.2),
		"desc": "Só um botão. O círculo mostra onde: aperte, e a maior explosão do jogo cai do céu e fura a couraça. Mais bombas nas caixas."},
	## No fim: a rede manda o índice da arma.
	&"escudo": {"name": "ESCUDO DE CHOQUE", "short": "ESCUDO", "slot": &"fisica", "level": 3, "color": Color(0.3, 0.85, 1.0),
		"desc": "Clique: arremessa e volta. Aparar: abre na frente; aberto, bata com a moto em alta."},
	&"granada": {"name": "GRANADA DE LUZ", "short": "GRANADA", "slot": &"leve", "level": 3, "color": Color(1.0, 0.95, 0.78),
		"desc": "Clique: joga à frente. O clarão cega os rivais, nunca você, e cego leva +30% de dano."},
	&"besta": {"name": "BESTA DE NEON", "short": "BESTA", "slot": &"leve", "level": 3, "color": Color(1.0, 0.25, 0.5),
		"desc": "Segure para carregar, solte para atirar. Cheia, dói muito. Aparar: mira."},
	&"drone": {"name": "DRONE CAÇADOR", "short": "DRONE", "slot": &"pesada", "level": 1, "color": Color(1.0, 0.42, 0.22),
		"desc": "Clique: ele voa reto, gruda no primeiro rival e atira por 6 s. Suas mãos ficam livres. Mais drones nas caixas."},
}


## Primária de golpe (`SwordState`): bastão, espada e machado. O bastonete é estocada e o escudo abre.
static func is_swung(id: StringName) -> bool:
	return slot_of(id) == PHYSICAL and id != LANCE and id != SHIELD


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


## 1 = fácil, 2 = média, 3 = difícil; 0 para armas desconhecidas.
static func level_of(id: StringName) -> int:
	return DATA.get(id, {}).get("level", 0)


## Categoria (coldre) da arma; vazia para armas desconhecidas.
static func slot_of(id: StringName) -> StringName:
	return DATA.get(id, {}).get("slot", &"")


static func category_name(slot: StringName) -> String:
	return CATEGORY_NAMES.get(slot, "")
