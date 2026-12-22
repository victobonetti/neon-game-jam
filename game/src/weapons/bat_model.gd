extends "res://src/weapons/sword_model.gd"
## Bastão do Tung Tung Tung Sahur (ADR-71): taco de madeira enorme no lugar da espada de neon.
## Mesma mecânica e mesma interface do SwordModel (pose, charge, swinging, scraping): carregado,
## a madeira clareia e ganha um halo quente; o golpe deixa um rastro claro e, raspando no chão,
## solta lascas em vez de faíscas.

const WOOD := Color(0.72, 0.5, 0.28)


func _ready() -> void:
	core_color = WOOD
	glow_color = Color(1.0, 0.75, 0.4)
	var grip := LowPoly.material(Color(0.35, 0.22, 0.12))
	var dark := LowPoly.material(Color(0.45, 0.3, 0.16))
	# Pomo e cabo fino com fita.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0, 0.14), Vector3(0, 0, 0.1)]),
			PackedVector2Array([Vector2(0.06, 0.06), Vector2(0.06, 0.06)]), 8), dark)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, 0.1), Vector3(0, 0, -0.35), 0.035, 0.038, 7), grip)
	_blade = Node3D.new()
	add_child(_blade)
	_core_mat = LowPoly.material(WOOD)
	# Corpo do taco: afina no cabo e engorda até a ponta arredondada.
	var pts := PackedVector3Array()
	var radii := PackedVector2Array()
	var stations := [[-0.35, 0.038], [-length * 0.35, 0.06], [-length * 0.7, 0.13], [-length * 0.93, 0.15], [-length, 0.09]]
	for st: Array in stations:
		pts.append(Vector3(0, 0, float(st[0])))
		radii.append(Vector2.ONE * float(st[1]))
	LowPoly.part(_blade, LowPoly.tube(pts, radii, 9, 2.0, Vector3.UP), _core_mat)
	# Anéis escuros da madeira e uma rachadura.
	for z: float in [-length * 0.55, -length * 0.78]:
		LowPoly.part(_blade, LowPoly.tube(PackedVector3Array([Vector3(0, 0, z + 0.02), Vector3(0, 0, z - 0.02)]),
				PackedVector2Array([Vector2.ONE * 0.13, Vector2.ONE * 0.135]), 9), dark)
	LowPoly.part(_blade, LowPoly.box(Vector3(0.13, 0.03, -length * 0.82), Vector3(0.01, 0.015, 0.45)), grip)
	_glow_mat = _additive(glow_color, 0.0)
	_glow = LowPoly.part(_blade, LowPoly.tube(pts, PackedVector2Array([Vector2.ONE * 0.06, Vector2.ONE * 0.09,
			Vector2.ONE * 0.2, Vector2.ONE * 0.22, Vector2.ONE * 0.14]), 8), _glow_mat)
	_sparks = CPUParticles3D.new()
	_sparks.top_level = true
	_sparks.amount = 30
	_sparks.lifetime = 0.45
	_sparks.emitting = false
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 60.0
	_sparks.initial_velocity_min = 1.5
	_sparks.initial_velocity_max = 4.0
	_sparks.gravity = Vector3(0, -12, 0)
	var chip := BoxMesh.new()
	chip.size = Vector3(0.05, 0.02, 0.06)
	chip.material = LowPoly.material(Color(0.6, 0.42, 0.22))
	_sparks.mesh = chip
	add_child(_sparks)
	_swing_trail = _Trail.new()
	_swing_trail.life = 0.2
	_swing_trail.color = Color(1.0, 0.9, 0.7)
	add_child(_swing_trail)
	_ground_trail = _Trail.new()
	_ground_trail.life = 0.5
	_ground_trail.color = Color(0.55, 0.4, 0.25)
	add_child(_ground_trail)
