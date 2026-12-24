extends "res://tests/test_case.gd"
## Mirando, a mira da arma fica no centro da tela: em reta, em curva, inclinada e olhando para o lado.

const Bike := preload("res://src/vehicle/bike.gd")
const GunModel := preload("res://src/weapons/gun_model.gd")
const MachineGunModel := preload("res://src/weapons/machine_gun_model.gd")
const ShotgunModel := preload("res://src/weapons/shotgun_model.gd")


class Hands extends Node:
	var intent := BikeIntent.new(1.0, 0.0, 0.0)
	func get_intent() -> BikeIntent:
		return intent


## No runner a árvore ainda não roda o _ready dos modelos.
func _wake(node: Node) -> void:
	for child in node.get_children():
		_wake(child)
	if node.get_script() != null and node.has_method("_ready") and not node.is_node_ready():
		node.call("_ready")


## Quanto a mira está fora do centro (graus: +x direita, +y acima), no pior momento do último meio segundo.
func _off(id: StringName, steer: float, look: Vector2, speed: float, track: RingTrack) -> Vector2:
	var bike: Node3D = Bike.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bike)
	if bike.get("camera") == null:
		bike.call("_ready")
		for child in bike.get_children():
			_wake(child)
	var hands := Hands.new()
	bike.call("setup", track, hands, 0.0, 0.0)
	bike.set("rules", JoustRules.new())
	bike.set("combat", true)
	bike.set("free_aim", true)
	var loadout := Loadout.new([id] as Array[StringName])
	bike.set("loadout", loadout)
	loadout.active = id
	(bike.get("gun") as GunState).drawn = id == WeaponCatalog.GUN
	hands.intent.steer = steer
	hands.intent.shield = true
	var sim: BikeSim = bike.get("sim")
	var camera: Camera3D = bike.get("camera")
	var worst := Vector2.ZERO
	for i in 120:
		sim.speed = speed
		sim.x = 0.0
		if steer != 0.0:
			sim.heading = clampf(sim.heading, -0.3, 0.3)
		bike.set("look", look)
		bike.call("_physics_process", 1.0 / 60.0)
		if i < 90:
			continue
		var pivots: Dictionary = bike.call("_pivots")
		var sight: Vector3 = {WeaponCatalog.GUN: Vector3(0, GunModel.SIGHT_Y, -0.18), WeaponCatalog.MACHINE_GUN: Vector3(0, MachineGunModel.SIGHT_Y, -0.1),
				WeaponCatalog.SHOTGUN: Vector3(0, ShotgunModel.SIGHT_Y + 0.012, -0.3)}[id]
		var p := camera.transform.affine_inverse() * ((pivots[id] as Node3D).transform * sight)
		var off := Vector2(rad_to_deg(atan2(p.x, -p.z)), rad_to_deg(atan2(p.y, -p.z)))
		if off.length() > worst.length():
			worst = off
	bike.free()
	hands.free()
	return worst


func test_sights_stay_on_the_center() -> void:
	for id: StringName in [WeaponCatalog.GUN, WeaponCatalog.MACHINE_GUN, WeaponCatalog.SHOTGUN]:
		for case: Array in [["reta", 0.0, Vector2.ZERO, 40.0], ["parada", 0.0, Vector2.ZERO, 0.0], ["curva à direita", 1.0, Vector2.ZERO, 40.0],
				["curva à esquerda", -1.0, Vector2.ZERO, 40.0], ["olhando à esquerda", 0.0, Vector2(0.5, 0.1), 40.0], ["olhando à direita", 0.0, Vector2(-0.5, -0.1), 40.0]]:
			var off := _off(id, case[1], case[2], case[3], RingTrack.new())
			assert_true(off.length() < 0.6, "%s, %s: %.1f° fora do centro" % [id, case[0], off.length()])
