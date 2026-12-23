extends "res://src/weapons/sword_model.gd"
## Bastão do Tung Tung Tung Sahur (ADR-71): taco de madeira enorme no lugar da espada de neon.
## Mesma mecânica e mesma interface do SwordModel (pose, charge, swinging, scraping): carregado,
## ganha um halo quente de energia; o golpe deixa um rastro claro e, raspando no chão,
## solta lascas em vez de faíscas.

const WOOD := Color(0.72, 0.5, 0.28)


func _ready() -> void:
	core_color = WOOD
	glow_color = Color(1.0, 0.75, 0.4)
	var tape := LowPoly.material(Color(0.3, 0.17, 0.1), 0.0, 0.0, LowPoly.Finish.CLOTH)
	var wood := LowPoly.material(WOOD, 0.0, 0.0, LowPoly.Finish.WOOD)
	var burnt := LowPoly.material(Color(0.2, 0.11, 0.05), 0.0, 0.0, LowPoly.Finish.WOOD)
	var iron := LowPoly.material(Color(0.34, 0.34, 0.38), 0.9)
	# Pomo torneado e cabo com fita enrolada, gasta e um pouco solta na ponta.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, 0.1), Vector3.BACK, PackedVector2Array([Vector2(-0.02, 0.036), Vector2(0, 0.052), Vector2(0.012, 0.06), Vector2(0.03, 0.06), Vector2(0.042, 0.05), Vector2(0.046, 0.03), Vector2(0.046, 0)]), 20), wood)
	var profile := PackedVector2Array([Vector2(-0.1, 0.035)])
	for i in 14:
		var z := -0.1 + i * 0.032
		profile.append(Vector2(z + 0.002, 0.039))
		profile.append(Vector2(z + 0.026, 0.0375))
		profile.append(Vector2(z + 0.032, 0.0355))
	LowPoly.part(self, LowPoly.lathe(Vector3.ZERO, Vector3.FORWARD, profile, 16), tape)
	LowPoly.part(self, LowPoly.box(Vector3(0.03, -0.03, -0.37), Vector3(0.004, 0.05, 0.02), Basis(Vector3.FORWARD, 0.4)), tape)
	_blade = Node3D.new()
	add_child(_blade)
	# Corpo do taco: afina no cabo e engorda até a ponta arredondada.
	var pts := PackedVector3Array()
	var radii := PackedVector2Array()
	var stations := [[-0.34, 0.038], [-length * 0.35, 0.06], [-length * 0.7, 0.13], [-length * 0.93, 0.15], [-length * 0.985, 0.12], [-length, 0.06]]
	for st: Array in stations:
		pts.append(Vector3(0, 0, float(st[0])))
		radii.append(Vector2.ONE * float(st[1]))
	LowPoly.part(_blade, LowPoly.tube(pts, radii, 9, 2.0, Vector3.UP), wood)
	# Frisos queimados, duas cintas de ferro rebitadas, cravos e uma rachadura.
	for z: float in [0.42, 0.45, 0.48]:
		LowPoly.part(_blade, LowPoly.lathe(Vector3(0, 0, -length * z), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.07), Vector2(0.001, 0.087 + (z - 0.42) * 0.72), Vector2(0.02, 0.09 + (z - 0.42) * 0.72), Vector2(0.021, 0.07)]), 20), burnt)
	for z: float in [0.6, 0.9]:
		var r := 0.121 if z < 0.7 else 0.153
		LowPoly.part(_blade, LowPoly.lathe(Vector3(0, 0, -length * z), Vector3.FORWARD, PackedVector2Array([Vector2(0, r - 0.02), Vector2(0.002, r), Vector2(0.05, r + 0.002), Vector2(0.052, r - 0.02)]), 24), iron)
		for k in 8:
			var out := Vector3(cos(k * TAU / 8.0), sin(k * TAU / 8.0), 0.0)
			LowPoly.part(_blade, LowPoly.bolt(Vector3(0, 0, -length * z - 0.026) + out * r, out, 0.009, 0.006), iron)
	for i in 14:
		var a := i * 2.4
		var z := -length * lerpf(0.66, 0.86, float(i % 7) / 6.0)
		var out := Vector3(cos(a), sin(a), 0.0)
		LowPoly.part(_blade, LowPoly.lathe(Vector3(0, 0, z) + out * 0.12, out, PackedVector2Array([Vector2(0, 0.013), Vector2(0.026, 0.013), Vector2(0.03, 0.009), Vector2(0.075, 0.0)]), 8), iron)
	LowPoly.part(_blade, LowPoly.box(Vector3(0.137, 0.045, -length * 0.8), Vector3(0.01, 0.006, 0.4), Basis(Vector3.FORWARD, 0.3)), burnt)
	LowPoly.fuse(self, [], GunModel.INK)
	LowPoly.fuse(_blade, [], GunModel.INK)
	_glow_mat = _energy(glow_color, 0.22)
	_glow = LowPoly.part(_blade, LowPoly.tube(pts, PackedVector2Array([Vector2.ONE * 0.046, Vector2.ONE * 0.07,
			Vector2.ONE * 0.145, Vector2.ONE * 0.168, Vector2.ONE * 0.135, Vector2.ONE * 0.07]), 8), _glow_mat)
	_set_glow(0.0)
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
	_sparks.mesh = ImpactFx.shard_mesh(0.06, Color(0.6, 0.42, 0.22), true)
	add_child(_sparks)
	_swing_trail = _Trail.new()
	_swing_trail.life = 0.2
	_swing_trail.color = Color(1.0, 0.9, 0.7)
	add_child(_swing_trail)
	_ground_trail = _Trail.new()
	_ground_trail.life = 0.5
	_ground_trail.color = Color(0.55, 0.4, 0.25)
	add_child(_ground_trail)


## A madeira precisa continuar à vista por baixo da energia.
func _set_glow(power: float) -> void:
	_glow_mat.set_shader_parameter("power", power * 0.5)
