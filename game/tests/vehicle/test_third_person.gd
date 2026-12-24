extends "res://tests/test_case.gd"
## ADR-95: terceira pessoa é uma opção; a mesma câmera recua para trás da moto e mirar volta ao olho.

const Bike := preload("res://src/vehicle/bike.gd")


func _bike() -> Node3D:
	var bike: Node3D = Bike.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(bike)
	if bike.get("camera") == null:
		bike.call("_ready")  # no runner a árvore ainda não roda o _ready
	bike.call("setup", RingTrack.new(), null, 10.0, 0.0)
	bike.call("sync_visuals", 0.0)
	return bike


func _wait(bike: Node3D) -> void:
	for i in 40:
		bike.call("sync_visuals", 1.0 / 60.0)


func test_switches_both_ways_and_aims_from_the_eye() -> void:
	var was := ViewMode.third
	ViewMode.third = false
	var bike := _bike()
	var camera: Camera3D = bike.get("camera")
	var inside: Node3D = bike.get("_inside")
	assert_true(camera.position.z < 0.5 and not bike.call("seen_from_outside"), "começa no olho")
	ViewMode.third = true
	_wait(bike)
	assert_true(bike.call("seen_from_outside") and camera.position.z > 2.0 and camera.position.x > 0.5, "por cima do ombro direito")
	ViewMode.centered = true
	_wait(bike)
	assert_true(camera.position.z > 2.5 and camera.position.y > 2.0 and absf(camera.position.x) < 0.05, "ou atrás e acima da moto")
	assert_false(inside.visible, "sem os braços da primeira pessoa")
	bike.set("aiming", true)
	_wait(bike)
	assert_true(camera.position.z < 0.5 and inside.visible, "mirando, volta ao olho")
	bike.set("aiming", false)
	ViewMode.third = false
	_wait(bike)
	assert_true(camera.position.z < 0.5 and inside.visible)
	bike.free()
	ViewMode.third = was
	ViewMode.centered = false


## Olhar para os lados gira em volta da moto; para cima, a câmera não entra no chão.
func test_camera_orbits_the_bike() -> void:
	var was := ViewMode.third
	ViewMode.third = true
	ViewMode.centered = true
	var bike := _bike()
	var camera: Camera3D = bike.get("camera")
	bike.set("look", Vector2(PI * 0.5, 0.0))
	bike.call("sync_visuals", 0.0)
	assert_true(camera.position.x > 2.5 and absf(camera.position.z) < 0.5, "olhando à esquerda, fica à direita")
	bike.set("look", Vector2(0.0, deg_to_rad(50.0)))
	bike.call("sync_visuals", 0.0)
	assert_true(camera.position.y >= 0.55)
	bike.free()
	ViewMode.third = was
	ViewMode.centered = false


## Rente ao muro, passa para o ombro livre em vez de atravessar a parede.
func test_shoulder_camera_stays_between_the_walls() -> void:
	var was := ViewMode.third
	ViewMode.third = true
	ViewMode.centered = false
	var bike := _bike()
	var sim: BikeSim = bike.get("sim")
	var camera: Camera3D = bike.get("camera")
	for dir: int in [1, -1]:
		for x: float in [-1.0, 0.0, 1.0]:
			sim.direction = dir
			sim.x = x * (sim.track.half_width - sim.stats.wall_margin)
			_wait(bike)
			var at := bike.transform * camera.position
			var across := sim.x + (at - sim.world_position()).dot(sim.track.outward(sim.s))
			assert_true(absf(across) < sim.track.half_width, "sentido %d, x %.1f: câmera em %.2f de %.2f" % [dir, sim.x, across, sim.track.half_width])
	bike.free()
	ViewMode.third = was
