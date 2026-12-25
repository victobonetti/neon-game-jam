extends "res://tests/test_case.gd"
## ADR-142: granada de luz, besta de neon e drone caçador.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const DT := 1.0 / 60.0


class Dummy:
	extends Node3D
	var sim: BikeSim
	var lance_state := LanceState.new()
	var own := {}
	var base := JoustRules.new()
	var blind := false
	var look: Variant = null

	func rules_of(id: StringName) -> JoustRules:
		if not own.has(id):
			own[id] = WeaponStats.rules_for(base, id)
		return own[id]

	func show_shot(_kind: int, _dir: Vector3) -> void:
		pass

	func gaze() -> Vector3:
		return look if look != null else sim.forward_vector()


var ref: Node
var bikes: Array[Dummy] = []
var f: Array
var log := {}


func _arena(gaps: Array = [0.0, 30.0], perks: Array[StringName] = []) -> void:
	var track := RingTrack.new()
	ref = JoustReferee.new()
	ref.rules = JoustRules.new()
	bikes = []
	log = {"burst": 0, "lock": [], "down": 0, "hit": 0, "parried": 0}
	for i in gaps.size():
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.s = gaps[i]
		d.sim.speed = 0.0
		bikes.append(d)
		ref.add_fighter(d, Color.RED)
	f = ref.get("fighters")
	f[0].perks = perks
	ref.flash_burst.connect(func(_o: int, _p: Vector3) -> void: log.burst += 1)
	ref.drone_locked.connect(func(t: int, _id: int) -> void: log.lock.append(t))
	ref.drone_down.connect(func(_o: int, _id: int, _p: Vector3, _s: bool) -> void: log.down += 1)
	ref.drone_shot.connect(func(_t: int, _id: int, hit: bool) -> void: log["hit" if hit else "parried"] += 1)


func _run(seconds: float) -> void:
	for i in roundi(seconds / DT):
		ref.clock += DT
		ref.gadgets().step(DT)
		ref._step_bullets(DT)
		ref._step_pending_blasts(DT)


func _done() -> void:
	for d in bikes:
		d.free()
	ref.free()


func _hp(i: int) -> float:
	return f[i].rider + f[i].machine


func test_grenades_come_back() -> void:
	var r := WeaponStats.rules_for(JoustRules.new(), WeaponCatalog.FLASH)
	var belt := FlashState.new()
	belt.refill(r)
	assert_true(belt.throw(r))
	assert_false(belt.throw(r), "um instante entre as duas")
	belt.step(1.0, r)
	assert_true(belt.throw(r))
	belt.step(1.0, r)
	assert_false(belt.throw(r), "cinto vazio")
	belt.step(r.flash_regen - 1.9, r)
	assert_eq(belt.ammo, 1)
	belt.step(r.flash_regen, r)
	assert_eq(belt.ammo, 2)


func test_flash_blinds_by_where_you_look() -> void:
	_arena([0.0, 30.0])
	var r: JoustRules = f[0].rules_for(WeaponCatalog.FLASH, ref.rules)
	var mid: Vector3 = (ref.chest_of(0) + ref.chest_of(1)) * 0.5
	var there: Vector3 = (mid - ref.chest_of(1)).normalized()
	bikes[1].look = there
	bikes[0].look = -(mid - ref.chest_of(0)).normalized()
	ref.gadgets().burst(0, mid)
	assert_almost_eq(f[1].blind_until, r.flash_time, 0.1, "olhando: o tempo inteiro")
	assert_false(f[0].blinded(ref.clock), "de costas: nada")
	_run(DT * 2.0)
	assert_true(bikes[1].blind and not bikes[0].blind)
	f[1].blind_until = -1.0
	f[1].blind_rest = -1.0
	bikes[1].look = there.cross(Vector3.UP).normalized()
	bikes[0].look = (mid - ref.chest_of(0)).normalized()
	ref.gadgets().burst(0, mid)
	assert_true(f[1].blind_until - ref.clock < r.flash_time * 0.45, "de lado: pouco")
	assert_true(f[0].blinded(ref.clock), "quem jogou e olhou também")
	assert_true(f[0].blind_until - ref.clock <= Gadgets.SELF_BLIND + 0.001, "mas por um instante")
	_run(3.0)
	assert_false(bikes[1].blind, "passa")
	f[1].blind_until = -1.0
	f[1].blind_rest = -1.0
	bikes[1].look = -there
	ref.gadgets().burst(0, ref.chest_of(1) + there * 3.0)
	assert_true(f[1].blinded(ref.clock), "colada, cega até de costas")
	_done()
	_arena([0.0, 30.0], [&"sugador"] as Array[StringName])
	f[0].rider = 50.0
	bikes[1].look = there
	ref.gadgets().burst(0, mid)
	assert_almost_eq(f[0].rider, 58.0, 0.01, "cegar cura")
	_done()


func test_the_blind_take_more_from_every_hit() -> void:
	_arena([0.0, 30.0])
	bikes[1].look = (ref.chest_of(0) - ref.chest_of(1)).normalized()
	var had := _hp(1)
	ref._hurt(1, 0, 10.0, 0.0, &"bullet", WeaponCatalog.GUN, ref.chest_of(0))
	var plain := had - _hp(1)
	ref.gadgets().burst(0, ref.chest_of(0) + Vector3.UP)
	had = _hp(1)
	ref._hurt(1, 0, 10.0, 0.0, &"bullet", WeaponCatalog.GUN, ref.chest_of(0))
	var first := had - _hp(1)
	had = _hp(1)
	ref._hurt(1, 0, 10.0, 0.0, &"bullet", WeaponCatalog.GUN, ref.chest_of(0))
	assert_almost_eq(first / plain, 1.3, 0.05)
	assert_almost_eq((had - _hp(1)) / plain, 1.3, 0.05, "todos, enquanto durar")
	_done()


func test_grenade_flies_and_bursts_once() -> void:
	_arena([0.0, 90.0])
	ref.gadgets().throw_flash(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	_run(0.5)
	assert_eq(log.burst, 0)
	_run(0.6)
	assert_eq(log.burst, 1)
	_run(1.0)
	assert_eq(log.burst, 1)
	_done()


func test_blind_overlay_never_flickers() -> void:
	var last := 2.0
	for k in 100:
		var now := BlindOverlay.cover(2.0 * (1.0 - k / 99.0), 2.0)
		assert_true(now <= last, "só diminui")
		last = now
	assert_eq(BlindOverlay.cover(2.0, 2.0), 1.0)
	assert_eq(last, 0.0)


func test_crossbow_charges_and_rearms() -> void:
	var r := WeaponStats.rules_for(JoustRules.new(), WeaponCatalog.CROSSBOW)
	var xb := CrossbowState.new()
	assert_eq(xb.step(0.1, r, false), -1.0)
	xb.step(r.xb_charge * 0.5, r, true)
	assert_almost_eq(xb.step(DT, r, false), 0.5, 0.01)
	xb.step(0.3, r, true)
	assert_eq(xb.charge, 0.0, "rearmando não carrega")
	xb.step(r.xb_reload, r, true)
	xb.step(5.0, r, true)
	assert_eq(xb.step(DT, r, false), 1.0)
	assert_almost_eq(CrossbowState.power(r, 0.0) * r.gun_damage_rider, 15.0, 0.6)
	assert_eq(CrossbowState.power(r, 1.0) * r.gun_damage_rider, 45.0)


func test_bolt_drops_and_hurts_by_charge() -> void:
	var hurt := []
	for power: float in [0.34, 1.0]:
		_arena([0.0, 40.0])
		var from: Vector3 = ref.chest_of(0)
		var had := _hp(1)
		ref.fire(0, from, (ref.chest_of(1) - from).normalized(), power, WeaponCatalog.CROSSBOW)
		var flat: Vector3 = ref.bullets[0].vel
		_run(DT * 3.0)
		assert_true(ref.bullets.is_empty() or (ref.bullets[0].vel as Vector3).y < flat.y, "cai")
		_run(1.0)
		hurt.append(had - _hp(1))
		assert_true(ref.bullets.is_empty())
		_done()
	assert_true(hurt[0] > 0.0 and hurt[1] > hurt[0] * 2.0, "cheia dói bem mais: %s" % [hurt])


func test_drone_finds_the_first_rival_and_shoots() -> void:
	_arena([0.0, 150.0, 260.0])
	var had := _hp(1)
	ref.gadgets().launch(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	assert_eq(ref.gadgets().drones.size(), 1)
	_run(3.0)
	assert_eq(log.lock, [1], "gruda no primeiro do caminho")
	assert_true(log.hit > 1)
	_run(9.0)
	assert_eq(log.down, 1, "acabou a bateria")
	var total := had - _hp(1)
	assert_true(total > 36.0 and total < 52.0, "dano total: %.1f" % total)
	assert_almost_eq(_hp(2), f[2].max_rider + f[2].max_machine, 0.01)
	_done()


func test_drone_falls_alone_or_shot_down() -> void:
	_arena([0.0, 30.0])
	f[1].down = true
	ref.gadgets().launch(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	_run(5.2)
	assert_eq(log.lock, [], "ninguém para caçar")
	assert_eq(log.down, 1)
	f[1].down = false
	ref.gadgets().launch(0, ref.chest_of(1) + Vector3.UP * 2.0, bikes[0].sim.forward_vector())
	_run(0.5)
	var d: Dictionary = ref.gadgets().drones[0]
	for k in 2:
		assert_true(ref.gadgets().shot_at((d.pos as Vector3) + Vector3.UP * 5.0, (d.pos as Vector3) - Vector3.UP * 5.0, 1, 12.0))
	assert_eq(log.down, 2, "duas balas derrubam")
	ref.gadgets().launch(0, ref.chest_of(1) + Vector3.UP * 2.0, bikes[0].sim.forward_vector())
	_run(0.5)
	assert_false(ref.gadgets().shot_at(Vector3.ZERO, Vector3.ONE, 1, 12.0))
	ref.explode(1, ref.gadgets().drones[0].pos, -1, 0.1, 5.0)
	assert_true(ref.gadgets().drones.is_empty(), "explosão também")
	_done()


func test_drone_upgrades() -> void:
	_arena([0.0, 40.0, 70.0], [&"cacador"] as Array[StringName])
	ref.gadgets().launch(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	_run(1.0)
	assert_eq(log.lock, [1])
	f[1].down = true
	_run(2.0)
	assert_eq(log.lock, [1, -1, 2], "procura outro")
	_done()
	_arena([0.0, 40.0], [&"rancor"] as Array[StringName])
	bikes[0].rules_of(WeaponCatalog.DRONE).drone_count = 2
	bikes[0].rules_of(WeaponCatalog.DRONE).drone_time = 1.0
	var booms := []
	ref.exploded.connect(func(_o: int, _p: Vector3) -> void: booms.append(1))
	ref.gadgets().launch(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	assert_eq(ref.gadgets().drones.size(), 2)
	_run(3.0)
	assert_eq(booms.size(), 2)
	_done()
	_arena([0.0, 40.0], [&"elo_vital"] as Array[StringName])
	f[0].rider = 50.0
	ref.gadgets().launch(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	_run(3.0)
	assert_almost_eq(f[0].rider, 50.0 + log.hit * Gadgets.LINK_HEAL, 0.01, "cada tiro certo cura")
	_done()


## O bot cego larga tudo e segue reto.
func test_blind_rival_does_nothing() -> void:
	var rival: Node3D = load("res://src/vehicle/rival_bike.gd").new()
	var target := BikeSim.new(BikeStats.new(), RingTrack.new())
	rival.call("setup", target.track, BikeStats.new(), target, JoustRules.new(), 60.0, 0.0)
	rival.set("blind", true)
	for k in 60:
		rival.call("_physics_process", DT)
	assert_eq((rival.get("intent") as BikeIntent).steer, 0.0)
	assert_false((rival.get("lance_state") as LanceState).shielding)
	rival.free()


## A tela do online só desenha: tudo vem dos avisos do servidor (ADR-142).
func test_online_screen_follows_the_server() -> void:
	_arena([0.0, 40.0])
	var solo := ref
	ref = load("res://src/net/net_referee.gd").new()
	ref.rules = JoustRules.new()
	for d in bikes:
		ref.add_fighter(d, Color.RED)
	f = ref.get("fighters")
	var g: Gadgets = ref.gadgets()
	assert_true(g.mirror)
	var had := _hp(1)
	g.throw_flash(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	ref._apply_event(["flash_burst", 0, [1.0, 2.0, 3.0]])
	assert_true(g.flashes.is_empty(), "a lata some quando o servidor estoura")
	ref._apply_event(["blinded", 1, 0, 1.5])
	assert_true(f[1].blinded(ref.clock))
	ref._apply_event(["drone", 0, 77, 5.0, 0.0, 2.0, 1, ref.clock])
	for k in 60:
		g.step(DT)
	assert_eq(int(g.drones[0].target), -1, "sozinho não acha ninguém")
	ref._apply_event(["drone_locked", 1, 77])
	for k in 120:
		g.step(DT)
	assert_true((g.drones[0].pos as Vector3).distance_to(ref.chest_of(1)) < 6.0, "gruda no alvo")
	assert_almost_eq(_hp(1), had, 0.001, "sem ferir por conta própria")
	ref._apply_event(["drone_shot", 1, 77, true])
	ref._apply_event(["drone_struck", 1, [0.0, 1.0, 0.0]])
	ref._apply_event(["drone_down", 0, 77, [0.0, 1.0, 0.0], true])
	assert_true(g.drones.is_empty())
	ref._apply_event(["shot", 1, BikeSample.Shot.BOLT, [0.0, 1.0, 0.0], [0.0, 0.0, 1.0], ref.clock, 0.6])
	assert_eq(ref.bullets.size(), 1)
	assert_almost_eq(float(ref.bullets[0].damage), 0.6, 0.001)
	solo.free()
	_done()


## ADR-145: o aro da lança espera no centro e só vai para a ponta quando ela baixa.
func test_lance_ring_waits_at_the_centre() -> void:
	var hud := preload("res://src/ui/joust_hud.gd")
	var center := Vector2(320, 180)
	var tip := center + Vector2(-111, -93)
	assert_eq(hud.lance_sight_at(center, tip, 0.0), center, "erguida")
	assert_eq(hud.lance_sight_at(center, tip, 0.5), center, "descendo")
	assert_eq(hud.lance_sight_at(center, tip, 1.0), tip, "baixa")


## ADR-151: chega apagada, a mão aperta, as metades travam e só então ela acende; jogou, a próxima chega apagada.
func test_the_grenade_lights_up_when_the_hand_squeezes() -> void:
	var g := FlashModel.new()
	g._ready()
	var log: Array[String] = []
	g.pressed.connect(func() -> void: log.append("aperta"))
	g.lit_up.connect(func() -> void: log.append("acende"))
	g.advance(0.1, true)
	assert_eq(g.lit, 0.0, "apagada ao pegar")
	assert_true(g._halves[0].position.y > 0.002, "entreaberta")
	for i in 60:
		g.advance(1.0 / 60.0, true)
		if log.size() == 1:
			assert_eq(g.lit, 0.0, "apertando, ainda sem luz")
	assert_eq(log, ["aperta", "acende"] as Array[String])
	assert_true(g.lit > 0.8, "acesa")
	g.kick()
	assert_eq(g.lit if g._ball.visible else 0.0, 0.0, "a mão ficou vazia")
	for i in 50:
		g.advance(1.0 / 60.0, true)
	assert_true(g.here() and g.lit == 0.0, "a próxima chega apagada")
	g.free()


## ADR-158: o tipo é o da carta mais rara; no empate, o da última. Os atributos de todas ficam.
func test_each_card_changes_the_kind_and_keeps_its_gift() -> void:
	var run := CampaignRun.new()
	run.weapons = [&"granada"]
	var name_of := func(extra: Dictionary = {}) -> String: return FlashKind.LIST[run.flash_kind(extra)].name
	assert_eq(name_of.call(), "LUZ")
	run.apply(&"rapida")
	assert_eq(name_of.call(), "RÁPIDA")
	assert_eq(name_of.call(UpgradeCatalog.find(&"magnesio")), "MAGNÉSIO", "a carta mostrada já conta")
	assert_eq(name_of.call(UpgradeCatalog.find(&"faro")), "RÁPIDA", "a do drone não")
	run.apply(&"estrondo")
	var r: JoustRules = WeaponStats.rules_for(JoustRules.new(), &"granada", run.weapon_mods(&"granada"))
	var base: Dictionary = WeaponStats.TABLE.granada
	assert_eq(r.flash_kind, FlashKind.BLAST)
	assert_eq(r.flash_ammo, int(base.flash_ammo) + 1, "a rápida continua valendo")
	assert_almost_eq(r.flash_time, float(base.flash_time) * 0.5, 0.001, "estrondo cega pouco")
	run.apply(&"sugador")
	assert_eq(name_of.call(), "ESTRONDO", "uma prata depois não desfaz")
	run.apply(&"poco")
	r = WeaponStats.rules_for(JoustRules.new(), &"granada", run.weapon_mods(&"granada"))
	assert_eq(r.flash_kind, FlashKind.GRAVITY, "empate: a última")
	assert_almost_eq(r.flash_time, float(base.flash_time), 0.001, "e cega inteiro de novo")
	assert_almost_eq(r.flash_damage, float(base.flash_damage) + 20.0, 0.001, "o dano fica")
	run.apply(&"antimateria")
	r = WeaponStats.rules_for(JoustRules.new(), &"granada", run.weapon_mods(&"granada"))
	assert_eq([r.flash_kind, r.flash_rest], [FlashKind.DARK, FlashKind.GRAVITY], "as outras seguem no tipo de antes")
	for u in UpgradeCatalog.ALL:
		if u.get("weapon", &"") == WeaponCatalog.FLASH:
			assert_eq(FlashKind.LIST.filter(func(k: Dictionary) -> bool: return k.card == u.id).size(), 1, "%s tem tipo" % u.id)


func test_the_hole_grows_with_the_other_cards() -> void:
	for want: Array in [[[], 0], [[&"poco", &"curto"], 0], [[&"antimateria"], 1], [[&"antimateria", &"rapida"], 2], [[&"rapida", &"antimateria", &"sugador"], 3],
			[[&"poco", &"antimateria"], 3], [[&"antimateria", &"faro"], 1]]:
		assert_eq(FlashKind.hole_power(want[0]), want[1], str(want[0]))
	for power: int in [1, 2, 3]:
		_arena([0.0, 60.0], [&"antimateria"] as Array[StringName])
		bikes[0].own[WeaponCatalog.FLASH] = WeaponStats.rules_for(bikes[0].base, WeaponCatalog.FLASH, [["hole_power", "=", power]])
		for x: Object in f:
			x.max_rider = 150.0
			x.max_machine = 150.0
			x.rider = 150.0
			x.machine = 150.0
		var g: Gadgets = ref.gadgets()
		assert_almost_eq(g.hole_reach(0), Gadgets.HOLE_REACH[power - 1], 0.001)
		g.hole_at(0, ref.chest_of(1), Gadgets.HOLE_WARN)
		for i in 60:
			g.step(DT)
		assert_almost_eq(f[1].rider, [90.0, 60.0, 0.0][power - 1], 0.01, "força %d" % power)
		_done()


func test_the_grenade_changes_its_lights_with_the_kind() -> void:
	var g := FlashModel.new()
	g._ready()
	var metal := (g._halves[0].get_child(0) as MeshInstance3D).mesh
	var seen := {}
	for n in FlashKind.LIST.size():
		g.kind = n
		seen[g._line_mat.get_shader_parameter("tint")] = true
		assert_eq((g._halves[0].get_child(0) as MeshInstance3D).mesh, metal)
	assert_eq(seen.size(), FlashKind.LIST.size(), "uma cor para cada")
	g.free()


## ADR-158: ela nunca estoura na batida: quica e estoura logo depois, perto de onde bateu.
func test_grenade_bounces_before_it_bursts() -> void:
	_arena([0.0, 25.0])
	var g: Gadgets = ref.gadgets()
	var fuse: float = f[0].rules_for(WeaponCatalog.FLASH, ref.rules).flash_fuse
	for foe: bool in [true, false]:
		bikes[1].sim.speed = 40.0 if foe else 0.0
		var burst_at := []
		ref.flash_burst.connect(func(_o: int, p: Vector3) -> void: burst_at.append(p))
		var from: Vector3 = ref.chest_of(0) + Vector3.UP * 0.6
		g.throw_flash(0, from, (ref.chest_of(1) - from).normalized() if foe else (bikes[0].sim.forward_vector() + Vector3.DOWN * 0.6).normalized())
		if not foe:
			bikes[1].sim.s = 120.0
		var hit_at := -1.0
		var where := Vector3.ZERO
		for i in 240:
			ref.clock += DT
			g.step(DT)
			if g.flashes.is_empty():
				break
			if int(g.flashes[0].hops) > 0 and hit_at < 0.0:
				hit_at = ref.clock
				where = g.flashes[0].pos
				assert_true(burst_at.is_empty(), "não na hora")
		assert_true(hit_at > 0.0 and burst_at.size() == 1, "bateu e estourou")
		assert_almost_eq(ref.clock - hit_at, fuse, DT * 1.5)
		assert_true((burst_at[0] as Vector3).distance_to(where) > 0.3, "andou depois de bater")
		assert_true((burst_at[0] as Vector3).distance_to(where) < 8.0, "mas pouco: %s" % (burst_at[0] as Vector3).distance_to(where))
		if foe:
			assert_true((burst_at[0] as Vector3).distance_to(ref.chest_of(1)) < 6.0, "perto do rival")
		assert_true((burst_at[0] as Vector3).y > 0.0, "acima do chão")
	_done()


## Sem bater em nada, ela não estoura no meio do caminho.
func test_grenade_waits_for_a_surface() -> void:
	_arena([0.0, 90.0])
	ref.gadgets().throw_flash(0, ref.chest_of(0) + Vector3.UP, Vector3.UP)
	_run(1.5)
	assert_eq(log.burst, 0)
	_run(6.0)
	assert_eq(log.burst, 1)
	var inside: Vector3 = -bikes[0].sim.track.outward(0.0)
	ref.gadgets().throw_flash(0, ref.chest_of(0) + inside * 12.0, inside + Vector3.DOWN)
	_run(0.1)
	assert_eq(ref.gadgets().flashes[0].hops, 1, "quica também no miolo da arena")
	assert_true(ref.gadgets().flashes[0].pos.y > 0.0)
	_done()


## ADR-152: a primeira granada abre o buraco negro; avisa, arrasta e destrói; a segunda é comum.
func test_antimatter_opens_once_warns_and_destroys() -> void:
	_arena([0.0, 60.0], [&"antimateria"] as Array[StringName])
	bikes[0].own[WeaponCatalog.FLASH] = WeaponStats.rules_for(bikes[0].base, WeaponCatalog.FLASH, [["hole_power", "=", 3]])
	var g: Gadgets = ref.gadgets()
	var opened := []
	ref.hole_opened.connect(func(o: int, _p: Vector3, _t: float) -> void: opened.append(o))
	for d in bikes:
		d.sim.speed = 0.0
	assert_true(g.dark_ready(0) and not g.dark_ready(1))
	g.throw_flash(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	assert_false(g.dark_ready(0), "uma por luta")
	assert_true(g.flashes[0].dark)
	g.throw_flash(0, ref.chest_of(0) + Vector3.UP, bikes[0].sim.forward_vector())
	assert_false(g.flashes[1].dark, "a segunda é comum")
	g.flashes.clear()
	g.open_hole(0, bikes[1].sim.world_position() + bikes[1].sim.track.tangent(bikes[1].sim.s) * 9.0)
	assert_eq(opened, [0])
	var from: float = bikes[1].sim.s
	for i in 50:
		g.step(DT)
	assert_eq(bikes[1].sim.s, from, "no aviso não puxa")
	assert_true(f[1].rider > 0.0)
	for i in 110:
		g.step(DT)
	assert_true(bikes[1].sim.s != from, "arrastou")
	assert_true(f[1].rider <= 0.0, "caiu dentro")
	assert_eq(f[1].last_hit_by, 0, "a derrubada é de quem jogou")
	for i in 100:
		g.step(DT)
	assert_true(g.holes.is_empty(), "fecha")
	_done()


## Quem está de boost escapa, chefe só se machuca e quem jogou também, uma vez cada.
func test_antimatter_spares_boost_bosses_and_the_thrower() -> void:
	_arena([0.0, 60.0], [&"antimateria"] as Array[StringName])
	var g: Gadgets = ref.gadgets()
	f[1].boost_until = ref.clock + 99.0
	var had := _hp(1)
	g.hole_at(0, ref.chest_of(1), Gadgets.HOLE_WARN)
	for i in 30:
		g.step(DT)
	assert_eq(_hp(1), had, "de boost, nada")
	f[1].boost_until = -1.0
	f[1].is_boss = true
	f[1].max_rider = 300.0
	f[1].rider = 300.0
	f[1].machine = 300.0
	for i in 30:
		g.step(DT)
	assert_true(f[1].rider < 300.0 and f[1].rider > 200.0, "chefe se machuca: %s" % f[1].rider)
	var mine := _hp(0)
	g.holes.clear()
	g.hole_at(0, ref.chest_of(0), Gadgets.HOLE_WARN)
	for i in 30:
		g.step(DT)
	assert_true(_hp(0) < mine and f[0].rider > 0.0, "quem jogou paga, mas não morre inteiro")
	_done()


func test_gravity_pulls_rivals_once_and_never_the_thrower() -> void:
	_arena([0.0, 30.0], [&"poco"] as Array[StringName])
	var at: Vector3 = ref.chest_of(1) - (ref.chest_of(1) - ref.chest_of(0)).normalized() * 12.0
	ref.gadgets().burst(0, at)
	assert_eq(bikes[1].sim.mode, BikeSim.Mode.AIR, "puxado")
	assert_true(bikes[1].sim.air_vel.dot(at - ref.chest_of(1)) > 0.0, "na direção do estouro")
	assert_eq(bikes[0].sim.mode, BikeSim.Mode.TRACK, "quem jogou fica")
	_done()
	_arena([0.0, 90.0], [&"poco"] as Array[StringName])
	ref.gadgets().burst(0, ref.chest_of(0))
	assert_eq(bikes[1].sim.mode, BikeSim.Mode.TRACK, "longe demais")
	_done()


## ADR-152: na tela do online cada um arrasta só a própria moto; quem cai é o servidor que diz.
func test_online_screen_drags_only_its_own_bike() -> void:
	_arena([0.0, 12.0])
	ref = load("res://src/net/net_referee.gd").new()
	ref.rules = JoustRules.new()
	for d in bikes:
		ref.add_fighter(d, Color.RED)
	f = ref.get("fighters")
	var g: Gadgets = ref.gadgets()
	var mine: float = bikes[0].sim.s
	var theirs: float = bikes[1].sim.s
	var had := _hp(0)
	var at: Vector3 = bikes[0].sim.track.to_world(8.0, 0.0) + Vector3.UP
	ref._apply_event(["hole_opened", 1, [at.x, at.y, at.z], ref.clock - Gadgets.HOLE_WARN])
	assert_eq(g.holes.size(), 1)
	for k in 90:
		g.step(DT)
	assert_true(bikes[0].sim.s > mine + 1.0, "a minha é puxada")
	assert_almost_eq(bikes[1].sim.s, theirs, 0.001, "a dele vem do servidor")
	assert_almost_eq(_hp(0), had, 0.001)


## ADR-154: quem está cego, ou acabou de voltar a enxergar, não é cegado de novo.
func test_no_endless_blindness() -> void:
	_arena([0.0, 40.0])
	var r := JoustRules.new()
	var g: Gadgets = ref.gadgets()
	var ahead: Vector3 = ref.chest_of(1) + bikes[1].sim.forward_vector() * 6.0
	g.burst(0, ahead)
	var until: float = f[1].blind_until
	assert_true(until > r.flash_time * 0.9)
	ref.clock = until - 0.2
	g.burst(0, ahead)
	assert_almost_eq(f[1].blind_until, until, 0.001, "não estica")
	ref.clock = until + Gadgets.REST - 0.1
	g.burst(0, ahead)
	assert_false(f[1].blinded(ref.clock), "ainda protegido")
	ref.clock = until + Gadgets.REST + 0.1
	g.burst(0, ahead)
	assert_true(f[1].blinded(ref.clock), "de novo, só depois")
	_done()


## ADR-156: o clarão aparece em cima do rival cego e some quando ele volta a enxergar; nunca no jogador.
func test_blind_rival_wears_a_glow() -> void:
	_arena([0.0, 40.0])
	var fx := GadgetFx.new()
	fx.referee = ref
	fx._ready()
	fx._process(0.016)
	assert_false(fx._dazed[0].visible)
	f[0].blind_total = 2.0
	f[0].blind_until = ref.clock + 2.0
	fx._process(0.016)
	assert_false(fx._dazed[0].visible, "a sua é a tela branca")
	f[1].blind_total = 2.0
	f[1].blind_until = ref.clock + 2.0
	fx._process(0.016)
	assert_true(fx._dazed[0].visible)
	ref.clock += 2.1
	fx._process(0.016)
	assert_false(fx._dazed[0].visible)
	fx.free()
	_done()


## ADR-159: a própria granada cega por um instante quem olha, e é só isso.
func test_own_flash_is_a_small_price() -> void:
	_arena([0.0, 200.0], [&"sugador", &"curto"] as Array[StringName])
	var ahead: Vector3 = ref.chest_of(0) + bikes[0].sim.forward_vector() * 6.0
	bikes[0].look = bikes[0].sim.forward_vector()
	f[0].rider = 50.0
	var g: Gadgets = ref.gadgets()
	g.burst(0, ahead)
	assert_true(f[0].blinded(ref.clock))
	assert_almost_eq(f[0].blind_until - ref.clock, Gadgets.SELF_BLIND, 0.05)
	assert_almost_eq(f[0].rider, 50.0, 0.001, "nem cura nem fere")
	assert_eq(f[0].blind_bonus, 0.0, "os rivais não batem mais forte")
	var until: float = f[0].blind_until
	ref.clock = until - 0.1
	g.burst(0, ahead)
	assert_almost_eq(f[0].blind_until, until, 0.001, "duas seguidas não esticam")
	ref.clock = until + 0.1
	g.burst(1, ahead)
	assert_true(f[0].blind_until - ref.clock > Gadgets.SELF_BLIND, "e não protege da granada do rival")
	_done()


## ADR-159: o braço arma antes; ela sai no fim do golpe, uma vez só, e a luz da mão não quebra em nenhum tipo.
func test_throw_leaves_the_hand_at_the_end_of_the_swing() -> void:
	var before := FlashAnim.pose(1.0 - 0.13, 1.0, 0.0, 0.0, 0.0)
	var gone := FlashAnim.pose(1.0 - FlashAnim.RELEASE, 1.0, 0.0, 0.0, 0.0)
	assert_true((before.xf as Transform3D).origin.z > (gone.xf as Transform3D).origin.z + 0.15, "de trás para a frente")
	assert_true(float(before.grip) > float(gone.grip) + 0.3, "fechada ao armar, aberta ao soltar")
	assert_true(FlashAnim.TIME * FlashAnim.RELEASE < 0.15, "sem atraso que se sinta")
	assert_true(FlashAnim.TIME < FlashState.BETWEEN)
	var belt := FlashState.new()
	assert_true(belt.throw(JoustRules.new()) and belt.armed(), "ainda na mão")
	var out := 0
	for i in 60:
		out += int(belt.leaves(1.0 / 60.0))
		assert_eq(out, 0 if i < 6 else 1, "sai uma vez, no fim do golpe (%d)" % i)
	assert_false(belt.armed())
