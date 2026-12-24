extends "res://tests/test_case.gd"
## ADR-115: O ANTÍPODA. Vira a própria gravidade e cai em outro andar da fita, na frente de quem joga;
## a onda do pouso a aura segura; preso no chão, a cabeça desce.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const RobotBoss := preload("res://src/vehicle/robot_boss.gd")
const BIKE_STATS := preload("res://src/vehicle/bike_stats_default.tres")
const DT := 1.0 / 60.0


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()
	var boosting := false


func _me(track: RingTrack, s: float, dir: int) -> Dummy:
	var d := Dummy.new()
	d.sim = BikeSim.new(BIKE_STATS, track)
	d.sim.s = s
	d.sim.direction = dir
	d.sim.speed = 38.0
	return d


func _boss(track: RingTrack, target: BikeSim, s: float, seed_value: int = 3) -> Node3D:
	var b: Node3D = RobotBoss.new()
	b.set("server_side", true)
	b.setup(track, BIKE_STATS, target, JoustRules.new(), s, 0.0, -1, {}, seed_value)
	b.arm_sword(1.0)
	(Engine.get_main_loop() as SceneTree).root.add_child(b)
	b.set_physics_process(false)
	return b


func test_flip_lands_on_another_deck_ahead_of_the_player() -> void:
	var track := TorcidoTrack.new()
	var flips := 0
	var upside_down := 0
	for k in 6:
		var me := _me(track, k * 150.0, 1 if k % 2 == 0 else -1)
		var b := _boss(track, me.sim, k * 150.0 + 470.0, k)
		var quakes := []
		b.quaked.connect(func(s: float, x: float, reach: float) -> void: quakes.append([s, x, reach]))
		var was := Vector3.UP
		var takeoff := 0.0
		for i in 60 * 25:
			me.sim.s = track.wrap_s(me.sim.s + me.sim.direction * me.sim.speed * DT)
			var before: int = b.leap
			if before == RobotBoss.Leap.CHARGE:
				was = b.sim.world_up()
				takeoff = b.sim.s
			b._physics_process(DT)
			if before == RobotBoss.Leap.FLIGHT and b.leap == RobotBoss.Leap.STUCK:
				flips += 1
				if was.dot(b.sim.world_up()) < 0.0:
					upside_down += 1
				assert_true(absf(wrapf(b.sim.s - takeoff, -track.length() * 0.5, track.length() * 0.5)) > 60.0, "é outro trecho da fita")
				assert_true(absf(b.sim.x) < track.half_width, "dentro da pista")
				assert_almost_eq(track.over(b.sim.world_position(), b.sim.s), 0.0, 0.3, "de pé no asfalto")
				assert_eq(b.sim.flip_up, Vector3.ZERO, "a gravidade volta a ser a da pista")
				var ahead := RivalBrain.along_distance(me.sim, b.sim)
				assert_true(ahead > 3.0 and ahead < 200.0, "na frente de quem joga (%.0f m)" % ahead)
				assert_true(b.sim.direction != me.sim.direction, "virado para quem joga")
		assert_true(quakes.size() == b.flips or b.leap == RobotBoss.Leap.FLIGHT, "uma onda por pouso")
		b.free()
		me.free()
	assert_true(flips >= 8, "salta com frequência (%d)" % flips)
	assert_true(upside_down >= 2, "e a gravidade dele inverte de verdade (%d de %d)" % [upside_down, flips])


func test_flight_never_crosses_a_deck() -> void:
	var track := TorcidoTrack.new()
	var me := _me(track, 0.0, 1)
	var b := _boss(track, me.sim, 0.0)
	var found := 0
	for k in 60:
		me.sim.s = track.length() * k / 60.0
		b.sim.s = track.wrap_s(me.sim.s + 300.0 + 6.0 * k)
		if b._find_landing(0.0):
			found += 1
			assert_true(b._clear_path(), "caminho livre")
	assert_true(found > 20, "quase sempre há para onde cair (%d de 60)" % found)
	b.free()
	me.free()


func test_no_flip_on_a_flat_track() -> void:
	var track := RingTrack.new()
	var me := _me(track, 0.0, 1)
	var b := _boss(track, me.sim, track.length() * 0.5)
	for i in 60 * 12:
		b._physics_process(DT)
	assert_eq(b.flips, 0, "sem outro andar não há salto")
	b.free()
	me.free()


func test_quake_hurts_once_and_the_aura_holds_it() -> void:
	var track := TorcidoTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var me := _me(track, 100.0, 1)
	var b := _boss(track, me.sim, 110.0)
	ref.add_fighter(me, Color.RED)
	ref.add_fighter(b, Color.BLUE)
	var f: JoustReferee.Fighter = ref.fighters[0]
	ref.quake(1, 110.0, 0.0, 12.0)
	for i in 40:
		ref._step_quakes(DT)
	var once := f.rider
	assert_true(once < f.max_rider and f.machine < f.max_machine, "a onda pega o piloto e a moto")
	assert_true(ref.quakes.is_empty(), "e acaba")
	ref.quake(1, 110.0, 0.0, 12.0)
	me.lance_state.shield_time = 0.05
	var held := []
	ref.quake_parried.connect(func(i: int, _perfect: bool, _p: Vector3) -> void: held.append(i))
	for i in 40:
		ref._step_quakes(DT)
	assert_eq(held, [0], "a aura segura a onda")
	assert_eq(f.rider, once, "sem dano")
	me.lance_state.shield_time = 0.0
	ref.quake(1, 160.0, 0.0, 12.0)
	for i in 40:
		ref._step_quakes(DT)
	assert_eq(f.rider, once, "a 60 m não chega")
	b.free()
	me.free()
	ref.free()


## ADR-131: ele passava metade da luta manobrando no muro. Agora anda, persegue e bate, mas não gruda.
func test_he_hunts_instead_of_scraping_walls() -> void:
	for k in 2:
		var track := TorcidoTrack.new()
		var me := _me(track, 0.0, 1 if k == 0 else -1)
		var b := _boss(track, me.sim, track.length() * 0.5, k)
		var slow := 0
		var wall := 0
		var riding := 0
		var swings := 0
		var was := false
		for i in 60 * 60:
			me.sim.s = track.wrap_s(me.sim.s + me.sim.direction * me.sim.speed * DT)
			b._physics_process(DT)
			if b.leap == RobotBoss.Leap.RIDE:
				riding += 1
				slow += int(b.sim.speed < 12.0)
				wall += int(b.sim.hit_wall)
			var now: bool = b.sword.is_swinging()
			swings += int(now and not was)
			was = now
		assert_true(slow < riding * 0.25, "anda (%d de %d quadros devagar)" % [slow, riding])
		assert_true(wall < riding * 0.03, "longe do muro (%d)" % wall)
		assert_true(swings >= 2 and swings <= 20, "bate, sem grudar (%d em 1 min)" % swings)
		b.free()
		me.free()


## Dobrado sobre o machado, a cabeça entra no alcance de uma lança (1,2 a 2,3 m).
func test_head_comes_down_while_stuck() -> void:
	var up := HitZones.HELMET_CENTER.y * RobotBoss.STANDING.y
	var down := HitZones.HELMET_CENTER.y * RobotBoss.BOWED.y
	assert_true(up > 3.0, "de pé, a cabeça fica longe (%.1f m)" % up)
	assert_true(down < 2.4, "preso, desce (%.1f m)" % down)


func test_axe_is_slow_and_reaches_far() -> void:
	var base := JoustRules.new()
	var axe := RobotBoss.axe_rules(base)
	var mine: JoustRules = WeaponStats.rules_for(base, WeaponCatalog.AXE)
	assert_true(axe.sword_sweep, "varre a frente inteira")
	assert_true(axe.sword_reach_out > mine.sword_reach_out and axe.sword_windup > mine.sword_windup * 1.7, "mais longe e bem mais lento que o seu")
	assert_eq(axe.sword_pierce, 0.0, "a aura segura inteiro")
