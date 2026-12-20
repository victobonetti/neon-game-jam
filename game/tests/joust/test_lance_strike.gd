extends "res://tests/test_case.gd"
## ADR-27: a lança é um objeto no espaço. Testa a postura (baixar, cansar, quebrar), as zonas
## de acerto e a varredura do árbitro com duas motos de frente na pista.

const Referee := preload("res://src/joust/joust_referee.gd")
const Z := HitZones.Zone
const DT := 1.0 / 120.0

var rules := JoustRules.new()


func test_lowering_takes_time() -> void:
	var lance := LanceState.new()
	lance.step(true, false, 0.3, rules)
	assert_true(lance.lowered > 0.3 and lance.lowered < 0.7, "na metade do caminho (%.2f)" % lance.lowered)
	lance.step(true, false, 0.4, rules)
	assert_almost_eq(lance.lowered, 1.0, 0.001, "nivelada depois de %.1f s" % rules.lance_lower_time)
	lance.step(false, false, rules.lance_raise_time + 0.01, rules)
	assert_eq(lance.lowered, 0.0, "solta = ergue")


func test_shield_raises_the_lance_and_counts_time() -> void:
	var lance := LanceState.new()
	lance.step(true, true, 0.2, rules)
	assert_eq(lance.lowered, 0.0, "com a aura a lança não baixa")
	assert_almost_eq(lance.shield_time, 0.2, 0.001)


func test_shield_is_a_short_pulse_with_cooldown() -> void:
	# ADR-42: segurar não mantém a aura; ela apaga sozinha e recarrega.
	var lance := LanceState.new()
	var t := 0.0
	while t < rules.shield_duration - DT:
		lance.step(false, true, DT, rules)
		t += DT
	assert_true(lance.shielding, "acesa durante o pulso")
	lance.step(false, true, DT * 2.0, rules)
	assert_false(lance.shielding, "segurando, apaga depois de %.2f s" % rules.shield_duration)
	assert_true(rules.shield_duration < 1.0, "pulso de menos de um segundo")
	lance.step(false, false, DT, rules)
	lance.step(false, true, DT, rules)
	assert_false(lance.shielding, "recarregando: apertar de novo não acende")
	lance.step(false, false, rules.shield_cooldown, rules)
	lance.step(false, true, DT, rules)
	assert_true(lance.shielding, "recarregada, acende de novo")


func test_level_lance_reaches_chest_at_ideal_line() -> void:
	var lance := _level_lance()
	var tip := lance.sample_points(rules, 0.0)[0]
	assert_almost_eq(tip.x, -rules.ideal_distance, 0.15, "ponta na linha ideal à esquerda")
	assert_almost_eq(tip.y, LanceState.CHEST_HEIGHT, 0.15, "na altura do peito")


func test_fatigue_droops_the_tip() -> void:
	var lance := _level_lance()
	var fresh := lance.sample_points(rules, 0.0)[0].y
	lance.step(true, false, rules.lance_fatigue_start + rules.lance_fatigue_span, rules)
	var tired := lance.sample_points(rules, 0.0)[0].y
	assert_true(fresh - tired > 0.4, "ponta cai com o cansaço (%.2f m)" % (fresh - tired))


func test_raised_lance_points_above_the_rival() -> void:
	var tip := LanceState.new().sample_points(rules, 0.0)[0]
	assert_true(tip.y > HitZones.HELMET_CENTER.y + 0.3, "erguida passa por cima (%.2f m)" % tip.y)


func test_broken_lance_is_a_stub() -> void:
	var lance := _level_lance()
	lance.break_lance()
	assert_eq(lance.sample_points(rules, 0.0).size(), 1, "só o toco")
	assert_false(lance.is_tip_sample(0, rules), "toco não pontua")
	lance.rearm()
	assert_false(lance.broken)


func test_assist_is_limited() -> void:
	var lance := _level_lance()
	for i in 240:
		lance.aim_assist(6.0, rules, DT)
	assert_almost_eq(absf(lance.assist_yaw), deg_to_rad(rules.ai_lance_assist), 0.01, "bot: no máximo %.0f°" % rules.ai_lance_assist)


func test_zones() -> void:
	assert_eq(HitZones.zone_at(HitZones.HELMET_CENTER), Z.HELMET)
	assert_eq(HitZones.zone_at(Vector3(0, 1.22, 0)), Z.CHEST)
	assert_eq(HitZones.zone_at(Vector3(0, 0.3, -0.72)), Z.WHEEL)
	assert_eq(HitZones.zone_at(Vector3(0, 0.75, 0)), Z.BIKE)
	assert_eq(HitZones.zone_at(Vector3(1.0, 1.2, 0)), Z.NONE)
	var hit := HitZones.first_hit(Vector3(0, 1.22, -3), Vector3(0, 1.22, 3))
	assert_eq(hit[0], Z.CHEST, "segmento de frente no peito")
	assert_eq(HitZones.first_hit(Vector3(0, 0.3, -3), Vector3(0, 0.3, 3))[0], Z.WHEEL, "baixo pega a roda da frente")
	assert_eq(HitZones.first_hit(Vector3(1, 1.2, -3), Vector3(1, 1.2, 3))[0], Z.NONE, "longe do corpo erra")


## Duas motos de frente na linha ideal: lança nivelada pega o peito.
func test_level_lance_on_ideal_line_hits_chest() -> void:
	assert_eq(_joust(_level_lance(), rules.ideal_distance), Z.CHEST)


## Linha aberta demais: erra; linha fechada um pouco: pega o braço.
func test_line_decides_the_zone() -> void:
	assert_eq(_joust(_level_lance(), rules.ideal_distance + 0.9), Z.NONE, "longe demais")
	assert_eq(_joust(_level_lance(), rules.ideal_distance - 0.32), Z.ARM, "perto demais: raspão no braço")


## Cansada, a ponta cai e pega a moto.
func test_tired_lance_hits_the_bike() -> void:
	var lance := _level_lance()
	lance.step(true, false, rules.lance_fatigue_start + rules.lance_fatigue_span, rules)
	var zone := _joust(lance, rules.ideal_distance)
	assert_true(zone == Z.BIKE or zone == Z.WHEEL, "moto ou roda (%d)" % zone)


## A ponta ainda descendo passa pela altura do capacete: o tempo certo dá o crítico.
func test_timing_while_lowering_finds_the_helmet() -> void:
	var window := 0.0
	for k in 60:
		var lance := LanceState.new()
		lance.step(true, false, k * 0.01, rules)
		if _joust(lance, rules.ideal_distance) == Z.HELMET:
			window += 0.01
	assert_true(window >= 0.08 and window <= 0.3, "janela do capacete durante a descida: %.2f s" % window)


## Erguida não pega ninguém.
func test_raised_lance_passes_over() -> void:
	assert_eq(_joust(LanceState.new(), rules.ideal_distance), Z.NONE)


func _level_lance() -> LanceState:
	var lance := LanceState.new()
	lance.step(true, false, rules.lance_lower_time + 0.01, rules)
	lance.fatigue = 0.0
	lance.time = 0.0
	return lance


## Leva o jogador (x = 0) e o rival (de frente, à esquerda a `lateral` m) até se cruzarem
## e devolve a zona tocada pela ponta. A lança fica congelada (sem tremor).
## `keep_lowering`: continua baixando a lança durante a aproximação.
func _joust(lance: LanceState, lateral: float, keep_lowering: bool = false) -> int:
	var track := RingTrack.new()
	var stats := BikeStats.new()
	var me := BikeSim.new(stats, track)
	me.speed = 30.0
	var them := BikeSim.new(stats, track)
	them.direction = -1
	them.s = 30.0
	them.x = -lateral
	them.speed = 30.0
	var frozen := LanceState.new()
	var prev := PackedVector3Array()
	for i in 240:
		if keep_lowering:
			lance.step(true, false, DT, rules)
		frozen.lowered = lance.lowered
		frozen.fatigue = lance.fatigue
		frozen.broken = lance.broken
		frozen.time = 0.0
		var local := Referee.to_defender_space(frozen.sample_points(rules, 0.0), me.pose(), them.pose())
		if prev.size() == local.size():
			var hit := Referee.sweep(prev, local)
			if hit[0] != Z.NONE:
				return hit[0] if frozen.is_tip_sample(hit[1], rules) else -1
		prev = local
		me.s += me.speed * DT
		them.s -= them.speed * DT
	return Z.NONE


## Câmera lenta só com o capacete na mira: começar a baixar no tempo certo arma a previsão;
## lança já nivelada (peito) não arma.
func test_slow_motion_only_when_helmet_strike_is_armed() -> void:
	var ref: Node = Referee.new()
	ref.rules = rules
	var track := RingTrack.new()
	var stats := BikeStats.new()
	var me := BikeSim.new(stats, track)
	me.speed = 30.0
	var them := BikeSim.new(stats, track)
	them.direction = -1
	them.s = 24.0
	them.x = -rules.ideal_distance
	them.speed = 30.0
	var timed := LanceState.new()
	timed.step(true, false, 0.01, rules)
	assert_true(ref.predicts_helmet(timed, 0.5, me, them), "descendo no tempo do capacete")
	var level := _level_lance()
	assert_false(ref.predicts_helmet(level, 0.5, me, them), "nivelada vai no peito: sem câmera lenta")
	ref.free()


func test_parry_swings_the_lance_up_and_back() -> void:
	# ADR-43: o aperto dispara o golpe para cima; só visual, sem mexer na mira do golpe.
	var lance := LanceState.new()
	var before := lance.sample_points(rules, 0.0)[0]
	lance.step(false, true, LanceState.PARRY_RISE, rules)
	assert_true(lance.parry_swing() > 0.95, "no alto logo depois do aperto (%.2f)" % lance.parry_swing())
	var tip_up := (lance.basis(rules, 0.0) * lance.parry_basis() * Vector3.FORWARD).y
	assert_true(tip_up > (lance.basis(rules, 0.0) * Vector3.FORWARD).y + 0.4, "a ponta sobe bem")
	assert_true(lance.sample_points(rules, 0.0)[0].is_equal_approx(before), "não muda o golpe")
	lance.step(false, true, LanceState.PARRY_ANIM, rules)
	assert_eq(lance.parry_swing(), 0.0, "volta ao lugar")
