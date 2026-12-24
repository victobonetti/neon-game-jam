class_name Armor
extends RefCounted
## Couraça pela arma na mão (ADR-109). Quem chega perto para bater aguenta mais tiro; quem carrega arma
## pesada fica descoberto. Vale para todos: jogador, rivais e o online.
## - PRIMÁRIA: a couraça fecha em `RAISE` s e cai na hora em que a arma sai da mão;
## - SECUNDÁRIA: nada muda;
## - PESADA: leva mais dano de tudo que fere de verdade.
## A nuke fura a couraça.

const RAISE := 0.7  ## s com a primária na mão até a couraça fechar: trocar no susto não salva
const PLATED := {&"bullet": 0.75, &"blast": 0.75}  ## tipo de dano → multiplicador com a couraça fechada
const PLATED_SHOTGUN := 0.85  ## a escopeta também se expõe: a couraça segura menos
const EXPOSED := 1.2  ## com arma pesada: balas, explosões e golpes


## O que a arma `id` faz com quem a segura, para as cartas; vazio = nada.
static func text(id: StringName) -> String:
	match WeaponCatalog.slot_of(id):
		WeaponCatalog.PHYSICAL:
			return "TIROS EM VOCÊ -%d%%" % roundi((1.0 - float(PLATED[&"bullet"])) * 100.0)
		WeaponCatalog.HEAVY:
			return "DANO EM VOCÊ +%d%%" % roundi((EXPOSED - 1.0) * 100.0)
	return ""


## Couraça de 0 (aberta) a 1 (fechada) depois de `dt` s com `held` na mão.
static func step(plate: float, held: StringName, dt: float) -> float:
	return move_toward(plate, 1.0, dt / RAISE) if WeaponCatalog.slot_of(held) == WeaponCatalog.PHYSICAL else 0.0


## Multiplicador do dano recebido. `by`: a arma que feriu, se importa.
static func taken(plate: float, held: StringName, kind: StringName, by: StringName = &"") -> float:
	if by == WeaponCatalog.NUKE:
		return 1.0
	if WeaponCatalog.slot_of(held) == WeaponCatalog.HEAVY:
		return EXPOSED if kind in [&"bullet", &"blast", &"melee"] else 1.0
	var full := PLATED_SHOTGUN if by == WeaponCatalog.SHOTGUN else float(PLATED.get(kind, 1.0))
	return lerpf(1.0, full, plate)
