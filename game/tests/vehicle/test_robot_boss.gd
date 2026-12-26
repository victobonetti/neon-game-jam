extends "res://tests/test_case.gd"
## ADR-115 e ADR-169: O ANTÍPODA. Séries de machadadas que a aparada interrompe, machado que vai e volta, puxão que
## se rompe ganhando distância e, na metade da vida, a moto arremessada e o núcleo exposto.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const BIKE_STATS := preload("res://src/vehicle/bike_stats_default.tres")
const DT := 1.0 / 60.0


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()
	var boosting := false


var ref: JoustReferee
var me: Dummy
var boss: RobotBoss
var track: RingTrack


## Você e ele numa pista, com árbitro: `gap` m à frente dele, os dois no mesmo sentido.
func _open(p_track: RingTrack, gap: float) -> void:
	track = p_track
	me = Dummy.new()
	me.sim = BikeSim.new(BIKE_STATS, track)
	me.sim.speed = 30.0
	boss = RobotBoss.new()
	boss.server_side = true
	boss.setup(track, BIKE_STATS, me.sim, JoustRules.new(), track.wrap_s(-gap), 0.0, 1, {}, 3)
	boss.arm_sword(1.0)
	(Engine.get_main_loop() as SceneTree).root.add_child(boss)
	boss.set_physics_process(false)
	boss.sim.speed = 30.0
	ref = JoustReferee.new()
	ref.rules = JoustRules.new()
	ref.endless = true
	ref.add_fighter(me, Color.RED)
	ref.add_fighter(boss, Color.BLUE)
	ref.fighters[1].sword = boss.sword
	boss.referee = ref


func _close() -> void:
	boss.free()
	me.free()
	ref.free()


func _run(seconds: float) -> void:
	for i in roundi(seconds / DT):
		me.sim.s = track.wrap_s(me.sim.s + me.sim.direction * me.sim.speed * DT)
		boss._physics_process(DT)


func test_thrown_axe_goes_and_comes_back_to_his_hand() -> void:
	for t: RingTrack in [RingTrack.new(), SerraTrack.new(), TorcidoTrack.new()]:
		_open(t, 30.0)
		me.lance_state.shield_time = 0.0
		var f := ref.fighters[0]
		f.max_rider = 1e4
		f.rider = 1e4
		var hits := []
		ref.slashed.connect(func(o: int, d: int, _r: Object, _p: Vector3) -> void: hits.append([o, d, boss._act_t]))
		boss._enter(RobotBoss.Act.WIND)
		_run(RobotBoss.WIND + 0.02)
		assert_eq(boss.act, RobotBoss.Act.FLYING, "avisa e solta")
		var far := 0.0
		while boss.act == RobotBoss.Act.FLYING:
			_run(DT)
			far = maxf(far, boss.axe_at.distance_to(boss.sim.world_position()))
			var ground := NukeState.ground(track, boss.axe_at)
			assert_true(ground.distance_to(boss.axe_at) < 4.0, "voa rente ao piso")
		assert_true(far > 20.0, "vai longe (%.0f m)" % far)
		assert_true(boss.axe_at.distance_to(boss.sim.world_position()) < 5.0, "e volta para a mão")
		assert_true(hits.size() >= 1 and hits.size() <= 2, "uma vez na ida e, no máximo, outra na volta (%d)" % hits.size())
		_close()


func test_parry_knocks_the_axe_down_and_ends_the_series() -> void:
	_open(RingTrack.new(), 30.0)
	ref.slash_parried.connect(func(_o: int, _t: int, perfect: bool, _p: Vector3) -> void: boss.daze(perfect))
	boss._enter(RobotBoss.Act.WIND)
	var life := ref.fighters[0].rider
	for i in 60 * 3:
		me.lance_state.shield_time = 0.05
		_run(DT)
		if boss.act == RobotBoss.Act.DAZED:
			break
	assert_eq(boss.act, RobotBoss.Act.DAZED, "aparado, cambaleia")
	assert_eq(ref.fighters[0].rider, life, "sem dano")
	assert_true(boss.exposed() >= RobotBoss.DAZED_OPEN, "e leva mais")
	boss._series = 2
	boss.daze(false)
	assert_eq(boss._series, 0, "a série acaba")
	_run(RobotBoss.DAZE.y + 0.1)
	assert_true(boss.act != RobotBoss.Act.DAZED, "volta à luta")
	_close()


func test_pull_drags_you_in_and_distance_breaks_it() -> void:
	_open(RingTrack.new(), 30.0)
	boss.server_side = false  # quem conduz a moto puxada é este lado
	boss.prey = me.sim
	boss._gap = 30.0
	boss._enter(RobotBoss.Act.PULL)
	var before := RivalBrain.along_distance(boss.sim, me.sim)
	for i in 30:
		boss._pull_step(DT)
	assert_almost_eq(RivalBrain.along_distance(boss.sim, me.sim), before, 0.01, "primeiro só avisa")
	boss._act_t = RobotBoss.PULL_WARN + 0.01
	for i in 60:
		boss._pull_step(DT)
	assert_true(boss.pulling)
	assert_true(RivalBrain.along_distance(boss.sim, me.sim) < before - 8.0, "arrasta na direção dele")
	me.sim.s = track.wrap_s(boss.sim.s + 30.0 + RobotBoss.PULL_BREAK + 1.0)
	boss._pull_step(DT)
	assert_false(boss.pulling, "longe, rompe")
	assert_eq(boss.act, RobotBoss.Act.RIDE)
	boss.server_side = true
	_close()


func test_half_life_he_hurls_his_bike_and_skates_faster() -> void:
	_open(RingTrack.new(), 40.0)
	var top := boss.sim.stats.max_speed
	var windup := boss.rules.sword_windup
	assert_eq(boss.exposed(), 1.0, "a grade fecha o núcleo")
	boss.overdrive()
	_run(RobotBoss.LIFT + 0.05)
	assert_true(boss.on_foot, "segue a pé")
	assert_eq(boss.hazards.items.size(), 1, "a moto dele tem alvo marcado no chão")
	assert_true(boss.sim.stats.max_speed > top and boss.rules.sword_windup < windup, "mais rápido em tudo")
	assert_true(boss.exposed() >= RobotBoss.CORE, "núcleo exposto")
	var boom := []
	ref.exploded.connect(func(o: int, _p: Vector3) -> void: boom.append(o))
	_run(RobotBoss.HURL + 0.1)
	assert_eq(boom, [1], "ela explode onde caiu")
	var up := HitZones.HELMET_CENTER.y * RobotBoss.STANDING.y
	var down := HitZones.HELMET_CENTER.y * RobotBoss.SKATING.y
	assert_true(down < up, "e patina curvado: a cabeça desce")
	_close()


func test_quake_hurts_once_and_the_aura_holds_it() -> void:
	_open(TorcidoTrack.new(), 10.0)
	var f := ref.fighters[0]
	me.sim.s = 100.0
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
	_close()


## ADR-131 e ADR-169: anda, persegue, bate em séries e usa os dois truques, sem raspar no muro.
func test_he_hunts_with_series_and_tricks() -> void:
	for t: RingTrack in [RingTrack.new(), SerraTrack.new(), TorcidoTrack.new()]:
		_open(t, t.length() * 0.5)
		me.sim.speed = 34.0
		ref.fighters[0].rider = 1e6
		ref.fighters[0].machine = 1e6
		var said := {}
		boss.cued.connect(func(what: StringName, _p: Vector3, _s: float) -> void: said[what] = int(said.get(what, 0)) + 1)
		var slow := 0
		var wall := 0
		var swings := 0
		var was := false
		for i in 60 * 60:
			_run(DT)
			slow += int(boss.sim.speed < 12.0)
			wall += int(boss.sim.hit_wall)
			var now: bool = boss.sword.is_swinging()
			swings += int(now and not was)
			was = now
		assert_true(slow < 60 * 60 * 0.15, "anda (%d quadros devagar)" % slow)
		assert_true(wall < 60 * 60 * 0.03, "longe do muro (%d)" % wall)
		assert_true(swings >= 8 and swings <= 50, "bate bastante, com pausas (%d em 1 min)" % swings)
		assert_true(int(said.get(&"axe", 0)) + int(said.get(&"pull", 0)) >= 4, "e usa os truques (%s)" % said)
		_close()


func test_axe_reaches_far_and_the_aura_holds_it() -> void:
	var base := JoustRules.new()
	var axe := RobotBoss.axe_rules(base)
	var mine: JoustRules = WeaponStats.rules_for(base, WeaponCatalog.AXE)
	assert_true(axe.sword_sweep, "varre a frente inteira")
	assert_true(axe.sword_reach_out > mine.sword_reach_out and axe.sword_windup > mine.sword_windup * 1.4, "mais longe e mais lento que o seu")
	assert_eq(axe.sword_pierce, 0.0, "a aura segura inteiro")
