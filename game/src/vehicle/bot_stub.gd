extends Node3D
## O lugar do modelo de um bot no servidor (ADR-78): responde ao que a moto pede e não desenha nada.

const TURRET := Vector3(0.0, 2.15, -0.6)  ## m: boca da metralhadora do Blindado, aproximada

var palette := {}
var style: StringName = &""
var lance_pivot: Node3D = null
var speed := 0.0


func show_lance(_state: LanceState, _rules: JoustRules, _ratio: float) -> void:
	pass


func show_gun(_drawn: bool, _dir: Vector3) -> void:
	pass


func show_torch(_held: bool, _firing: bool) -> void:
	pass


func gun_kick() -> void:
	pass


func aim_turret(_dir: Vector3) -> void:
	pass


func muzzle_world() -> Vector3:
	return (get_parent() as Node3D).transform * TURRET


func knock(_amount: float, _side: float = 0.0) -> void:
	pass


func flash(_color: Color, _strength: float = 1.0) -> void:
	pass


func set_damage(_rider: float, _machine: float) -> void:
	pass


func detach_rider() -> Node3D:
	return null


func set_phase(_phase: int) -> void:
	pass


func set_overdrive(_on: bool) -> void:
	pass


func open_bay(_seconds: float) -> void:
	pass


func light_turbine(_seconds: float) -> void:
	pass


func run_over() -> void:
	pass


func wreck() -> void:
	pass
