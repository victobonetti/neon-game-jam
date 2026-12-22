class_name Loadout
extends RefCounted
## O que o piloto carrega (ADR-54, por categoria no ADR-72): a lança, sempre, mais um coldre
## por categoria de arma: FÍSICA, LEVE e PESADA (`WeaponCatalog.CATEGORIES`). As teclas são
## fixas: 1 lança, 2 física, 3 leve, 4 pesada. R e a roda passam por todas em ordem.
## A arena livre (ADR-61) deixa levar mais de uma por categoria (`per_slot`): aí a mesma tecla
## alterna entre as armas daquele coldre.

const MAX_SLOTS := 3  ## coldres: um por categoria

var slots: Array[StringName] = []  ## armas guardadas, sempre na ordem das categorias
var active: StringName = WeaponCatalog.LANCE
var per_slot := 1  ## armas por categoria


func _init(weapons: Array = [], p_per_slot: int = 1) -> void:
	per_slot = maxi(1, p_per_slot)
	for w in weapons:
		add(w)


## Lança primeiro, depois os coldres na ordem física, leve, pesada.
func order() -> Array[StringName]:
	var out: Array[StringName] = [WeaponCatalog.LANCE]
	out.append_array(slots)
	return out


func has(id: StringName) -> bool:
	return id == WeaponCatalog.LANCE or slots.has(id)


## Armas guardadas numa categoria.
func in_slot(slot: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for w in slots:
		if WeaponCatalog.slot_of(w) == slot:
			out.append(w)
	return out


## O coldre desta arma já está ocupado (é preciso largar uma para levar esta).
func is_full_for(id: StringName) -> bool:
	return in_slot(WeaponCatalog.slot_of(id)).size() >= per_slot


## Todos os coldres cheios.
func is_full() -> bool:
	for c in WeaponCatalog.CATEGORIES:
		if in_slot(c).size() < per_slot:
			return false
	return true


## Guarda a arma no coldre dela. Falso se já tem, se não tem categoria ou se o coldre está cheio.
func add(id: StringName) -> bool:
	if has(id) or WeaponCatalog.slot_of(id) == &"" or is_full_for(id):
		return false
	slots.append(id)
	_sort()
	return true


## Larga `old` e guarda `new`.
func replace(old: StringName, new: StringName) -> bool:
	var i := slots.find(old)
	if i < 0 or has(new):
		return false
	slots[i] = new
	_sort()
	if active == old:
		active = WeaponCatalog.LANCE
	return true


## Próxima arma (`dir` = +1 ou −1). Devolve verdadeiro se mudou.
func cycle(dir: int = 1) -> bool:
	var list := order()
	if list.size() < 2:
		return false
	var i := list.find(active)
	active = list[posmod(i + dir, list.size())]
	return true


## Escolhe pela tecla: 0 = lança, 1 = física, 2 = leve, 3 = pesada. Com duas armas no mesmo
## coldre, apertar de novo alterna. Devolve verdadeiro se mudou.
func select(index: int) -> bool:
	if index == 0:
		if active == WeaponCatalog.LANCE:
			return false
		active = WeaponCatalog.LANCE
		return true
	if index < 1 or index > WeaponCatalog.CATEGORIES.size():
		return false
	var list := in_slot(WeaponCatalog.CATEGORIES[index - 1])
	if list.is_empty():
		return false
	var i := list.find(active)
	if i >= 0 and list.size() == 1:
		return false
	active = list[(i + 1) % list.size()] if i >= 0 else list[0]
	return true


## Tecla (0 a 3) da arma: 0 lança, 1 física, 2 leve, 3 pesada.
static func key_of(id: StringName) -> int:
	return WeaponCatalog.CATEGORIES.find(WeaponCatalog.slot_of(id)) + 1


func holding(id: StringName) -> bool:
	return active == id


func _sort() -> void:
	var keyed := slots.duplicate()
	keyed.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ka := key_of(a)
		var kb := key_of(b)
		return ka < kb if ka != kb else WeaponCatalog.DATA.keys().find(a) < WeaponCatalog.DATA.keys().find(b))
	slots.assign(keyed)
