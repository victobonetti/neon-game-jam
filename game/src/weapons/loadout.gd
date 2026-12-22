class_name Loadout
extends RefCounted
## O que o piloto carrega (ADR-54, por categoria no ADR-72 e ADR-73): um coldre por categoria:
## PRIMÁRIA, SECUNDÁRIA e PESADA (`WeaponCatalog.CATEGORIES`). A primária nunca fica vazia: sem
## outra, é o bastonete medieval. Teclas fixas: 1 primária, 2 secundária, 3 pesada. R e a roda
## passam por todas em ordem. A arena livre (ADR-61) deixa levar mais de uma por categoria
## (`per_slot`): aí a mesma tecla alterna entre as armas daquele coldre.

var slots: Array[StringName] = []  ## armas guardadas, sempre na ordem das categorias
var active: StringName = WeaponCatalog.LANCE
var per_slot := 1  ## armas por categoria


func _init(weapons: Array = [], p_per_slot: int = 1) -> void:
	per_slot = maxi(1, p_per_slot)
	for w in weapons:
		add(w)
	if in_slot(WeaponCatalog.PHYSICAL).is_empty():
		add(WeaponCatalog.LANCE)
	active = slots[0]


## Primárias, secundárias e pesadas, nessa ordem.
func order() -> Array[StringName]:
	return slots.duplicate()


func has(id: StringName) -> bool:
	return slots.has(id)


## Armas guardadas numa categoria.
func in_slot(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for w in slots:
		if WeaponCatalog.slot_of(w) == slot:
			out.append(w)
	return out


## Guarda a arma no coldre dela. Falso se já tem, se não tem categoria ou se o coldre está cheio.
func add(id: StringName) -> bool:
	var slot := WeaponCatalog.slot_of(id)
	if has(id) or slot == &"" or in_slot(slot).size() >= per_slot:
		return false
	slots.append(id)
	_sort()
	return true


## Próxima arma (`dir` = +1 ou −1). Devolve verdadeiro se mudou.
func cycle(dir: int = 1) -> bool:
	if slots.size() < 2:
		return false
	active = slots[posmod(slots.find(active) + dir, slots.size())]
	return true


## Escolhe pela tecla: 0 = primária, 1 = secundária, 2 = pesada. Com mais de uma arma no mesmo
## coldre, apertar de novo alterna. Devolve verdadeiro se mudou.
func select(index: int) -> bool:
	if index < 0 or index >= WeaponCatalog.CATEGORIES.size():
		return false
	var list := in_slot(WeaponCatalog.CATEGORIES[index])
	if list.is_empty():
		return false
	var i := list.find(active)
	if i >= 0 and list.size() == 1:
		return false
	active = list[(i + 1) % list.size()] if i >= 0 else list[0]
	return true


## Tecla (0 a 2) da arma: 0 primária, 1 secundária, 2 pesada.
static func key_of(id: StringName) -> int:
	return WeaponCatalog.CATEGORIES.find(WeaponCatalog.slot_of(id))


func holding(id: StringName) -> bool:
	return active == id


## A arma na mão é de corpo a corpo (dá para aparar com ela, ADR-73).
func holding_primary() -> bool:
	return WeaponCatalog.slot_of(active) == WeaponCatalog.PHYSICAL


func _sort() -> void:
	var ids := WeaponCatalog.DATA.keys()
	slots.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ka := key_of(a)
		var kb := key_of(b)
		return ka < kb if ka != kb else ids.find(a) < ids.find(b))
