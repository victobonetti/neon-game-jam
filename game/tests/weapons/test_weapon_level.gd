extends "res://tests/test_case.gd"
## ADR-174: a dificuldade de cada arma aparece na carta dela.


func test_every_weapon_has_a_level() -> void:
	for id: StringName in WeaponCatalog.DATA:
		assert_true(WeaponCatalog.level_of(id) in [1, 2, 3], id)


## Quem está começando acha uma fácil em cada escolha.
func test_every_choice_has_an_easy_one() -> void:
	for slot in WeaponCatalog.CATEGORIES:
		assert_true(WeaponCatalog.DATA.keys().any(func(id: StringName) -> bool:
			return WeaponCatalog.slot_of(id) == slot and WeaponCatalog.level_of(id) == 1), slot)


func test_only_weapon_cards_show_it() -> void:
	var levels := func(data: Dictionary) -> Array:
		var card := ChoiceCard.make(0, data, CampaignRun.new())
		var found := card.get_children().filter(func(c: Node) -> bool: return c is ChoiceCard.Level).map(func(c: Node) -> int: return c.get("level"))
		card.free()
		return found
	assert_eq(levels.call({"weapon_id": WeaponCatalog.NUKE}), [3])
	assert_eq(levels.call({"weapon_id": WeaponCatalog.DRONE}), [1])
