class_name Loadout
extends RefCounted
## O que o piloto carrega (ADR-54): a lança, sempre, mais até `MAX_SLOTS` armas nos coldres, e
## qual delas está na mão. A ordem da troca é lança → coldre 1 → coldre 2 → lança. As teclas
## 1, 2, 3 escolhem direto (1 = lança).

const MAX_SLOTS := 2

var slots: Array[StringName] = []
var active: StringName = WeaponCatalog.LANCE
var capacity := MAX_SLOTS  ## coldres; a arena livre dá um a mais (ADR-61)


func _init(weapons: Array = [], slots_count: int = MAX_SLOTS) -> void:
	capacity = slots_count
	for w in weapons:
		add(w)


## Lança primeiro, depois os coldres.
func order() -> Array[StringName]:
	var out: Array[StringName] = [WeaponCatalog.LANCE]
	out.append_array(slots)
	return out


func has(id: StringName) -> bool:
	return id == WeaponCatalog.LANCE or slots.has(id)


func is_full() -> bool:
	return slots.size() >= capacity


## Guarda a arma num coldre livre. Falso se já tem ou se não cabe.
func add(id: StringName) -> bool:
	if has(id) or is_full():
		return false
	slots.append(id)
	return true


## Larga `old` e põe `new` no mesmo coldre.
func replace(old: StringName, new: StringName) -> bool:
	var i := slots.find(old)
	if i < 0 or has(new):
		return false
	slots[i] = new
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


## Escolhe pela posição (0 = lança). Devolve verdadeiro se mudou.
func select(index: int) -> bool:
	var list := order()
	if index < 0 or index >= list.size() or list[index] == active:
		return false
	active = list[index]
	return true


func holding(id: StringName) -> bool:
	return active == id
