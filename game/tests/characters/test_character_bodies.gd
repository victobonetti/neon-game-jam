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


## O punho direito nunca dobra além do que um braço de verdade alcança, em nenhuma recarga (ADR-93).
func test_right_wrist_never_breaks() -> void:
	var arms := RiderArms.new()
	arms._ready()
	arms.mode = RiderArms.Mode.GUN
	var hip := Transform3D(Basis.IDENTITY, RiderArms.GUN_HAND)
	var moves := {
		"pistola": func(p: float) -> Dictionary: return ReloadAnim.pistol_hand(p, hip * ReloadAnim.pistol_pose(p)),
		"metralhadora": func(p: float) -> Dictionary: return ReloadAnim.mg_hand(p, hip * ReloadAnim.mg_pose(p)),
		"escopeta": func(p: float) -> Dictionary: return ShotgunAnim.at(p, hip),
	}
	for name: String in moves:
		var worst := 0.0
		var last := Vector3.INF
		var jump := 0.0
		for k in 201:
			var h: Dictionary = (moves[name] as Callable).call(k / 200.0)
			arms.animate(0.0, {"gun": hip, "right": h.xf, "right_blend": h.blend, "right_grip": h.grip})
			var palm := arms.right_xf * RiderArms.GRIP_POINT
			worst = maxf(worst, arms._arm_r.aim().angle_to(-arms.right_xf.basis.z))
			jump = maxf(jump, 0.0 if last == Vector3.INF else palm.distance_to(last))
			last = palm
		assert_true(rad_to_deg(worst) < 68.0, "%s: o punho dobra %.0f°" % [name, rad_to_deg(worst)])
		assert_true(jump < 0.045, "%s: a mão pulou %.3f m" % [name, jump])
	arms.free()


## O polegar foi esculpido na mesma dobra que o jogo usa (constantes de mao.py e da classe Hand).
func test_thumb_matches_the_sculpture() -> void:
	var skin := CharacterSkin.make(&"ren", RiderArms.COLORS)
	for j in 3:
		var rest := skin.skeleton.get_bone_rest(skin.skeleton.find_bone("f_r_4_%d" % j)).basis.get_rotation_quaternion()
		var span: Array = RiderArms.Hand.THUMB[j]
		assert_true((span[0] as Quaternion).slerp(span[1], RiderArms.Hand.SCULPT_THUMB).angle_to(rest) < 0.01, "junta %d do polegar" % j)
	skin.free()


## ADR-110: a arma aponta com o braço inteiro, e no golpe a mão roda junto com a lâmina.
func test_the_arm_swings_around_the_shoulder_when_aiming() -> void:
	for id: StringName in [WeaponCatalog.GUN, WeaponCatalog.SHOTGUN, WeaponCatalog.MACHINE_GUN, WeaponCatalog.BAZOOKA]:
		var ahead := HeldArms.aimed(Vector3(0, 0, -20), id)
		var left := HeldArms.aimed(Vector3(-20, 0, 0), id)
		assert_true(ahead.origin.distance_to(left.origin) > 0.35, "%s: a mão vai para o lado com a mira" % id)
		assert_true((-left.basis.z).distance_to(Vector3.LEFT) < 0.01, "%s: e a arma continua no alvo" % id)
	var front := RiderArms.aim_hand(RiderArms.GUN_HAND, Basis.IDENTITY)
	assert_true(front.distance_to(RiderArms.GUN_HAND) < 0.001, "para a frente, a mão fica onde sempre esteve")
	assert_true(RiderArms.aim_hand(RiderArms.GUN_HAND, Basis(Vector3.UP, 0.8)).x < front.x - 0.2, "na primeira pessoa também")


func test_the_hand_goes_around_with_the_blade() -> void:
	var rules: JoustRules = WeaponStats.rules_for(JoustRules.new(), WeaponCatalog.SWORD)
	var s := SwordState.new()
	s.phase = SwordState.Phase.SPIN
	var b := _body(&"rider")
	var low := INF
	var high := -INF
	var last := Vector3.INF
	for i in 121:
		s.turn = fmod(i / 60.0, 1.0)
		var at := s.blade(rules)
		var grip := RivalModel._grip_on(Transform3D(Basis.looking_at(at[1], Vector3.RIGHT), at[0]), 1.0)
		b.animate(1.0 / 60.0, {"speed": 20.0, "grip": grip, "elbow": SwordState.elbow(rules)})
		assert_true(_bone(b, "hand_l").origin.distance_to(grip.origin) < 0.02, "a mão não larga a espada (%d)" % i)
		var elbow := _bone(b, "fore_l").origin
		if last != Vector3.INF:
			assert_true(elbow.distance_to(last) < 0.16, "o cotovelo não pula (%d: %.3f)" % [i, elbow.distance_to(last)])
		last = elbow
		low = minf(low, (at[0] as Vector3).y)
		high = maxf(high, (at[0] as Vector3).y)
	assert_true(high - low > 0.6, "a mão dá a volta com a lâmina")
	b.free()


## ADR-111: em pé na tela de início, a cabeça fica em cima da bacia e a mão alcança a lança sem dobrar o braço.
func test_standing_pose_is_upright() -> void:
	var b := _body(&"rider")
	var stage := TitleStage.new()
	var lance: Transform3D = stage._lance_pose()
	var p := TitleStage.POSE.duplicate()
	p.left = stage._grip()
	b.stand(p)
	var pelvis := _bone(b, "pelvis").origin
	var neck := _bone(b, "neck").origin
	assert_true(absf(neck.z - pelvis.z) < 0.08, "o tronco não cai para a frente (%.3f)" % (neck.z - pelvis.z))
	assert_true(_bone(b, "hand_l").origin.distance_to((p.left as Transform3D).origin) < 0.005, "a mão segura o cabo")
	var upper := _bone(b, "fore_l").origin - _bone(b, "arm_l").origin
	var fore := _bone(b, "hand_l").origin - _bone(b, "fore_l").origin
	assert_true(rad_to_deg(upper.angle_to(fore)) < 35.0, "o braço de metal cai quase reto (%.0f graus)" % rad_to_deg(upper.angle_to(fore)))
	var wrist := rad_to_deg((-_bone(b, "hand_l").basis.z).angle_to(fore))
	assert_true(wrist < 50.0, "e o punho não quebra para segurar (%.0f graus)" % wrist)
	assert_true((lance * Vector3(0, 0, -TitleStage.LANCE_END)).y > 0.0, "a lança não entra no chão")
	stage.free()
	b.free()


## ADR-161: a toda, mirando para qualquer lado e em curva, a coluna segue reta vista de costas, e o peito não solta da cintura.
func test_spine_stays_straight_at_speed() -> void:
	var b := _body(&"rider")
	for yaw: float in [0.0, 60.0, 100.0, -60.0]:
		for turn: float in [-0.8, 0.0, 0.8]:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw))
			var grip := Transform3D(Basis.IDENTITY, RiderBody.aim_hand(dir, 0.44))
			for i in 90:
				b.animate(1.0 / 60.0, {"speed": 52.0, "yaw_rate": turn, "grip": grip, "look": dir})
			var low := b.hips * RiderBody.SPINE
			var mid := b.waist * RiderBody.CHEST
			var top := b.chest * RiderBody.NECK
			assert_true((b.chest * RiderBody.CHEST).distance_to(mid) < 0.001, "peito preso na cintura (%d°, curva %.1f)" % [yaw, turn])
			var t := (mid - low).length() / ((mid - low).length() + (top - mid).length())
			assert_true(absf(mid.x - lerpf(low.x, top.x, t)) < 0.025, "torta %.3f m (%d°, curva %.1f)" % [mid.x - lerpf(low.x, top.x, t), yaw, turn])
			assert_true(_bone(b, "hand_r").origin.distance_to(b._bar(true, 0.0).origin) < 0.05, "a direita no guidão")
	b.free()


## ADR-177: olhando para o lado, a mão da arma fica no mesmo lugar para quem olha.
func test_the_gun_hand_stays_with_the_view() -> void:
	var front := RiderArms.aim_hand(RiderArms.GUN_HAND, Basis.IDENTITY) - RiderArms.AXIS
	for yaw: float in [-1.2, 0.6, 1.9]:
		var aim := Basis(Vector3.UP, yaw)
		assert_almost_eq(RiderArms.aim_yaw(aim), yaw, 0.001)
		var seen := aim.inverse() * (RiderArms.aim_hand(RiderArms.GUN_HAND, aim) - RiderArms.AXIS)
		assert_true(seen.distance_to(front) < 0.01, "a %.1f rad: %s" % [yaw, seen])
