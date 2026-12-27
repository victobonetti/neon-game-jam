extends "res://tests/test_case.gd"
## ADR-178: o drone que persegue o jogador aparece para ele.


class Fight:
	extends Node
	signal drone_struck(by: int, point: Vector3)
	var over := false
	var it := Gadgets.new(self)
	func gadgets() -> Gadgets:
		return it


func test_only_the_drones_after_you() -> void:
	var fight := Fight.new()
	fight.it.drones = [{"id": 1, "target": -1}, {"id": 2, "target": 0}, {"id": 3, "target": 1}] as Array[Dictionary]
	var alert := DroneAlert.new()
	alert.referee = fight
	assert_eq(alert.hunters().map(func(d: Dictionary) -> int: return d.id), [2])
	fight.over = true
	assert_true(alert.hunters().is_empty(), "acabou a luta")
	alert.free()
	fight.it = null
	fight.free()


func test_the_arrow_points_where_to_turn() -> void:
	assert_true(DroneAlert.edge_dir(Vector3(5, 0, -1)).x > 0.9, "à direita")
	assert_true(DroneAlert.edge_dir(Vector3(-5, 0, 1)).x < -0.9, "à esquerda, um pouco atrás")
	assert_true(DroneAlert.edge_dir(Vector3(0, 6, -1)).y < -0.9, "acima")
	assert_true(DroneAlert.edge_dir(Vector3(0.1, 2, 4)).y > 0.9, "atrás: para baixo")
