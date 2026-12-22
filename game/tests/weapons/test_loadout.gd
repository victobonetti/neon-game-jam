extends "res://tests/test_case.gd"
## ADR-54: o rastro de fogo é uma arma de mão como a pistola; a lança fica sempre; armas nos
## coldres (no máximo Loadout.MAX_SLOTS) e, cheios, uma arma nova obriga a escolher.

const Bike := preload("res://src/vehicle/bike.gd")


class FakeInput:
	extends Node
	var intent := BikeIntent.new()

	func get_intent() -> BikeIntent:
		return intent


func test_cycle_and_select() -> void:
	var l := Loadout.new([WeaponCatalog.FIRE, WeaponCatalog.SWORD])
	assert_eq(l.order(), [WeaponCatalog.LANCE, WeaponCatalog.SWORD, WeaponCatalog.FIRE] as Array[StringName], "ordem: física, leve, pesada")
	assert_eq(l.active, WeaponCatalog.LANCE, "começa com a lança")
	l.cycle()
	assert_eq(l.active, WeaponCatalog.SWORD)
	l.cycle()
	assert_eq(l.active, WeaponCatalog.FIRE)
	l.cycle()
	assert_eq(l.active, WeaponCatalog.LANCE, "volta para a lança")
	l.cycle(-1)
	assert_eq(l.active, WeaponCatalog.FIRE, "roda para baixo volta")
	assert_true(l.select(1))
	assert_eq(l.active, WeaponCatalog.SWORD, "tecla 2 = coldre FÍSICA")
	assert_false(l.select(3), "coldre PESADA vazio")
	assert_true(l.select(2) and l.holding(WeaponCatalog.FIRE), "tecla 3 = coldre LEVE")
	assert_true(l.select(0) and l.holding(WeaponCatalog.LANCE), "tecla 1 = lança")


## ADR-72: um coldre por categoria. Uma arma nova da mesma categoria disputa a vaga.
func test_slots_are_limited() -> void:
	var l := Loadout.new([WeaponCatalog.GUN, WeaponCatalog.FIRE, WeaponCatalog.BAZOOKA])
	assert_eq(l.slots, [WeaponCatalog.GUN, WeaponCatalog.BAZOOKA] as Array[StringName], "pistola e fogo são LEVES: só uma entra")
	assert_false(l.is_full(), "falta a FÍSICA")
	assert_true(l.is_full_for(WeaponCatalog.FIRE))
	assert_true(l.add(WeaponCatalog.BAT))
	assert_true(l.is_full())
	assert_false(l.add(WeaponCatalog.SWORD), "FÍSICA ocupada pelo bastão")
	l.active = WeaponCatalog.GUN
	assert_true(l.replace(WeaponCatalog.GUN, WeaponCatalog.FIRE))
	assert_eq(l.slots, [WeaponCatalog.BAT, WeaponCatalog.FIRE, WeaponCatalog.BAZOOKA] as Array[StringName], "troca no mesmo coldre")
	assert_eq(l.active, WeaponCatalog.LANCE, "a que saiu da mão vira lança")
	assert_eq(Loadout.key_of(WeaponCatalog.MACHINE_GUN), 3, "metralhadora: tecla 4")
	var only_lance := Loadout.new()
	assert_false(only_lance.cycle(), "só a lança: nada para trocar")


func test_campaign_full_holsters_ask_what_to_keep() -> void:
	var run := CampaignRun.new()
	assert_eq(run.receive(WeaponCatalog.GUN), &"added")
	assert_eq(run.receive(WeaponCatalog.GUN), &"", "repetida")
	assert_eq(run.receive(WeaponCatalog.SWORD), &"added", "FÍSICA livre")
	assert_eq(run.receive(WeaponCatalog.FIRE), &"full", "LEVE ocupada pela pistola")
	assert_eq(run.pending_weapon, WeaponCatalog.FIRE)
	assert_eq(run.rival_of(WeaponCatalog.FIRE), WeaponCatalog.GUN)
	run.keep_weapon(WeaponCatalog.GUN)
	assert_eq(run.weapons, [WeaponCatalog.FIRE, WeaponCatalog.SWORD] as Array[StringName], "largou a pistola")
	assert_eq(run.pending_weapon, &"")
	run.receive(WeaponCatalog.BAT)
	run.keep_weapon(&"")
	assert_false(run.weapons.has(WeaponCatalog.BAT), "recusou a nova")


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
	var pair := _bike([WeaponCatalog.SWORD, WeaponCatalog.FIRE])
	var bike: Node3D = pair[0]
	var intent: BikeIntent = pair[1].intent
	intent.attack = true
	_tick(pair)
	assert_false(bike.get("flame_wanted"), "com a lança, o clique é a lança")
	intent.select = 2
	_tick(pair)
	assert_true((bike.get("loadout") as Loadout).holding(WeaponCatalog.FIRE), "tecla 3 (LEVE): pós-combustor")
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


func test_full_arsenal_screen_then_upgrades() -> void:
	var overlay: Control = preload("res://src/ui/campaign_overlay.gd").new()
	var run := CampaignRun.new()
	run.receive(WeaponCatalog.GUN)
	run.receive(WeaponCatalog.SWORD)
	run.receive(WeaponCatalog.FIRE)
	overlay.set("run", run)
	overlay.call("show_arsenal")
	assert_eq(overlay.get("_arsenal"), [WeaponCatalog.GUN, &""] as Array[StringName], "só a do mesmo coldre disputa: largar a pistola ou recusar")
	overlay.call("_pick_arsenal", WeaponCatalog.GUN)
	assert_eq(run.weapons, [WeaponCatalog.FIRE, WeaponCatalog.SWORD] as Array[StringName], "largou a pistola")
	assert_false((overlay.get("_choices") as Array).is_empty(), "segue para as melhorias")
	overlay.free()


## ADR-61/72: a arena dá o arsenal completo, duas por coldre; a tecla alterna dentro do coldre.
func test_arena_loadout_two_per_slot() -> void:
	var l := Loadout.new(WeaponCatalog.DATA.keys().filter(func(w: StringName) -> bool: return w != WeaponCatalog.LANCE), 2)
	assert_eq(l.order().size(), 7, "lança + seis armas")
	assert_true(l.select(3) and l.holding(WeaponCatalog.MACHINE_GUN), "tecla 4: a primeira PESADA")
	assert_true(l.select(3) and l.holding(WeaponCatalog.BAZOOKA), "de novo: a outra")
	assert_true(l.select(3) and l.holding(WeaponCatalog.MACHINE_GUN), "e volta")
	assert_true(l.is_full())
