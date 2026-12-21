extends "res://tests/test_case.gd"
## ADR-66: no sandbox a luta não termina e o boneco caído é substituído no mesmo lugar.

const Referee := preload("res://src/joust/joust_referee.gd")
const RivalBike := preload("res://src/vehicle/rival_bike.gd")


func test_endless_fight_replaces_downed_rival() -> void:
	var rules := JoustRules.new()
	var track := RingTrack.new()
	var ref: Node = Referee.new()
	ref.rules = rules
	ref.set("endless", true)
	var bikes: Array[Node3D] = []
	for spawn: Array in [[0.0, 1], [60.0, -1], [90.0, -1]]:
		var bike: Node3D = RivalBike.new()
		bike.setup(track, BikeStats.new(), null, rules, spawn[0], 0.0, spawn[1])
		bikes.append(bike)
	ref.call("add_fighter", bikes[0], Color.RED)
	ref.call("add_fighter", bikes[1], Color.BLUE)
	var fighters: Array = ref.get("fighters")
	fighters[1].rider = 0.0
	ref.call("_check_end")
	assert_true(bool(fighters[1].down))
	assert_false(bool(ref.get("over")), "a luta continua")
	ref.call("replace_fighter", 1, bikes[2], Color.BLUE)
	assert_eq(fighters.size(), 2)
	assert_false(bool(fighters[1].down), "boneco novo de pé")
	ref.free()
	for bike in bikes:
		bike.free()
