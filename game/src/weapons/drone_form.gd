class_name DroneForm
extends RefCounted
## A evolução do drone (ADR-146): nasce micro, e cada carta dele é um nível. O nível dá corpo, tamanho e
## números; a carta prende nele uma peça que se vê. `parts` guarda as cartas, um bit para cada, e viaja nas
## regras da arma (`drone_parts`): assim o drone de cada um aparece igual em todas as telas.

const TOP := 5
const NAMES: Array[String] = ["MICRO", "VESPA", "CAÇADOR", "PREDADOR", "COLOSSO"]
## A ordem é o bit: carta nova entra no fim.
const PARTS: Array[StringName] = [&"bateria_extra", &"casco_duro", &"faro", &"bala_pesada", &"rancor", &"cacador", &"dupla",
		&"fogo_cerrado", &"doca", &"elo_vital", &"nucleo_guerra"]
const FLY_SIZE: Array[float] = [1.0, 1.25, 1.5, 1.75, 2.0]  ## × o modelo, no ar
const HAND_SIZE: Array[float] = [0.34, 0.36, 0.38, 0.4, 0.42]
const HIT_SIZE: Array[float] = [0.65, 0.75, 0.85, 0.95, 1.15]  ## m em volta dele que uma bala pega
const DAMAGE_STEP := 0.1  ## por nível, sobre o dano de fábrica
const HEALTH_STEP := 0.2


static func bit(id: StringName) -> int:
	var i := PARTS.find(id)
	return 1 << i if i >= 0 else 0


static func parts_of(ids: Array) -> int:
	var out := 0
	for id: StringName in ids:
		out |= bit(id)
	return out


static func has(parts: int, id: StringName) -> bool:
	return parts & bit(id) != 0


static func level(parts: int) -> int:
	var n := 1
	for i in PARTS.size():
		n += parts >> i & 1
	return mini(n, TOP)


static func name_of(parts: int) -> String:
	return NAMES[level(parts) - 1]


## O que o nível muda nos números, no formato das melhorias.
static func mods(parts: int) -> Array:
	if parts == 0:
		return []
	var up := level(parts) - 1
	return [["drone_parts", "=", parts], ["drone_rider", "*", 1.0 + DAMAGE_STEP * up], ["drone_machine", "*", 1.0 + DAMAGE_STEP * up], ["drone_health", "*", 1.0 + HEALTH_STEP * up]]
