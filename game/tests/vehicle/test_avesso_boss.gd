extends "res://tests/test_case.gd"
## ADR-168: O AVESSO. Mergulha e sai onde o rasgo avisou, nunca para, copia a arma física e, aparado, cai sem guarda à
## sua frente.

const BIKE_STATS := preload("res://src/vehicle/bike_stats_default.tres")
const DT := 1.0 / 60.0

var track: RingTrack
var me: BikeSim
var boss: AvessoBoss


func _open(p_track: RingTrack, seed_value: int = 3) -> void:
	track = p_track
	me = BikeSim.new(BIKE_STATS, track)
	me.speed = 36.0
	boss = AvessoBoss.new()
	boss.server_side = true
	boss.setup(track, BIKE_STATS, me, JoustRules.new(), track.length() * 0.5, 0.0, -1, {}, seed_value)
	boss.arm_sword(1.0)
	(Engine.get_main_loop() as SceneTree).root.add_child(boss)
	boss.set_physics_process(false)


func _step() -> void:
	me.s = track.wrap_s(me.s + me.direction * me.speed * DT)
	boss._physics_process(DT)


func test_the_tear_shows_where_he_comes_out() -> void:
	for t: RingTrack in [TorcidoTrack.new(), RingTrack.new()]:
		_open(t)
		var mark := Vector3.INF
		var warned := 0.0
		var outs := 0
		var slow := 0
		for i in 60 * 60:
			var before := boss.dive
			_step()
			if not boss.marker.is_empty():
				mark = boss.marker.at
				warned += DT
			if before == AvessoBoss.Dive.RISE and boss.dive == AvessoBoss.Dive.RIDE:
				outs += 1
				assert_true(boss.sim.world_position().distance_to(mark) < 3.0, "sai do rasgo")
				assert_true(warned >= 0.5, "avisado com antecedência (%.2f s)" % warned)
				assert_eq(boss.sim.flip_up, Vector3.ZERO, "de volta à pista")
				assert_true(absf(boss.sim.x) < track.half_width, "dentro dela")
				warned = 0.0
			slow += int(boss.dive == AvessoBoss.Dive.RIDE and boss.sim.speed < 12.0)
		assert_true(outs >= 9, "mergulha o tempo todo (%d em 1 min)" % outs)
		assert_true(slow < 60 * 60 * 0.05, "e nunca para (%d quadros)" % slow)
		boss.free()


func test_untouchable_only_below() -> void:
	_open(TorcidoTrack.new())
	boss._sink()
	_step()
	assert_true(boss.sim.untouchable(), "lá embaixo nada pega")
	while boss.dive != AvessoBoss.Dive.RIDE:
		_step()
	assert_false(boss.sim.untouchable(), "na pista, pega")
	boss.free()


func test_shots_come_from_another_deck_with_a_clear_line() -> void:
	_open(TorcidoTrack.new())
	var found := 0
	for k in 40:
		me.s = track.length() * k / 40.0
		if not boss._find_perch(me.s, me):
			continue
		found += 1
		var from := track.to_world(boss._land.x, 0.0) + track.up_at(boss._land.x) * 1.2
		var chest := track.to_world(me.s, me.x) + track.up_at(me.s) * LanceState.CHEST_HEIGHT
		assert_false(track.blocks(from, chest), "mira livre")
	assert_true(found > 20, "quase sempre há de onde atirar (%d de 40)" % found)
	boss.free()


func test_parried_he_falls_ahead_without_guard() -> void:
	_open(TorcidoTrack.new())
	boss.fall_out(true)
	assert_eq(boss.stance(), EncounterResolver.Stance.NONE, "sem guarda")
	while not boss.is_open():
		_step()
	var ahead := RivalBrain.along_distance(me, boss.sim)
	assert_true(ahead > 5.0 and ahead < 35.0, "à sua frente (%.0f m)" % ahead)
	assert_eq(boss.sim.direction, me.direction, "de costas para você")
	for i in 60 * 3:
		_step()
	assert_false(boss.is_open(), "e se recompõe")
	boss.free()


func test_he_copies_your_melee_weapon() -> void:
	_open(TorcidoTrack.new())
	for id: StringName in [WeaponCatalog.AXE, WeaponCatalog.BAT, WeaponCatalog.LANCE]:
		boss.mirror(id)
		assert_eq(boss.held_weapon(), id)
	assert_eq(boss.melee_id(), WeaponCatalog.SWORD, "de lança, a lâmina fica para os outros ataques")
	boss.free()
	_open(TorcidoTrack.new())
	boss.mirror(WeaponCatalog.SHIELD)
	assert_eq(boss.held_weapon(), WeaponCatalog.SWORD, "o que não corta ele não copia")
	assert_eq(boss.stage, 2)
	boss.free()


func test_the_decoy_never_opens() -> void:
	_open(TorcidoTrack.new())
	boss.decoy = true
	boss.fall_out(true)
	assert_eq(boss.fallen_until, 0.0)
	boss.free()
