extends "res://tests/test_case.gd"
## ADR-68, ADR-167: O BLINDADO. Zonas de acerto escaladas (a torre é o crítico), atropelo, metralhadora
## em rajada e nunca perde a sela.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const TruckBoss := preload("res://src/vehicle/truck_boss.gd")
const BIKE_STATS := preload("res://src/vehicle/bike_stats_default.tres")


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()
	var boosting := false


func _bike(track: RingTrack, s: float, x: float, dir: int) -> Dummy:
	var d := Dummy.new()
	d.sim = BikeSim.new(BikeStats.new(), track)
	d.sim.s = s
	d.sim.x = x
	d.sim.direction = dir
	d.sim.speed = 30.0
	return d


func _truck(track: RingTrack, target: BikeSim, rules: JoustRules, s: float, x: float) -> Node3D:
	var t: Node3D = TruckBoss.new()
	t.setup(track, BIKE_STATS, target, rules, s, x, -1, {}, 3)
	return t


## Choques usam posições no mundo: os dois na árvore, sem rodar o _physics_process.
func _in_tree(nodes: Array) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	for n: Node in nodes:
		root.add_child(n)
		n.set_physics_process(false)
		n.set_process(false)


func test_truck_is_faster_and_never_lowers_a_lance() -> void:
	var track := RingTrack.new()
	var rules := JoustRules.new()
	var me := _bike(track, 0.0, 0.0, 1)
	var t := _truck(track, me.sim, rules, 40.0, 0.0)
	assert_true(t.sim.stats.max_speed > BIKE_STATS.max_speed * 1.1, "mais rápido que uma moto (ADR-72: 1,3 → 1,15)")
	assert_almost_eq(BIKE_STATS.max_speed, (BIKE_STATS as BikeStats).max_speed, 0.001, "não mexe nos stats compartilhados")
	assert_true(t.lance_state.holstered, "sem lança")
	assert_eq(t.stance(), EncounterResolver.Stance.NONE)
	t.free()
	me.free()


func test_hit_zones_scale_turret_is_the_crit() -> void:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var me := _bike(track, 0.0, 0.0, 1)
	ref.add_fighter(me, Color.RED)
	var t := _truck(track, me.sim, ref.rules, 40.0, 0.0)
	ref.add_fighter(t, Color.BLUE)
	var f: JoustReferee.Fighter = ref.fighters[1]
	assert_true(f.crusher, "atropela")
	assert_true(f.hit_scale.x > 3.0, "zonas bem mais largas")
	# Um tiro na altura da torre, de frente, acerta a zona do capacete (crítico).
	var turret := Vector3(0.0, 2.15, -0.2)
	var hit := HitZones.first_hit(f.zone_space(turret + Vector3(0, 0, -4)), f.zone_space(turret + Vector3(0, 0, 4)), 0.0)
	assert_eq(hit[0], HitZones.Zone.HELMET, "a torre é o crítico")
	# A 1,5 m para o lado ainda pega o caminhão (numa moto passaria longe).
	var side := HitZones.first_hit(f.zone_space(Vector3(0.8, 0.9, -4)), f.zone_space(Vector3(0.8, 0.9, 4)), 0.0)
	assert_true(side[0] != HitZones.Zone.NONE, "o casco largo leva o tiro")
	assert_eq(HitZones.first_hit(Vector3(0.8, 0.9, -4), Vector3(0.8, 0.9, 4), 0.0)[0], HitZones.Zone.NONE, "numa moto, erraria")
	t.free()
	me.free()


func test_crush_hurts_the_bike_not_the_truck() -> void:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var me := _bike(track, 10.0, 0.0, 1)
	ref.add_fighter(me, Color.RED)
	var t := _truck(track, me.sim, ref.rules, 11.0, 0.0)
	ref.add_fighter(t, Color.BLUE)
	_in_tree([me, t])
	var crushed := []
	ref.crushed.connect(func(a: int, b: int, _p: Vector3) -> void: crushed.append([a, b]))
	ref._check_collisions(0.01)
	assert_eq(crushed.size(), 1, "passou por cima")
	assert_eq(crushed[0], [1, 0], "o caminhão atropela a moto")
	assert_true(ref.fighters[0].rider < ref.fighters[0].max_rider - 10.0, "dói no piloto")
	assert_true(ref.fighters[0].machine < ref.fighters[0].max_machine - 10.0, "e na moto")
	assert_eq(ref.fighters[1].rider, ref.fighters[1].max_rider, "o caminhão nem sente")
	t.free()
	me.free()


func test_crush_reaches_wider_than_a_bike_collision() -> void:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var me := _bike(track, 10.0, 1.6, 1)
	ref.add_fighter(me, Color.RED)
	var t := _truck(track, me.sim, ref.rules, 12.5, 0.0)
	ref.add_fighter(t, Color.BLUE)
	_in_tree([me, t])
	ref._check_collisions(0.01)
	assert_true(ref.fighters[0].machine < ref.fighters[0].max_machine, "a 1,6 m de lado o caminhão ainda pega")
	t.free()
	me.free()


func test_truck_is_never_unseated() -> void:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var me := _bike(track, 10.0, 0.0, 1)
	me.sim.speed = 60.0
	ref.add_fighter(me, Color.RED)
	var t := _truck(track, me.sim, ref.rules, 11.0, 0.0)
	ref.add_fighter(t, Color.BLUE)
	ref.grant_boost(0)
	ref._ram(0, 1, Vector3.ZERO)
	assert_false(ref.fighters[1].unseated, "não tem sela para perder")
	t.free()
	me.free()


func test_machine_gun_telegraphs_then_bursts() -> void:
	var track := RingTrack.new()
	var rules := JoustRules.new()
	var me := _bike(track, 0.0, 0.0, 1)
	var t := _truck(track, me.sim, rules, 50.0, 0.0)
	var shots := []
	t.fired.connect(func(from: Vector3, dir: Vector3) -> void: shots.append([from, dir]))
	t.set("_turret_t", 0.0)
	var dt := 1.0 / 120.0
	var aimed := false
	for k in 120 * 2:
		t._update_turret(dt)
		if t.turret_state == t.Turret.AIM:
			aimed = true
			assert_true(shots.is_empty(), "não atira durante o aviso")
	assert_true(aimed, "laser de aviso antes")
	assert_true(shots.size() >= 8, "rajada de muitas balas (%d)" % shots.size())
	for s: Array in shots:
		var dir: Vector3 = s[1]
		assert_true(dir.dot((me.sim.world_position() - (s[0] as Vector3)).normalized()) > 0.9, "na direção do alvo")
	t.free()
	me.free()


func test_bullet_damage_scales_with_the_shooter() -> void:
	var track := RingTrack.new()
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var me := _bike(track, 10.0, 0.0, 1)
	ref.add_fighter(me, Color.RED)
	var t := _truck(track, me.sim, ref.rules, 40.0, 0.0)
	ref.add_fighter(t, Color.BLUE)
	assert_true(ref.fighters[1].bullet_damage < 0.2, "cada bala da torre vale menos de um quinto de uma de pistola (ADR-72)")
	assert_almost_eq(ref.fighters[0].bullet_damage, 1.0, 0.001)
	t.free()
	me.free()


## ADR-131: mais forte que no ADR-72 (e outra vez no ADR-167), sem voltar ao que era antes dele (atropelo 18 e 24), e sempre com aviso.
func test_truck_hits_harder_but_still_warns() -> void:
	var p: Dictionary = CampaignRun.RIVALS[&"blindado"]
	assert_true(float(p.health) > 300.0 and float(p.dmg) > 1.0, "mais vida e dano")
	var rules := JoustRules.new()
	assert_true(rules.crush_rider < 18.0 and rules.crush_bike < 24.0, "o atropelo não volta ao exagero")
	assert_true(TruckBrain.LOCK_DISTANCE / 60.0 >= 0.4, "da mira travada ao golpe dá para esquivar ou ir de lado (ADR-182)")
	assert_true(TruckBoss.COOL_TIME > TruckBoss.BURST_TIME * 3.0, "rajadas curtas, pausas longas")


## ADR-166: nas curvas do Brejo novo o caminhão não entra na passarela nem cai na água.
func test_truck_keeps_to_the_winding_road() -> void:
	var track := BrejoTrack.new()
	for seed_no in 3:
		var me := _bike(track, 200.0 * seed_no, 4.0, 1)
		var t := _truck(track, me.sim, JoustRules.new(), 200.0 * seed_no + 120.0, 0.0)
		_in_tree([me, t])
		var far := 0.0
		for i in 60 * 40:
			me.sim.step(BikeIntent.new(0.8, 0.0, sin(i * 0.01) * 0.1), 1.0 / 60.0)
			t._physics_process(1.0 / 60.0)
			far += absf(t.sim.speed) / 60.0
			if t.sim.mode != BikeSim.Mode.TRACK and t.sim.mode != BikeSim.Mode.AIR:
				break
		assert_true(t.sim.mode != BikeSim.Mode.FIELD and t.sim.mode != BikeSim.Mode.FALLEN, "ficou na pista")
		assert_true(far > 300.0, "e andou: %.0f m" % far)
		t.free()
		me.free()


func _fight(track: RingTrack, me_s: float, truck_s: float, dir: int) -> Array:
	var ref := JoustReferee.new()
	ref.rules = JoustRules.new()
	var me := _bike(track, me_s, 0.0, dir)
	ref.add_fighter(me, Color.RED)
	var t := _truck(track, me.sim, ref.rules, truck_s, 0.0)
	ref.add_fighter(t, Color.BLUE)
	ref.fighters[1].side = 1
	t.referee = ref
	return [ref, me, t]


## ADR-167: o míssil avisa onde cai; parado no círculo dói, fora dele não.
func test_missiles_land_where_they_were_marked() -> void:
	var track := RingTrack.new()
	for stay: bool in [true, false]:
		var fight := _fight(track, 0.0, 80.0, 1)
		var ref: JoustReferee = fight[0]
		var hazards: BossHazards = fight[2].hazards
		var seen := []
		hazards.placed.connect(func(_id: int, kind: StringName, _p: Vector3, delay: float, _r: float) -> void: seen.append([kind, delay]))
		fight[1].sim.speed = 0.0
		hazards.mark(fight[1].sim.world_position(), 1.35, 5.0, 0.5)
		if not stay:
			fight[1].sim.s = 9.0
		for i in 60:
			hazards.step(1.0 / 60.0, ref, 1)
		assert_eq(ref.fighters[0].rider, ref.fighters[0].max_rider, "antes da hora, nada")
		for i in 30:
			hazards.step(1.0 / 60.0, ref, 1)
		assert_eq(ref.fighters[0].rider < ref.fighters[0].max_rider, stay)
		assert_eq(seen, [[&"missile", 1.35]])
		assert_true(hazards.items.is_empty())
		fight[2].free()
		fight[1].free()


func test_mines_wait_for_a_bike_and_fade_alone() -> void:
	var track := RingTrack.new()
	var fight := _fight(track, 0.0, 80.0, 1)
	var hazards: BossHazards = fight[2].hazards
	hazards.mine(track.to_world(0.0, 0.0), 5.0, 0.5)
	hazards.mine(track.to_world(40.0, 0.0), 5.0, 0.5)
	hazards.step(0.3, fight[0], 1)
	assert_eq(hazards.items.size(), 2, "leva um instante para armar")
	hazards.step(0.5, fight[0], 1)
	assert_eq(hazards.items.size(), 1, "a que está sob a moto explode")
	assert_true(fight[0].fighters[0].rider < fight[0].fighters[0].max_rider)
	assert_eq(fight[0].fighters[1].rider, fight[0].fighters[1].max_rider, "o dono não se fere")
	hazards.step(20.0, fight[0], 1)
	assert_true(hazards.items.is_empty(), "a outra apaga")
	fight[2].free()
	fight[1].free()


## Limpa-trilho, blindagem e torre: cada parte muda a luta.
func test_parts_break_in_order() -> void:
	var fight := _fight(RingTrack.new(), 0.0, 80.0, 1)
	var t: Node3D = fight[2]
	var f: JoustReferee.Fighter = fight[0].fighters[1]
	var broke := []
	t.broke.connect(func(part: int) -> void: broke.append(part))
	t.wear(1.0, f)
	assert_true(f.dmg_in < 1.0, "inteiro, a couraça segura")
	t.wear(0.65, f)
	assert_almost_eq(f.dmg_in, 1.0, 0.001)
	assert_almost_eq(t.exposed(), 1.0, 0.001)
	t.wear(0.35, f)
	assert_true(t.exposed() > 1.2, "o núcleo à mostra leva mais")
	t.wear(0.1, f)
	assert_eq(broke, [1, 2, 3])
	_in_tree([fight[1], t])
	t.set("_turret_t", 0.0)
	for i in 60:
		t._physics_process(1.0 / 60.0)
	assert_eq(t.gun_aim, 0.0, "sem torre, sem metralhadora")
	t.free()
	fight[1].free()


## A turbina avisa, trava a linha e passa direto por quem saiu dela.
func test_dash_warns_and_locks_the_lane() -> void:
	var track := RingTrack.new()
	var me := _bike(track, 0.0, -5.0, 1)
	var t := _truck(track, me.sim, JoustRules.new(), 110.0, 0.0)
	_in_tree([me, t])
	var b: TruckBrain = t.brain
	b._start_dash()
	var fast_at := -1.0
	for i in 200:
		if i == 50:
			me.sim.x = 6.0
		t._physics_process(1.0 / 60.0)
		if fast_at < 0.0 and t.sim.speed > 60.0:
			fast_at = i / 60.0
			assert_true(t.sim.x < 0.0, "a linha é a de antes")
		if b.move != TruckBrain.Move.DASH:
			break
	assert_true(fast_at > TruckBrain.DASH_WARN, "avisa antes de arrancar (%.2f s)" % fast_at)
	t.free()
	me.free()
