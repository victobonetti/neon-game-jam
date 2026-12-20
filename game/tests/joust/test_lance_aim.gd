extends "res://tests/test_case.gd"
## ADR-31: o piloto escolhe a altura da ponta (moto, peito, capacete) e um ímã ajuda a encaixar
## na reta final. Sem tremor nos testes, para medir a geometria.

const Referee := preload("res://src/joust/joust_referee.gd")
const DT := 1.0 / 120.0

var rules := JoustRules.new()


func _aimed(choice: float, strength: float, lateral: Variant = null, tired: bool = false) -> LanceState:
	rules.lance_wobble = 0.0
	var lance := LanceState.new()
	lance.step(true, false, 1.0 if not tired else rules.lance_fatigue_start + rules.lance_fatigue_span, rules)
	for i in 240:
		lance.aim(lateral if lateral != null else rules.ideal_distance, choice, strength, rules.lance_assist, rules, DT)
	return lance


func test_choice_snaps_to_three_heights() -> void:
	assert_eq(LanceState.target_height(0.2, rules), LanceState.CHEST_HEIGHT, "meio = peito")
	assert_eq(LanceState.target_height(0.9, rules), rules.aim_helmet_height, "cima = capacete")
	assert_eq(LanceState.target_height(-0.9, rules), rules.aim_bike_height, "baixo = moto")


func test_aiming_moves_the_tip_to_the_chosen_zone() -> void:
	var up := _aimed(1.0, 1.0).sample_points(rules, 0.0)[0]
	var mid := _aimed(0.0, 1.0).sample_points(rules, 0.0)[0]
	var down := _aimed(-1.0, 1.0).sample_points(rules, 0.0)[0]
	assert_almost_eq(up.y, rules.aim_helmet_height, 0.06, "ponta no capacete")
	assert_almost_eq(mid.y, LanceState.CHEST_HEIGHT, 0.06, "ponta no peito")
	assert_almost_eq(down.y, rules.aim_bike_height, 0.08, "ponta na moto")
	assert_almost_eq(up.x, -(rules.ideal_distance + rules.aim_depth), 0.1, "na linha do rival, um palmo além do centro")


func test_magnet_pulls_sideways_up_to_its_limit() -> void:
	var weak := _aimed(0.0, 0.4, 4.0)
	var strong := _aimed(0.0, 1.0, 4.0)
	assert_true(absf(strong.assist_yaw) > absf(weak.assist_yaw) + 0.02, "ímã forte puxa mais para o lado")
	assert_true(absf(strong.assist_yaw) <= deg_to_rad(rules.lance_assist) + 0.001, "até %.0f°" % rules.lance_assist)
	# Um rival 0,6 m fora da linha ideal ainda é alcançado na reta final.
	var near := _aimed(0.0, 1.0, rules.ideal_distance + 0.6).sample_points(rules, 0.0)[0]
	assert_almost_eq(near.x, -(rules.ideal_distance + 0.6 + rules.aim_depth), 0.12, "a ponta encaixa no rival desviado")


func test_aim_follows_a_leaning_rival() -> void:
	# Rival inclinado para a direita dele (a nossa esquerda): o peito sai para longe de nós.
	rules.lance_wobble = 0.0
	var upright := _aimed(0.0, 1.0).sample_points(rules, 0.0)[0]
	var lance := LanceState.new()
	lance.step(true, false, 1.0, rules)
	for i in 240:
		lance.aim(rules.ideal_distance, 0.0, 1.0, rules.lance_assist, rules, DT, true, 0.0, 0.3)
	var leaning := lance.sample_points(rules, 0.0)[0]
	var expected := upright.x - sin(0.3) * LanceState.CHEST_HEIGHT
	assert_almost_eq(leaning.x, expected, 0.08, "a ponta acompanha o peito deslocado")
	assert_true(leaning.y < upright.y - 0.03, "e desce junto com ele")


func test_magnet_holds_part_of_a_tired_arm() -> void:
	var loose := _aimed(0.0, 0.0, null, true).sample_points(rules, 0.0)[0]
	var held := _aimed(0.0, 1.0, null, true).sample_points(rules, 0.0)[0]
	assert_true(held.y > loose.y + 0.2, "o ímã segura a ponta cansada (%.2f m)" % (held.y - loose.y))


func test_prediction_follows_the_chosen_height() -> void:
	var ref: Node = Referee.new()
	ref.rules = rules
	var track := RingTrack.new()
	var stats := BikeStats.new()
	var me := BikeSim.new(stats, track)
	me.speed = 30.0
	var them := BikeSim.new(stats, track)
	them.direction = -1
	them.s = 30.0
	them.x = -rules.ideal_distance
	them.speed = 30.0
	var lat: float = Referee.lateral_left_of(me, them)
	var up := _aimed(1.0, 1.0, lat)
	var mid := _aimed(0.0, 1.0, lat)
	assert_eq(ref.predict_hit(up, 0.5, me, them, 1.5)[0], HitZones.Zone.HELMET, "mirando em cima: capacete")
	assert_eq(ref.predict_hit(mid, 0.5, me, them, 1.5)[0], HitZones.Zone.CHEST, "mirando no meio: peito")
	ref.free()


func test_q_and_e_push_the_tip_sideways() -> void:
	# ADR-33: sem rival à frente, Q/E viram a ponta para os lados; com o ímã, somam por cima.
	rules.lance_wobble = 0.0
	var tips := {}
	for side: float in [-1.0, 0.0, 1.0]:
		var lance := LanceState.new()
		lance.step(true, false, 1.0, rules)
		for i in 240:
			lance.aim(null, 0.0, 0.0, rules.lance_assist, rules, DT, true, 0.0, 0.0, side)
		tips[side] = lance.sample_points(rules, 0.0)[0]
	assert_true(tips[-1.0].x < tips[0.0].x - 0.4, "Q leva a ponta para a esquerda")
	assert_true(tips[1.0].x > tips[0.0].x + 0.4, "E leva a ponta para a direita")
