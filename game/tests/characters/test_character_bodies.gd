extends "res://tests/test_case.gd"
## ADR-86: personagens esculpidos com esqueleto e as animações por mola.

const RivalModel := preload("res://src/characters/rival_model.gd")
const RiderArms := preload("res://src/characters/rider_arms_model.gd")
const BODY_BONES: Array[String] = ["pelvis", "spine", "chest", "neck", "head", "pauldron_l", "pauldron_r", "arm_l", "arm_r", "fore_l", "fore_r",
	"hand_l", "hand_r", "thigh_l", "thigh_r", "shin_l", "shin_r", "foot_l", "foot_r"]


func _colors() -> Dictionary:
	return RivalModel.PALETTES[0]


func _body(model: StringName) -> RiderBody:
	var b := RiderBody.new()
	b.setup(model, _colors(), Color.BLACK)
	return b


func _bone(b: RiderBody, name: String) -> Transform3D:
	return b.skin.pose(b.skin.skeleton.find_bone(name))


func test_every_sculpture_has_the_skeleton() -> void:
	for model: StringName in [&"rider", &"ariete", &"rainha", &"sahur"]:
		var b := _body(model)
		for bone in BODY_BONES:
			assert_true(b.skin.skeleton.find_bone(bone) >= 0, "%s tem o osso %s" % [model, bone])
		b.free()


func test_left_hand_goes_where_the_weapon_is() -> void:
	var b := _body(&"rider")
	var grip := Transform3D(Basis.IDENTITY, Vector3(-0.42, 1.2, -0.4))
	for i in 90:
		b.animate(1.0 / 60.0, {"speed": 20.0, "grip": grip})
	assert_true(_bone(b, "hand_l").origin.distance_to(grip.origin) < 0.01, "punho esquerdo na arma")
	assert_true(_bone(b, "hand_r").origin.distance_to(b._bar(true, 0.0).origin) < 0.01, "a direita continua no guidão")
	b.free()


func test_body_leans_into_the_curve_and_the_foot_comes_out() -> void:
	var b := _body(&"rider")
	for i in 60:
		b.animate(1.0 / 60.0, {"speed": 25.0})
	var straight := _bone(b, "head").origin
	var foot := _bone(b, "foot_l").origin
	for i in 60:
		b.animate(1.0 / 60.0, {"speed": 25.0, "yaw_rate": 2.5})  # esquerda
	assert_true(_bone(b, "head").origin.x < straight.x - 0.05, "o corpo cai para dentro da curva")
	assert_true(_bone(b, "foot_l").origin.x < foot.x - 0.05, "o pé de dentro sai da pedaleira no cavalo de pau")
	b.free()


func test_hit_whips_the_body_and_it_settles() -> void:
	var b := _body(&"rider")
	for i in 90:
		b.animate(1.0 / 60.0, {"speed": 20.0})
	var rest := _bone(b, "head").origin
	b.hit(1.0, 1.0)
	var far := 0.0
	for i in 20:
		b.animate(1.0 / 60.0, {"speed": 20.0})
		far = maxf(far, _bone(b, "head").origin.distance_to(rest))
	assert_true(far > 0.08, "o golpe joga a cabeça longe (%.3f m)" % far)
	for i in 180:
		b.animate(1.0 / 60.0, {"speed": 20.0})
	assert_true(_bone(b, "head").origin.distance_to(rest) < 0.03, "e ele volta a pilotar")
	b.free()


func test_springs_are_stable_at_any_frame_rate() -> void:
	for fps: float in [12.0, 30.0, 60.0, 240.0]:
		var spring := Spring3.new(6.0, 0.42)
		spring.kick(Vector3(16, 0, 0))
		var top := 0.0
		for i in int(fps * 2.0):
			spring.step(Vector3.ZERO, 1.0 / fps)
			top = maxf(top, absf(spring.value.x))
		assert_true(top < 0.6, "não explode a %d quadros por segundo" % int(fps))
		assert_true(spring.value.length() < 0.01, "assenta a %d quadros por segundo" % int(fps))


func test_weapon_trails_the_look_and_aiming_calms_it() -> void:
	var angle := {}
	for ads: float in [0.0, 1.0]:
		var m := WeaponMotion.new()
		var look := Vector2.ZERO
		for i in 12:
			look.x += 0.05
			m.step(1.0 / 60.0, look, 0.0, 0.0, 0.0, 0.0, ads)
		angle[ads] = m.pose(Vector3.ZERO).basis.get_euler().y
	assert_true(angle[0.0] < -0.03, "olhando para a esquerda, a arma atrasa para a direita")
	assert_true(absf(angle[1.0]) < absf(angle[0.0]) * 0.4, "mirando, quase não atrasa")


func test_recoil_recovers_and_sights_return_to_center() -> void:
	var m := WeaponMotion.new()
	for i in 60:
		m.step(1.0 / 60.0, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 1.0)
	m.recoil(Vector3(14, 0, 0), 2.6, Vector3(0.3, 0, 0))
	m.step(1.0 / 60.0, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 1.0)
	m.step(1.0 / 60.0, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 1.0)
	assert_true(m.pose(Vector3.ZERO).basis.get_euler().x > 0.05, "a arma pula")
	for i in 60:
		m.step(1.0 / 60.0, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 1.0)
	var pose := m.pose(Vector3.ZERO)
	assert_true(pose.basis.get_euler().length() < 0.004 and pose.origin.length() < 0.004, "em 1 s a mira está no centro de novo")


func test_swap_lowers_then_raises_and_a_shot_skips_it() -> void:
	var m := WeaponMotion.new()
	m.swap()
	assert_true(m.lowering(), "a arma velha desce")
	for i in 8:
		m.step(1.0 / 60.0, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 0.0)
	assert_true(not m.lowering() and m.lowered() > 0.3, "a nova vem de baixo")
	for i in 30:
		m.step(1.0 / 60.0, Vector2.ZERO, 0.0, 0.0, 0.0, 0.0, 0.0)
	assert_almost_eq(m.lowered(), 0.0, 0.001, "e assenta")
	m.swap()
	m.recoil(Vector3.ZERO, 0.0, Vector3.ZERO)
	assert_true(not m.lowering() and m.lowered() < 0.1, "atirar não espera a animação")


func test_reload_hand_leaves_and_returns_to_the_bar() -> void:
	var gun := Transform3D(Basis.IDENTITY, RiderArms.GUN_HAND)
	for hand: Callable in [ReloadAnim.pistol_hand, ReloadAnim.mg_hand]:
		assert_almost_eq(hand.call(0.0, gun).blend, 0.0, 0.001, "começa no guidão")
		assert_almost_eq(hand.call(0.5, gun).blend, 1.0, 0.001, "no meio está na arma")
		assert_almost_eq(hand.call(1.0, gun).blend, 0.0, 0.001, "termina no guidão")
		var last: Vector3 = hand.call(0.0, gun).xf.origin
		for i in range(1, 201):
			var at: Vector3 = hand.call(i / 200.0, gun).xf.origin
			assert_true(at.distance_to(last) < 0.05, "a mão não teleporta (%.3f)" % (i / 200.0))
			last = at
	assert_true(ReloadAnim.pistol_hand(0.4, gun).has("mag") and not ReloadAnim.pistol_hand(0.7, gun).has("mag"), "o pente some dentro do cabo")


func test_thrown_rider_lets_go_of_the_lance() -> void:
	var world := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	var drop := WeaponDrop.new()
	drop.velocity = Vector3(0, 3, -5)
	drop.position = Vector3(0, 1, 0)
	world.add_child(drop)
	for i in 180:
		drop._process(1.0 / 60.0)
	assert_true(drop.position.y < 0.1 and drop.position.y >= 0.0, "a lança para no chão")
	world.free()
