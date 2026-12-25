class_name DroneForm
extends RefCounted
## A evolução do drone (ADR-146, ADR-149): nasce pequeno e cresce com a raridade das cartas dele, em
## qualquer ordem (ADR-158): prata 2, ouro 3, mais um com outra carta, prismática 5. É só visual: nada na tela avisa, e os números são os das cartas. `parts` guarda as cartas, um
## bit para cada, e viaja nas regras da arma (`drone_parts`): o drone de cada um aparece igual em todas as telas.

const TOP := 5
## A ordem é o bit: carta nova entra no fim.
const PARTS: Array[StringName] = [&"bateria_extra", &"casco_duro", &"faro", &"bala_pesada", &"rancor", &"cacador", &"dupla",
		&"fogo_cerrado", &"doca", &"elo_vital", &"nucleo_guerra"]
const FLY_SIZE: Array[float] = [1.0, 1.25, 1.5, 1.6, 1.8]  ## × o modelo, no ar
const HAND_SIZE: Array[float] = [0.34, 0.36, 0.38, 0.29, 0.28]

static var _levels := {}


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
	if parts == 0:
		return 1
	if not _levels.has(parts):
		var best := 0
		var n := 0
		for i in PARTS.size():
			if parts >> i & 1:
				n += 1
				best = maxi(best, int(UpgradeCatalog.find(PARTS[i]).tier))
		_levels[parts] = TOP if best == UpgradeCatalog.PRISMATIC else best + 2 + mini(1, n - 1)
	return _levels[parts]
