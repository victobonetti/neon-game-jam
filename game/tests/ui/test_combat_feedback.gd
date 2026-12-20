extends "res://tests/test_case.gd"
## ADR-39: o dano aparece como número (âmbar piloto, ciano moto) a partir da diferença de vida.

const Feedback := preload("res://src/ui/combat_feedback.gd")


class FakeFighter:
	extends RefCounted
	var rider := 100.0
	var machine := 100.0
	var down := false
	var team := Color.BLUE
	var node: Node3D


class FakeReferee:
	extends Node
	signal struck(a: int, d: int, r: EncounterResolver.Result, p: Vector3)
	signal eliminated(i: int)
	const MAX_HEALTH := 100.0
	var fighters: Array = []


func _setup() -> Array:
	var ref := FakeReferee.new()
	for i in 2:
		var f := FakeFighter.new()
		f.node = Node3D.new()
		ref.fighters.append(f)
	var fb := Feedback.new()
	fb.referee = ref
	return [fb, ref]


func _cleanup(pair: Array) -> void:
	for f: FakeFighter in pair[1].fighters:
		f.node.free()
	pair[0].free()
	pair[1].free()


func test_rival_damage_spawns_amber_and_cyan_numbers() -> void:
	var pair := _setup()
	var fb: Control = pair[0]
	fb.call("_track_damage", 0.016)
	pair[1].fighters[1].rider -= 24.0
	pair[1].fighters[1].machine -= 10.0
	fb.call("_track_damage", 0.016)
	var floaters: Array = fb.get("_floaters")
	assert_eq(floaters.size(), 2, "um número para o piloto, outro para a moto")
	assert_eq(floaters[0].text, "-24", "dano no piloto")
	assert_eq(floaters[0].color, Feedback.AMBER, "piloto em âmbar")
	assert_eq(floaters[1].color, Feedback.CYAN, "moto em ciano")
	assert_false(floaters[0].screen, "do rival: preso a ele no mundo")
	_cleanup(pair)


func test_player_damage_goes_to_screen_with_blood() -> void:
	var pair := _setup()
	var fb: Control = pair[0]
	fb.call("_track_damage", 0.016)
	pair[1].fighters[0].rider -= 30.0
	fb.call("_track_damage", 0.016)
	var floaters: Array = fb.get("_floaters")
	assert_true(floaters[0].screen, "o seu dano aparece no meio da tela")
	assert_true((fb.get("_splats") as Array).size() >= 2, "respingos de sangue na tela")
	_cleanup(pair)


func test_small_scrapes_add_up() -> void:
	var pair := _setup()
	var fb: Control = pair[0]
	fb.call("_track_damage", 0.016)
	for i in 10:
		pair[1].fighters[1].machine -= 0.2
		fb.call("_track_damage", 0.05)
	assert_eq((fb.get("_floaters") as Array).size(), 1, "raspões viram um número só")
	_cleanup(pair)


func test_damage_you_deal_is_confirmed_at_the_sight_and_totaled() -> void:
	# ADR-41: depois do seu golpe, a perda do rival conta como sua.
	var pair := _setup()
	var fb: Control = pair[0]
	fb.call("_track_damage", 0.016)
	fb.call("_on_struck", 0, 1, EncounterResolver.Result.new(), Vector3.ZERO)
	assert_true(fb.call("is_marked", 1), "rival marcado como seu alvo")
	pair[1].fighters[1].rider -= 22.0
	pair[1].fighters[1].machine -= 9.0
	fb.call("_track_damage", 0.016)
	assert_eq(roundi(fb.get("dealt_total")), 31, "total causado na batalha")
	var center: Array = (fb.get("_floaters") as Array).filter(func(f: Dictionary) -> bool: return f.screen)
	assert_eq(center.size(), 2, "número grande e a divisão logo acima da mira")
	assert_eq(center[0].text, "31", "total do golpe")
	assert_eq(center[1].text, "PILOTO 22  MOTO 9", "divisão piloto / moto")
	_cleanup(pair)


func test_damage_between_rivals_is_not_yours() -> void:
	var pair := _setup()
	var fb: Control = pair[0]
	fb.call("_track_damage", 0.016)
	pair[1].fighters[1].rider -= 20.0
	fb.call("_track_damage", 0.016)
	assert_eq(fb.get("dealt_total"), 0.0, "sem golpe seu, não soma")
	_cleanup(pair)
