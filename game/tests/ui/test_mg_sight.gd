extends "res://tests/test_case.gd"
## Mira da metralhadora (ADR-80): fica vermelha só com um adversário de pé na linha de tiro.

const Referee := preload("res://src/joust/joust_referee.gd")
const Hud := preload("res://src/ui/joust_hud.gd")


func test_red_only_on_standing_enemy() -> void:
	var track := RingTrack.new()
	var referee: Node = Referee.new()
	referee.set("rules", JoustRules.new())
	var bikes: Array[ServerBike] = []
	for s: float in [0.0, 25.0]:
		var bike := ServerBike.new()
		bike.setup(track, preload("res://src/vehicle/bike_stats_default.tres"), referee.get("rules"), PvpRun.new(), [s, 0.0, 1])
		(Engine.get_main_loop() as SceneTree).root.add_child(bike)
		bikes.append(bike)
		referee.call("add_fighter", bike, Color.WHITE)
	var eye := bikes[0].sim.pose() * Vector3(0, 1.7, 0)
	var hud: Control = Hud.new()
	hud.set("referee", referee)
	var chest: Vector3 = bikes[1].sim.pose() * Vector3(0, 1.2, 0)
	var f: Object = referee.get("fighters")[1]
	assert_true(hud.call("_on_target", eye, chest))
	assert_false(hud.call("_on_target", eye, chest + Vector3.UP * 4.0), "acima dele")
	f.set("side", 0)
	referee.get("fighters")[0].set("side", 0)
	assert_false(hud.call("_on_target", eye, chest), "companheiro")
	f.set("side", 1)
	f.set("down", true)
	assert_false(hud.call("_on_target", eye, chest), "já caiu")
	for n: Node in [hud, bikes[0], bikes[1], referee]:
		n.free()
