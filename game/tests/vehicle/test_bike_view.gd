extends "res://tests/test_case.gd"
## ADR-24 R-07: a moto e a visão inclinam para o lado da curva.

const Bike := preload("res://src/vehicle/bike.gd")


func _bike_with_lean(lean: float) -> Node3D:
	var bike: Node3D = Bike.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bike)
	if bike.get("camera") == null:
		bike.call("_ready")  # no runner a árvore ainda não roda o _ready
	bike.call("setup", RingTrack.new(), null, 0.0, -4.0)
	var sim: BikeSim = bike.get("sim")
	sim.lean = lean
	bike.call("sync_visuals", 0.0)
	return bike


## No runner a árvore ainda não está ativa: compõe as transformações à mão.
func _camera_basis(bike: Node3D) -> Basis:
	var camera: Camera3D = bike.get("camera")
	return bike.transform.basis * camera.transform.basis


func test_steering_right_leans_bike_and_camera_to_the_right() -> void:
	var before := ViewMode.steady
	for steady: bool in [false, true]:
		ViewMode.steady = steady
		var bike := _bike_with_lean(deg_to_rad(40.0))
		var right := _camera_basis(bike).x
		assert_true(right.dot(Vector3.UP) < 0.0, "lado direito da visão desce ao virar à direita")
		var roll := rad_to_deg(asin(-right.dot(Vector3.UP)))
		# 65% da inclinação na clássica; na firme (ADR-120), 12%.
		assert_almost_eq(roll, 4.8 if steady else 26.0, 0.5, "firme: %s" % steady)
		bike.free()
	ViewMode.steady = before


func test_steering_left_leans_to_the_left() -> void:
	var bike := _bike_with_lean(deg_to_rad(-40.0))
	assert_true(_camera_basis(bike).x.dot(Vector3.UP) > 0.0, "lado direito da visão sobe ao virar à esquerda")
	bike.free()
