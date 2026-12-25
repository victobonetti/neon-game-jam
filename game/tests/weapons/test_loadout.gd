extends "res://tests/test_case.gd"
## ADR-54, ADR-72, ADR-73: coldres por categoria (primária, secundária, pesada) e a troca de arma.

const Bike := preload("res://src/vehicle/bike.gd")


class FakeInput:
	extends Node
	var intent := BikeIntent.new()

	func get_intent() -> BikeIntent:
		return intent


func test_cycle_and_select() -> void:
	var l := Loadout.new([WeaponCatalog.FIRE, WeaponCatalog.BAZOOKA])
	assert_eq(l.order(), [WeaponCatalog.LANCE, WeaponCatalog.FIRE, WeaponCatalog.BAZOOKA] as Array[StringName], "primária, secundária, pesada")
	assert_eq(l.active, WeaponCatalog.LANCE, "começa com a primária")
	l.cycle()
	assert_eq(l.active, WeaponCatalog.FIRE)
	l.cycle(-1)
	l.cycle(-1)
	assert_eq(l.active, WeaponCatalog.BAZOOKA, "roda para baixo volta")
	assert_true(l.select(1) and l.holding(WeaponCatalog.FIRE), "tecla 2 = SECUNDÁRIA")
	assert_true(l.select(2) and l.holding(WeaponCatalog.BAZOOKA), "tecla 3 = PESADA")
	assert_true(l.select(0) and l.holding(WeaponCatalog.LANCE), "tecla 1 = PRIMÁRIA")
	assert_false(Loadout.new().select(2), "coldre PESADA vazio")


## ADR-73: o bastonete é a primária padrão; outra primária entra no lugar dele.
func test_one_weapon_per_slot() -> void:
	var l := Loadout.new([WeaponCatalog.SWORD, WeaponCatalog.GUN, WeaponCatalog.FIRE])
	assert_eq(l.slots, [WeaponCatalog.SWORD, WeaponCatalog.GUN] as Array[StringName], "sem bastonete; só uma secundária")
	assert_eq(l.active, WeaponCatalog.SWORD)
	assert_true(l.holding_primary(), "a espada também apara")
	assert_false(l.add(WeaponCatalog.LANCE), "coldre ocupado")
	assert_true(l.add(WeaponCatalog.BAZOOKA))


## Moto sem a cena (só a lógica das armas; o visual precisa da árvore rodando).
func _bike(weapons: Array) -> Array:
	var bike: Node3D = Bike.new()
	bike.set("sim", BikeSim.new(BikeStats.new(), RingTrack.new()))
	bike.call("set_weapons", weapons)
	return [bike, FakeInput.new()]


## Um tick do que a moto faz com as armas: troca, fogo e o que sobra para a lança e a aura.
func _tick(pair: Array) -> void:
	var bike: Node3D = pair[0]
	var i: BikeIntent = pair[1].intent
	var attack: bool = bike.call("weapon_input", i, i.attack)
	var lance: LanceState = bike.get("lance_state")
	var shield := i.shield and (bike.get("loadout") as Loadout).holding(WeaponCatalog.LANCE)
	lance.step(attack, shield, 1.0 / 120.0, JoustRules.new())
	i.swap = false
	i.select = -1


func test_fire_is_a_hand_weapon_fired_with_the_click() -> void:
	var pair := _bike([WeaponCatalog.LANCE, WeaponCatalog.FIRE])
	var bike: Node3D = pair[0]
	var intent: BikeIntent = pair[1].intent
	intent.attack = true
	_tick(pair)
	assert_false(bike.get("flame_wanted"), "com a lança, o clique é a lança")
	intent.select = 1
	_tick(pair)
	assert_true((bike.get("loadout") as Loadout).holding(WeaponCatalog.FIRE), "tecla 2 (SECUNDÁRIA): chamas")
	assert_true(bike.get("flame_wanted"), "clique seguro solta o fogo")
	assert_true((bike.get("lance_state") as LanceState).holstered, "lança no coldre")
	assert_false((bike.get("gun") as GunState).drawn, "pistola no coldre")
	intent.shield = true
	_tick(pair)
	assert_false((bike.get("lance_state") as LanceState).shielding, "sem aparar com o fogo na mão")
	intent.attack = false
	_tick(pair)
	assert_false(bike.get("flame_wanted"), "soltou o clique: sem fogo")
	intent.swap = true
	_tick(pair)
	assert_true((bike.get("loadout") as Loadout).holding(WeaponCatalog.LANCE), "R volta para a lança")
	var ground: Vector3 = bike.call("flame_ground")
	var sim: BikeSim = bike.get("sim")
	var offset := ground - sim.world_position()
	assert_true(offset.dot(sim.forward_vector()) < -1.5, "as chamas ficam atrás da roda de trás (ADR-72)")
	assert_true((bike.call("flame_direction") as Vector3).dot(sim.forward_vector()) < -0.99, "o jato vai para trás")
	pair[1].free()
	bike.free()


## ADR-61/72/73: a arena dá o arsenal completo; a tecla alterna dentro do coldre.
func test_arena_loadout_many_per_slot() -> void:
	var l := Loadout.new(WeaponCatalog.DATA.keys(), 3)
	assert_eq(l.order().size(), 9, "três por coldre")
	assert_true(l.select(2) and l.holding(WeaponCatalog.MACHINE_GUN), "tecla 3: a primeira PESADA")
	assert_true(l.select(2) and l.holding(WeaponCatalog.BAZOOKA), "de novo: a outra")
	assert_true(l.select(2) and l.holding(WeaponCatalog.NUKE), "e a terceira")
	assert_true(l.select(2) and l.holding(WeaponCatalog.MACHINE_GUN), "e volta: nesta arena só cabem três")


## Cada arma com as próprias regras: bastão diferente da espada, sem mexer na base.
func test_bike_uses_rules_per_weapon() -> void:
	var pair := _bike([WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.GUN])
	var bike: Node3D = pair[0]
	assert_true(bike.call("rules_of", WeaponCatalog.BAT).sword_push > bike.call("rules_of", WeaponCatalog.SWORD).sword_push)
	bike.call("build_weapon_rules", func(id: StringName) -> Array: return [["gun_ammo", "+", 4]] if id == WeaponCatalog.GUN else [])
	bike.call("refill_ammo")
	assert_eq((bike.get("gun") as GunState).ammo, 10, "pente estendido cheio")
	assert_eq((bike.get("rules") as JoustRules).gun_ammo, 6, "base intacta")
	pair[1].free()
	bike.free()
