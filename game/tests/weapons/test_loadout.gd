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
	var l := Loadout.new([WeaponCatalog.GUN, WeaponCatalog.FIRE])
	assert_eq(l.active, WeaponCatalog.LANCE, "começa com a lança")
	l.cycle()
	assert_eq(l.active, WeaponCatalog.GUN)
	l.cycle()
	assert_eq(l.active, WeaponCatalog.FIRE)
	l.cycle()
	assert_eq(l.active, WeaponCatalog.LANCE, "volta para a lança")
	l.cycle(-1)
	assert_eq(l.active, WeaponCatalog.FIRE, "roda para baixo volta")
	assert_true(l.select(1))
	assert_eq(l.active, WeaponCatalog.GUN, "tecla 2 = primeiro coldre")
	assert_false(l.select(5), "coldre que não existe")


func test_slots_are_limited() -> void:
	var l := Loadout.new([WeaponCatalog.GUN, WeaponCatalog.FIRE])
	assert_eq(l.slots.size(), Loadout.MAX_SLOTS)
	assert_true(l.is_full())
	assert_false(l.add(&"outra"), "não cabe")
	l.active = WeaponCatalog.GUN
	assert_true(l.replace(WeaponCatalog.GUN, &"outra"))
	assert_eq(l.slots, [&"outra", WeaponCatalog.FIRE] as Array[StringName], "troca no mesmo coldre")
	assert_eq(l.active, WeaponCatalog.LANCE, "a que saiu da mão vira lança")
	var only_lance := Loadout.new()
	assert_false(only_lance.cycle(), "só a lança: nada para trocar")


func test_campaign_full_holsters_ask_what_to_keep() -> void:
	var run := CampaignRun.new()
	assert_eq(run.receive(WeaponCatalog.GUN), &"added")
	assert_eq(run.receive(WeaponCatalog.GUN), &"", "repetida")
	assert_eq(run.receive(WeaponCatalog.FIRE), &"added")
	assert_eq(run.receive(&"nova"), &"full", "coldres cheios")
	assert_eq(run.pending_weapon, &"nova")
	run.keep_weapon(WeaponCatalog.GUN)
	assert_eq(run.weapons, [&"nova", WeaponCatalog.FIRE] as Array[StringName], "largou a pistola")
	assert_eq(run.pending_weapon, &"")
	run.receive(&"mais_uma")
	run.keep_weapon(&"")
	assert_false(run.weapons.has(&"mais_uma"), "recusou a nova")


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
	var pair := _bike([WeaponCatalog.GUN, WeaponCatalog.FIRE])
	var bike: Node3D = pair[0]
	var intent: BikeIntent = pair[1].intent
	intent.attack = true
	_tick(pair)
	assert_false(bike.get("flame_wanted"), "com a lança, o clique é a lança")
	intent.select = 2
	_tick(pair)
	assert_true((bike.get("loadout") as Loadout).holding(WeaponCatalog.FIRE), "tecla 3: fogo na mão")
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
	var right := sim.forward_vector().cross(sim.surface_up()).normalized()
	var offset := ground - sim.world_position()
	assert_true(offset.dot(right) < -0.3, "as chamas ficam à esquerda")
	assert_true(offset.dot(sim.forward_vector()) < -0.5, "e atrás da moto, fora da vista")
	pair[1].free()
	bike.free()


func test_full_arsenal_screen_then_upgrades() -> void:
	var overlay: Control = preload("res://src/ui/campaign_overlay.gd").new()
	var run := CampaignRun.new()
	run.receive(WeaponCatalog.GUN)
	run.receive(WeaponCatalog.FIRE)
	run.receive(&"nova")
	overlay.set("run", run)
	overlay.call("show_arsenal")
	assert_eq((overlay.get("_arsenal") as Array).size(), 3, "largar pistola, largar fogo ou recusar")
	overlay.call("_pick_arsenal", WeaponCatalog.FIRE)
	assert_eq(run.weapons, [WeaponCatalog.GUN, &"nova"] as Array[StringName], "largou o fogo")
	assert_false((overlay.get("_choices") as Array).is_empty(), "segue para as melhorias")
	overlay.free()


## ADR-61: a arena dá o arsenal completo, com um coldre a mais.
func test_arena_loadout_has_room_for_three() -> void:
	var l := Loadout.new([WeaponCatalog.GUN, WeaponCatalog.BAZOOKA, WeaponCatalog.FIRE], 3)
	assert_eq(l.order(), [WeaponCatalog.LANCE, WeaponCatalog.GUN, WeaponCatalog.BAZOOKA, WeaponCatalog.FIRE])
	assert_true(l.select(3) and l.holding(WeaponCatalog.FIRE), "tecla 4 = fogo")
	assert_true(l.is_full())
