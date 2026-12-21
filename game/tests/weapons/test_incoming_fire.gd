extends "res://tests/test_case.gd"
## ADR-53: a mira do rival segue o seu lado com atraso e trava antes do tiro; quem anda reto
## leva, quem corta de lado escapa. O aviso na tela lista só quem mira em você.

const RivalBike := preload("res://src/vehicle/rival_bike.gd")
const IncomingFire := preload("res://src/ui/incoming_fire.gd")


class FakePlayer:
	extends Node3D
	var sim: BikeSim
	var camera: Camera3D


## Rival vindo de frente a 115 m, os dois a 35 m/s. `steer_at` = "aim" (corta assim que a mira
## começa), "lock" (corta quando ela trava) ou "" (reto). Devolve [erro lateral, travada] no tiro.
func _duel(steer_at: String) -> Array:
	var rules := JoustRules.new()
	var track := RingTrack.new()
	var stats := BikeStats.new()
	var target := BikeSim.new(stats, track)
	target.direction = 1
	target.speed = 35.0
	var rival: Node3D = RivalBike.new()
	rival.setup(track, stats, target, rules, 115.0, 0.0, -1)
	rival.call("arm_gun", 0.0, 1.0, 1.0)
	(rival.get("sim") as BikeSim).speed = 35.0
	var shot: Array = []
	rival.connect("fired", func(_o: Vector3, _d: Vector3) -> void:
		if shot.is_empty():
			shot.append_array([float(rival.get("gun_miss")), bool(rival.get("gun_locked"))]))
	var steering := false
	var dt := 1.0 / 120.0
	for i in 600:
		if not shot.is_empty():
			break
		rival.call("_physics_process", dt)
		if steer_at == "aim" and float(rival.get("gun_aim")) > 0.0:
			steering = true
		if steer_at == "lock" and bool(rival.get("gun_locked")):
			steering = true
		target.step(BikeIntent.new(0.3, 0.0, 1.0 if steering else 0.0), dt)
	rival.free()
	return shot


func test_riding_straight_gets_hit() -> void:
	var shot := _duel("")
	assert_eq(shot.size(), 2, "atirou")
	assert_true(absf(shot[0]) < IncomingFire.HIT_HALF_WIDTH, "reto: a mira está em você (erro %.2f m)" % shot[0])
	assert_true(shot[1], "o tiro sai com a mira travada")


func test_cutting_sideways_dodges() -> void:
	var early := _duel("aim")
	assert_true(absf(early[0]) > IncomingFire.HIT_HALF_WIDTH, "cortando desde o aviso: erra (%.2f m)" % early[0])
	var late := _duel("lock")
	assert_true(absf(late[0]) > IncomingFire.HIT_HALF_WIDTH, "cortando na trava: erra (%.2f m)" % late[0])


func test_warning_lists_only_who_aims_at_you() -> void:
	var rules := JoustRules.new()
	var track := RingTrack.new()
	var stats := BikeStats.new()
	var me := FakePlayer.new()
	me.sim = BikeSim.new(stats, track)
	var other := BikeSim.new(stats, track)
	var rival: Node3D = RivalBike.new()
	rival.setup(track, stats, me.sim, rules, 30.0, 0.0, -1)
	var warn: Control = IncomingFire.new()
	warn.camera_owner = me
	warn.shooters.append(rival)
	assert_eq((warn.call("threats") as Array).size(), 0, "sem mirar: nada")
	rival.set("gun_aim", 0.5)
	assert_eq((warn.call("threats") as Array).size(), 1, "mirando em você: aviso")
	(rival.get("brain") as RivalBrain).target = other
	assert_eq((warn.call("threats") as Array).size(), 0, "mirando em outro: sem aviso")
	warn.free()
	rival.free()
	me.free()
