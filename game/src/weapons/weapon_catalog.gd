class_name WeaponCatalog
extends RefCounted
## Catálogo das armas (ADR-54, coldres por categoria no ADR-72). A lança é a arma base: sempre
## está com o piloto e não ocupa coldre. As outras têm uma CATEGORIA, e cada categoria é um
## coldre (`Loadout`): FÍSICA (bastão, espada), LEVE (pistola, pós-combustor) e PESADA
## (metralhadora, bazuca). Uma arma nova da mesma categoria obriga a escolher qual fica.
## Arma nova = uma entrada aqui + o que ela faz em `bike.gd`.

const LANCE := &"lanca"
const GUN := &"pistola"
const FIRE := &"rastro"  ## pós-combustor (ADR-72; antes, lança-chamas na mão)
const BAZOOKA := &"bazuca"
const SWORD := &"espada"
const BAT := &"bastao"
const MACHINE_GUN := &"metralhadora"

const PHYSICAL := &"fisica"
const LIGHT := &"leve"
const HEAVY := &"pesada"
const CATEGORIES: Array[StringName] = [&"fisica", &"leve", &"pesada"]
const CATEGORY_NAMES := {&"fisica": "FÍSICA", &"leve": "LEVE", &"pesada": "PESADA"}

## id → nome na tela, nome curto (barra de armas), categoria, cor e o que faz.
const DATA := {
	&"lanca": {"name": "LANÇA", "short": "LANÇA", "slot": &"", "color": Color(1.0, 0.34, 0.24),
		"desc": "Clique: baixar e acertar. Aparar com F."},
	&"bastao": {"name": "BASTÃO", "short": "BASTÃO", "slot": &"fisica", "color": Color(0.85, 0.62, 0.36),
		"desc": "Taco de madeira enorme. Carrega sozinho na mão. Clique: bastonada vertical pela esquerda."},
	&"espada": {"name": "ESPADA DE NEON", "short": "ESPADA", "slot": &"fisica", "color": Color(0.3, 1.0, 0.95),
		"desc": "Raspa no chão à esquerda e carrega. Clique: corte vertical enorme pela esquerda. Corta balas."},
	&"pistola": {"name": "PISTOLA", "short": "PISTOLA", "slot": &"leve", "color": Color(1.0, 0.75, 0.3),
		"desc": "Clique: tiro. F: mirar. Sem aparar."},
	&"rastro": {"name": "PÓS-COMBUSTOR", "short": "PÓS-COMB.", "slot": &"leve", "color": Color(1.0, 0.5, 0.12),
		"desc": "Segure o clique: o escapamento cospe fogo para trás e deixa um rastro em chamas na pista."},
	&"metralhadora": {"name": "METRALHADORA", "short": "METRAL.", "slot": &"pesada", "color": Color(0.95, 0.85, 0.55),
		"desc": "Segure o clique: rajada contínua, pente enorme, muito dano. F: mirar. Recarga demorada."},
	&"bazuca": {"name": "BAZUCA", "short": "BAZUCA", "slot": &"pesada", "color": Color(0.75, 0.85, 0.3),
		"desc": "Um foguete: dano absurdo e todo mundo voa. F: mirar. Recarga lenta; foguetes só achando caixas na pista."},
}


static func name_of(id: StringName) -> String:
	return DATA.get(id, {}).get("name", str(id).to_upper())


static func short_of(id: StringName) -> String:
	return DATA.get(id, {}).get("short", str(id).to_upper())


static func color_of(id: StringName) -> Color:
	return DATA.get(id, {}).get("color", Color.WHITE)


static func desc_of(id: StringName) -> String:
	return DATA.get(id, {}).get("desc", "")


## Categoria (coldre) da arma; vazia para a lança e armas desconhecidas.
static func slot_of(id: StringName) -> StringName:
	return DATA.get(id, {}).get("slot", &"")


static func category_name(slot: StringName) -> String:
	return CATEGORY_NAMES.get(slot, "")
