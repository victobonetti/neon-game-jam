extends "res://tests/test_case.gd"
## ADR-29: vários lutadores, escolha de alvo e energia da câmera lenta do jogador.

const Referee := preload("res://src/joust/joust_referee.gd")
const RivalBike := preload("res://src/vehicle/rival_bike.gd")

var _nodes: Array[Node] = []


func _arena(spawns: Array) -> Node:
	var rules := JoustRules.new()
	var track := RingTrack.new()
	var stats := BikeStats.new()
	var ref: Node = Referee.new()
	ref.rules = rules
	_nodes = [ref]
	for spawn: Array in spawns:
		var bike: Node3D = RivalBike.new()
		bike.setup(track, stats, null, rules, spawn[0], spawn[1], spawn[2])
		ref.call("add_fighter", bike, Color.RED)
		_nodes.append(bike)
	return ref


func _cleanup() -> void:
	for n in _nodes:
		n.free()
	_nodes.clear()


func test_target_is_the_nearest_ahead() -> void:
	# 0 anda para +s; 1 vem de frente a 60 m; 2 vem de frente a 20 m; 3 vai no mesmo sentido. Rival encara quem está na mira, ande ele para onde andar (ADR-182).
	var ref := _arena([[0.0, 0.0, 1], [60.0, 0.0, -1], [20.0, 0.0, -1], [10.0, 0.0, 1]])
	var fighters: Array = ref.get("fighters")
	assert_eq(ref.call("choose_target", 0), fighters[3], "o mais perto à frente dele")
	assert_eq(ref.call("next_opponent"), fighters[3])
	assert_eq(ref.call("choose_target", 3), fighters[2])
	fighters[3].down = true
	assert_eq(ref.call("choose_target", 0), fighters[2], "caído não conta")
	_cleanup()


func test_slow_motion_needs_energy_and_hits_refill_it() -> void:
	var ref := _arena([[0.0, 0.0, 1], [30.0, 2.3, -1]])
	var rules: JoustRules = ref.get("rules")
	var gain: float = rules.focus_gain_attack[EncounterResolver.Outcome.CHEST]
	ref.set("energy", 0.9)
	ref.call("use_skill")
	assert_false(bool(ref.get("slow_active")), "sem a carga cheia não liga")
	ref.set("energy", 0.5)
	var hit := EncounterResolver.strike(HitZones.Zone.CHEST, false, 0.8, 0.0, rules)
	ref.call("_apply_strike", 0, 1, hit)
	assert_almost_eq(float(ref.get("energy")), 0.5 + gain, 0.001, "acertar o peito enche")
	ref.set("energy", 1.0)
	ref.call("use_skill")
	assert_true(bool(ref.get("slow_active")), "com carga liga")
	ref.call("use_skill")
	assert_false(bool(ref.get("slow_active")), "tocar de novo desliga")
	ref.set("energy", 0.3)
	var before := float(ref.get("energy"))
	var parried := EncounterResolver.strike(HitZones.Zone.CHEST, false, 0.8, 0.1, rules)
	ref.call("_apply_strike", 1, 0, parried)
	assert_true(float(ref.get("energy")) > before, "aparar também enche")
	var taken := EncounterResolver.strike(HitZones.Zone.CHEST, false, 0.8, 0.0, rules)
	before = float(ref.get("energy"))
	ref.call("_apply_strike", 1, 0, taken)
	assert_eq(float(ref.get("energy")), before, "apanhar não enche")
	_cleanup()


func test_last_one_standing() -> void:
	var ref := _arena([[0.0, 0.0, 1], [100.0, 0.0, -1], [200.0, 0.0, -1]])
	var fighters: Array = ref.get("fighters")
	fighters[1].rider = 0.0
	ref.call("_check_end")
	assert_false(bool(ref.get("over")), "ainda há um rival de pé")
	assert_true(fighters[1].down)
	fighters[2].machine = 0.0
	ref.call("_check_end")
	assert_true(bool(ref.get("over")) and bool(ref.get("player_won")), "jogador é o último de pé")
	_cleanup()
