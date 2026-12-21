class_name WeaponCatalog
extends RefCounted
## Catálogo das armas (ADR-54). A lança é a arma base: sempre está com o piloto e não ocupa
## espaço. As outras vão nos COLDRES (`Loadout.MAX_SLOTS`): quando estão cheios, uma arma nova
## obriga a escolher o que manter. Arma nova = uma entrada aqui + o que ela faz em `bike.gd`.

const LANCE := &"lanca"
const GUN := &"pistola"
const FIRE := &"rastro"
const BAZOOKA := &"bazuca"

## id → nome na tela, nome curto (barra de armas), cor e o que faz.
const DATA := {
	&"lanca": {"name": "LANÇA", "short": "LANÇA", "color": Color(1.0, 0.34, 0.24),
		"desc": "Clique: baixar e acertar. Aparar com F."},
	&"pistola": {"name": "PISTOLA", "short": "PISTOLA", "color": Color(1.0, 0.75, 0.3),
		"desc": "Clique: tiro. F: mirar. Sem aparar."},
	&"rastro": {"name": "RASTRO DE FOGO", "short": "FOGO", "color": Color(1.0, 0.5, 0.12),
		"desc": "Segure o clique: fogo na pista atrás da moto. Sem aparar."},
	&"bazuca": {"name": "BAZUCA", "short": "BAZUCA", "color": Color(0.75, 0.85, 0.3),
		"desc": "Um foguete: dano absurdo e todo mundo voa. Recarga lenta; foguetes só achando caixas na pista."},
}


static func name_of(id: StringName) -> String:
	return DATA.get(id, {}).get("name", str(id).to_upper())


static func short_of(id: StringName) -> String:
	return DATA.get(id, {}).get("short", str(id).to_upper())


static func color_of(id: StringName) -> Color:
	return DATA.get(id, {}).get("color", Color.WHITE)


static func desc_of(id: StringName) -> String:
	return DATA.get(id, {}).get("desc", "")
