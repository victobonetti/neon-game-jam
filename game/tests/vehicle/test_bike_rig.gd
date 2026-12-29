extends "res://tests/test_case.gd"
## ADR-186: a moto de peças que reagem. Cada situação mexe as peças certas, e tudo volta ao lugar.

const RivalModel := preload("res://src/characters/rival_model.gd")
const RiderArmsModel := preload("res://src/characters/rider_arms_model.gd")
const DT := 1.0 / 60.0


func _run(rig: BikeRig, p: Dictionary, seconds: float) -> Array[StringName]:
	var seen: Array[StringName] = []
	for i in int(seconds / DT):
		rig.step(DT, p)
		seen.append_array(rig.events)
	return seen


## Quanto a peça girou em relação ao repouso (rad).
func _turned(rig: BikeRig, part: int) -> float:
	return rig.frame_of(part).basis.get_rotation_quaternion().get_angle()


func test_throttle_uncovers_the_turbines() -> void:
	var rig := BikeRig.new()
	_run(rig, {"speed": 0.0}, 0.5)
	assert_true(rig.gas.x < 0.02, "parada, tudo fechado")
	var first := 0.0
	var later := 0.0
	for i in 60:
		rig.step(DT, {"speed": 10.0, "accel": 12.0})
		if first == 0.0 and rig.gas.x > 0.5:
			first = i * DT
		if later == 0.0 and rig.second.x > 0.5:
			later = i * DT
	assert_true(rig.gas.x > 0.9 and rig.second.x > 0.8, "carcaças abertas")
	assert_true(later > first + 0.02, "a de baixo abre depois da de cima (%.2f, %.2f)" % [first, later])
	var tail := Vector3(0.33, 0.78, 1.05)
	assert_true((rig.frame_of(BikeRig.TOP_R) * tail).y > tail.y + 0.1, "a de cima levanta")
	tail.y = 0.36
	assert_true((rig.frame_of(BikeRig.LOW_R) * tail).y < tail.y - 0.08, "a de baixo desce")
	assert_true(rig.jets[0] > 0.6 and rig.lamps.y > 1.0, "chama e rotor acesos")


func test_turbo_opens_all_and_vents_after() -> void:
	var rig := BikeRig.new()
	var seen := _run(rig, {"speed": 50.0, "turbo": true}, 1.0)
	assert_eq(seen.count(&"turbo"), 1, "uma ignição só")
	assert_true(rig.over.x > 0.95 and rig.jets[10] > 0.8, "o pós-queimador do meio acende")
	assert_true((rig.frame_of(BikeRig.SHOULDER_R) * Vector3(0.05, 1.09, -0.4)).y > 1.1, "ombreira aberta")
	seen = _run(rig, {"speed": 40.0}, 0.4)
	assert_true(seen.has(&"vent") and rig.cool.x > 0.8 and rig.jets[11] > 0.5, "o radiador sobe e solta vapor")
	_run(rig, {"speed": 0.0}, 2.0)
	assert_true(rig.cool.x < 0.02 and rig.jets[11] < 0.02, "e recolhe")


func test_brake_opens_the_jaw_and_the_flaps() -> void:
	var rig := BikeRig.new()
	var seen := _run(rig, {"speed": 30.0, "accel": -30.0}, 0.4)
	assert_true(seen.has(&"brake"), "avisa que freou")
	assert_true((rig.frame_of(BikeRig.FLAP) * Vector3(0, 1.1, 1.2)).y > 1.25, "o freio de ar em pé")
	assert_true((rig.frame_of(BikeRig.JAW) * Vector3(0, 0.5, -1.6)).y < 0.36, "o queixo abre")
	assert_true(rig.jets[8] > 0.8 and rig.lamps.w > 3.0, "retrofoguetes e luz de freio")
	# Trocar de lado com o acelerador fundo também tira velocidade para a frente: não é freada.
	rig = BikeRig.new()
	_run(rig, {"speed": 30.0, "accel": -30.0, "gas": 1.0}, 0.4)
	assert_true(rig.halt.x < 0.3 and rig.gas.x > 0.4, "acelerando para o lado, ela não freia (%.2f)" % rig.halt.x)


func test_side_jets_push_the_right_way() -> void:
	var rig := BikeRig.new()
	_run(rig, {"speed": 20.0, "side": 25.0}, 0.3)
	assert_true(rig.jets[4] > 0.8 and rig.jets[5] < 0.3, "indo para a direita, cospe pela esquerda")
	rig = BikeRig.new()
	_run(rig, {"speed": 10.0, "yaw_rate": 4.0}, 0.3)
	assert_true(rig.jets[5] > rig.jets[4] and rig.jets[6] > rig.jets[7], "virando à esquerda, o par é cruzado")


func test_hits_shake_the_struck_side_and_settle() -> void:
	var rig := BikeRig.new()
	_run(rig, {"speed": 0.0}, 0.3)
	rig.hit(1.0, 1.0)
	var right := 0.0
	var left := 0.0
	for i in 12:
		rig.step(DT, {"speed": 0.0})
		right = maxf(right, rig.loose_of(BikeRig.PANEL_R).length())
		left = maxf(left, rig.loose_of(BikeRig.PANEL_L).length())
	assert_true(right > 0.08 and right > left * 1.6, "a chapa do lado do golpe sente mais (%.2f, %.2f)" % [right, left])
	_run(rig, {"speed": 0.0}, 2.0)
	assert_true(rig.loose_of(BikeRig.PANEL_R) == Vector3.ZERO, "e assenta")


func test_wild_input_never_breaks_a_part() -> void:
	var rig := BikeRig.new()
	for i in 900:
		var dt := 0.05 if i % 7 == 0 else 0.008
		rig.step(dt, {"speed": 60.0 * absf(sin(i * 0.3)), "accel": 60.0 * sin(i * 1.7), "side": 80.0 * cos(i * 0.9), "yaw_rate": 9.0 * sin(i * 0.4), "turbo": i % 50 < 20, "air": i % 90 < 30, "fall": 20.0})
		if i % 11 == 0:
			rig.hit(1.2, signf(sin(i)))
		if i % 40 == 0:
			rig.dash(Vector3(1, 0, 0))
		for part in range(1, BikeRig.COUNT):
			var at := BikeRig.pivot_of(part)
			if not (rig.frame_of(part) * at).is_finite() or (rig.frame_of(part) * at).distance_to(at) > 0.45:
				assert_true(false, "peça %d fugiu no passo %d" % [part, i])
				return
	assert_true(true, "todas no lugar")


func test_every_frame_builds_and_loses_plates() -> void:
	for f in 3:
		var m: Node3D = RivalModel.new()
		var colors: Dictionary = RivalModel.PALETTES[0].duplicate()
		colors.frame = f
		m.set("palette", colors)
		m._ready()
		var mech: MechBike = m.get("mech")
		assert_true(mech.get_child_count() <= 4, "chassi %d: malha, traço, vidro e jatos (%d)" % [f, mech.get_child_count()])
		var tris: int = mech.body.mesh.surface_get_array_index_len(0) / 3
		assert_true(tris > 5000 and tris < 20000, "chassi %d com %d triângulos (a antiga tinha 22 mil)" % [f, tris])
		var used := {}
		for uv: Vector2 in mech.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] as PackedVector2Array:
			used[int(uv.y * 0.5 + 0.05)] = true
		assert_eq(used.size(), BikeRig.COUNT, "as 32 peças existem no chassi %d" % f)
		assert_eq(mech.wear_out(0.3).size(), 0, "arranhada, inteira")
		assert_eq(mech.wear_out(0.75).size(), 4, "batida, perde quatro")
		assert_eq(mech.wear_out(0.75).size(), 0, "uma vez cada")
		mech.rig.step(DT, {})
		assert_eq(mech.rig.pose[BikeRig.PANEL_L * 2 + 1].w, 0.0, "a que caiu some da moto")
		m.free()


func test_solid_is_closed_and_faces_out() -> void:
	var mesh := LowPoly.solid(PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0.2, 0.2, 2), Vector3(0.8, 0.2, 2), Vector3(0.8, 0.8, 2), Vector3(0.2, 0.8, 2)]), 0.02)
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var volume := 0.0
	for i in range(0, index.size(), 3):
		volume += v[index[i]].cross(v[index[i + 2]]).dot(v[index[i + 1]]) / 6.0  # a frente no Godot é o horário
	assert_true(absf(volume - 1.31) < 0.06, "volume de um tronco de pirâmide: %.3f" % volume)


## ADR-187: a primeira pessoa mostra a mesma moto, com a mesma conta.
func test_first_person_is_the_same_bike() -> void:
	var cab: Node3D = (load("res://src/vehicle/bike_cockpit_model.gd") as GDScript).new()
	cab._ready()
	var mech: MechBike = cab.get("mech")
	assert_eq(mech.frame, MechBike.Frame.LEAO, "o chassi do jogador")
	var ride := BikeMotion.new()
	ride.steer = 0.5
	var bars: Transform3D = cab.call("move", ride)
	for i in 30:
		cab.call("react", DT, {"speed": 40.0, "turbo": true})
	assert_true(mech.rig.over.x > 0.9 and mech.rig.bars.is_equal_approx((cab.transform.affine_inverse() * bars)), "peças abertas e guidão virado")
	# A de fora usa as mesmas peças: o que caiu numa visão falta na outra.
	var out: Node3D = RivalModel.new()
	out.set("palette", RiderOutside.PALETTE)
	out._ready()
	out.call("share", mech.rig, ride)
	mech.wear_out(0.5)
	assert_true((out.get("mech") as MechBike).rig.lost.has(BikeRig.CHEEK_R), "a chapa perdida é uma só")
	out.call("knock", 1.0, 1.0)
	out.call("set_damage", 0.2, 0.0)
	assert_true(mech.rig.wear > 0.0, "o corpo de fora não conserta a moto")
	# Trocar de cores no PvP troca o chassi e mantém o estado.
	var colors: Dictionary = RiderOutside.PALETTE.duplicate()
	colors.frame = MechBike.Frame.JAVALI
	cab.call("dress", colors)
	assert_true((cab.get("mech") as MechBike).frame == MechBike.Frame.JAVALI and (cab.get("rig") as BikeRig).lost.has(BikeRig.CHEEK_R), "outro chassi, mesma batida")
	out.free()
	cab.free()


## As mãos da primeira pessoa fecham no guidão da moto.
func test_hands_meet_the_bars() -> void:
	var root := Vector3(0.28, 1.068, -0.53)  # o punho da malha: de x 0,27 a 0,43
	var dir := (Vector3(0.416, 1.058, -0.49) - root).normalized()
	for p: Vector3 in [RiderArmsModel.RIGHT_GRIP_START, RiderArmsModel.RIGHT_GRIP_END]:
		var along := (p - root).dot(dir)
		assert_true(p.distance_to(root + dir * along) < 0.004 and along > 0.0 and along < 0.14, "punho em cima do cano (%.3f)" % along)
