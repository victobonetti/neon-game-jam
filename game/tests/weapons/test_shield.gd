extends "res://tests/test_case.gd"
## ADR-136: o escudo de choque. Força que o tempo e o dano gastam, proteção só na frente e batida que
## cresce com a velocidade.

const JoustReferee := preload("res://src/joust/joust_referee.gd")
const ServerReferee := preload("res://src/net/server_referee.gd")
const TOP := 58.0


class Dummy extends Node3D:
	var sim: BikeSim
	var lance_state := LanceState.new()
	var guard := ShieldState.new()
	var boosting := false
	var crusher := false
	var held: StringName = &"escudo"
	var mods: Array = []

	func held_weapon() -> StringName:
		return held

	func melee_id() -> StringName:
		return held if WeaponCatalog.is_swung(held) else &"espada"

	func rules_of(id: StringName) -> JoustRules:
		return WeaponStats.rules_for(JoustRules.new(), id, mods if id == &"escudo" else [])


var _nodes: Array = []


## Dois de frente, a `gap` m um do outro, com o primeiro de escudo aberto.
func _arena(mine: float, theirs: float, gap := 2.0, side := 0.0, script: Script = JoustReferee) -> Node:
	var root := (Engine.get_main_loop() as SceneTree).root
	var track := RingTrack.new()
	var ref: Node = script.new()
	ref.set("rules", JoustRules.new())
	root.add_child(ref)
	_nodes.append(ref)
	for i in 2:
		var d := Dummy.new()
		d.sim = BikeSim.new(BikeStats.new(), track)
		d.sim.direction = 1 if i == 0 else -1
		d.sim.s = 40.0 + (gap if i == 1 else 0.0) * _way(track)
		d.sim.x = side * i
		d.sim.speed = mine if i == 0 else theirs
		root.add_child(d)
		_nodes.append(d)
		ref.call("add_fighter", d, Color.RED)
	_open(ref, 0)
	return ref


## +1 se andar para a frente aumenta `s`.
func _way(track: RingTrack) -> float:
	var sim := BikeSim.new(BikeStats.new(), track)
	sim.s = 40.0
	return signf(sim.forward_vector().dot(track.to_world(41.0, 0.0) - track.to_world(40.0, 0.0)))


func _open(ref: Node, i: int) -> void:
	var g: ShieldState = ref.get("fighters")[i].guard
	g.step(0.001, JoustRules.new(), false)
	g.refill()
	g.step(0.001, JoustRules.new(), true)
	g.open_for = 0.4  # já passou da defesa perfeita


func _done() -> void:
	for n: Node in _nodes:
		n.free()
	_nodes.clear()


func test_time_wears_it_out() -> void:
	var r := JoustRules.new()
	var g := ShieldState.new()
	var at := {}
	for k in 260:
		g.step(0.01, r, true)
		at[k + 1] = g.strength(r)
	assert_almost_eq(at[55], 1.0, 0.001, "cheio no começo")
	assert_true(at[100] > 0.7 and at[100] < 0.85, "1 s: uns 80%% (%.2f)" % at[100])
	assert_true(at[150] > 0.45 and at[150] < 0.6, "1,5 s: metade (%.2f)" % at[150])
	assert_eq(at[260], 0.0, "2,6 s: fechou")
	assert_true(not g.open, "seguro no fim, não reabre sozinho")
	g.step(0.3, r, false)
	g.step(0.01, r, true)
	assert_true(not g.open and g.dry, "sem reserva não abre")
	g.step(1.0, r, false)
	g.step(0.01, r, true)
	assert_true(g.open and g.strength(r) < 0.65, "1 s de descanso não devolve tudo (%.2f)" % g.strength(r))
	g.step(3.0, r, false)
	assert_eq(g.reserve, 1.0, "3 s fechado enchem")


func test_damage_wears_it_out() -> void:
	for kind: StringName in [&"melee", &"blast"]:
		var ref := _arena(30.0, 30.0, 8.0)
		var f: Object = ref.get("fighters")[0]
		ref.call("_hurt", 0, 1, 42.0, 47.0, kind, &"bazuca" if kind == &"blast" else &"")
		assert_true(f.rider > 97.0, "%s: segurou quase tudo (%.1f)" % [kind, f.rider])
		if kind == &"blast":
			assert_eq(f.guard.reserve, 0.0, "a bazuca zera")
			assert_false(f.guard.open)
			ref.call("_hurt", 0, 1, 40.0, 0.0, kind)
			assert_almost_eq(f.rider, 100.0 - 42.0 * 0.05 - 40.0, 0.5, "o próximo entra inteiro")
		else:
			assert_true(f.guard.reserve > 0.15 and f.guard.reserve < 0.5, "o golpe gastou parte (%.2f)" % f.guard.reserve)
		_done()


func test_opening_in_time_is_perfect() -> void:
	var ref := _arena(30.0, 30.0, 8.0)
	var f: Object = ref.get("fighters")[0]
	f.guard.open_for = 0.05
	ref.call("_hurt", 0, 1, 90.0, 90.0, &"blast", WeaponCatalog.BAZOOKA)
	assert_eq(f.rider + f.machine, 200.0, "nada passa")
	assert_eq(f.guard.reserve > 0.99, true, "nem gasta")
	_done()
	assert_false(UpgradeCatalog.fits(UpgradeCatalog.find(&"aura_longa"), [WeaponCatalog.SHIELD]), "carta de aura não serve")
	assert_true(UpgradeCatalog.fits(UpgradeCatalog.find(&"aura_longa"), [WeaponCatalog.LANCE]))


## ADR-138: abrir e fechar depressa não renova a defesa perfeita.
func test_tapping_is_not_a_perfect_wall() -> void:
	var g := ShieldState.new()
	var r := JoustRules.new()
	var fresh := 0
	for i in 600:
		g.step(1.0 / 60.0, r, i % 8 < 4)
		if g.opened_now and g.open_for < 1.0:
			fresh += 1
	assert_eq(fresh, 1, "só a primeira")
	for i in 40:
		g.step(1.0 / 60.0, r, false)
	g.step(1.0 / 60.0, r, true)
	assert_true(g.open and g.open_for < 0.1, "depois de 0,6 s fechado, vale de novo")


func test_only_the_front() -> void:
	var ref := _arena(30.0, 30.0, 8.0)
	var f: Object = ref.get("fighters")[0]
	var pose: Transform3D = f.sim.pose()
	assert_true(ShieldState.faces(pose, pose * Vector3(0, 1, -10), 120.0), "frente")
	assert_true(ShieldState.faces(pose, pose * Vector3(8, 1, -8), 120.0), "45 graus")
	assert_false(ShieldState.faces(pose, pose * Vector3(8, 1, 0), 120.0), "lado")
	assert_true(ShieldState.faces(pose, pose * Vector3(8, 1, 0), 200.0), "MURALHA cobre o lado")
	assert_false(ShieldState.faces(pose, pose * Vector3(0, 1, 10), 200.0), "costas")
	ref.get("fighters")[1].sim.s = 40.0 - 8.0 * _way(f.sim.track)
	ref.call("_hurt", 0, 1, 20.0, 0.0, &"melee")
	assert_eq(f.rider, 80.0, "por trás passa")
	_done()
	for kind: StringName in [&"fire", &"fall"]:
		var other := _arena(30.0, 30.0, 8.0)
		other.call("_hurt", 0, 1, 20.0, 0.0, kind)
		assert_eq(other.get("fighters")[0].rider, 80.0, "%s passa" % kind)
		_done()
	var bomb := _arena(30.0, 30.0, 8.0)
	bomb.call("_hurt", 0, 1, 20.0, 0.0, &"blast", WeaponCatalog.NUKE)
	assert_eq(bomb.get("fighters")[0].rider, 80.0, "a nuke passa")
	_done()


## Dano no piloto do rival numa batida a `speed`.
func _bash(speed: float, worn := 0.0, script: Script = JoustReferee) -> Array:
	var ref := _arena(speed, 40.0, 2.0, 0.0, script)
	var a: Object = ref.get("fighters")[0]
	var b: Object = ref.get("fighters")[1]
	b.guard.drain()
	a.guard.reserve -= worn
	ref.call("_check_collisions", 1.0 / 60.0)
	var out := [100.0 - b.rider, 100.0 - a.rider + 100.0 - a.machine, a.sim.speed / speed]
	_done()
	return out


func test_bash_grows_with_speed() -> void:
	var slow := _bash(22.0)
	var mid := _bash(47.0)
	var full := _bash(TOP)
	assert_true(slow[0] > 1.0 and slow[0] < 5.0, "80 km/h quase nada (%.1f)" % slow[0])
	assert_true(mid[0] > 20.0 and mid[0] < 28.0, "170 km/h (%.1f)" % mid[0])
	assert_true(full[0] > 38.0 and full[0] < 44.0, "no talo (%.1f)" % full[0])
	for hit: Array in [slow, mid, full]:
		assert_eq(hit[1], 0.0, "quem bate não sofre")
	assert_almost_eq(full[2], 0.7, 0.05, "sobra 70% da velocidade")
	assert_true(_bash(TOP, 0.62)[0] < full[0] * 0.6, "aberto há tempo demais bate menos")
	assert_almost_eq(_bash(TOP, 0.0, ServerReferee)[0], full[0], 0.01, "no servidor é igual")


func test_shield_against_shield() -> void:
	var ref := _arena(TOP, 40.0)
	_open(ref, 1)
	ref.call("_check_collisions", 1.0 / 60.0)
	var both: Array = ref.get("fighters")
	assert_eq(both[0].rider, 100.0, "o mais forte passa")
	assert_true(both[1].rider < 85.0, "o mais fraco leva (%.1f)" % both[1].rider)
	assert_eq(both[1].guard.reserve, 0.0, "e fica sem escudo")
	_done()
	ref = _arena(50.0, 50.0)
	_open(ref, 1)
	ref.call("_check_collisions", 1.0 / 60.0)
	for f: Object in ref.get("fighters"):
		assert_eq(f.rider + f.machine, 200.0, "empate não fere")
		assert_eq(f.guard.reserve, 0.0, "empate zera os dois")
	_done()


func test_crusher_goes_through() -> void:
	var ref := _arena(TOP, 40.0)
	var both: Array = ref.get("fighters")
	both[1].crusher = true
	both[1].guard = null
	ref.call("_check_collisions", 1.0 / 60.0)
	var r: JoustRules = ref.get("rules")
	assert_almost_eq(100.0 - both[0].rider, r.crush_rider * (1.0 - ShieldState.CRUSH_BLOCK), 0.6, "um terço atravessa")
	assert_eq(both[0].guard.reserve, 0.0, "e o escudo acaba")
	assert_true(both[1].rider < 70.0, "mas ele sente a batida")
	_done()


func test_upgrades() -> void:
	var ref := _arena(30.0, 30.0, 12.0)
	var f: Object = ref.get("fighters")[0]
	f.perks.append(&"espelho")
	var chest: Vector3 = ref.call("chest_of", 0)
	var way: Vector3 = f.sim.forward_vector()
	ref.call("fire", 1, chest + way * 4.0, -way)
	ref.call("_step_bullets", 1.0 / 60.0)
	assert_eq(f.rider, 100.0, "ESPELHO: nada entra")
	assert_eq((ref.get("bullets") as Array).size(), 1, "e a bala volta")
	assert_eq(int(ref.get("bullets")[0].owner), 0, "agora é dele")
	f.perks.append(&"estilhaco")
	ref.call("_hurt", 0, 1, 60.0, 60.0, &"blast")
	assert_eq((ref.get("_pending_blasts") as Array).size(), 1, "ESTILHAÇO: zerou por dano, estoura")
	_done()
	ref = _arena(TOP, 40.0)
	(ref.get("fighters")[0].node as Dummy).mods = [["holo_refund", "+", 0.5]]
	ref.get("fighters")[0].guard.reserve = 0.4
	ref.get("fighters")[1].guard.drain()
	ref.call("_check_collisions", 1.0 / 60.0)
	assert_almost_eq(ref.get("fighters")[0].guard.reserve, 0.9, 0.01, "EMBALO: bater devolve")
	_done()


func test_the_bike_opens_it() -> void:
	var track := RingTrack.new()
	var bike: Node3D = load("res://src/vehicle/bike.gd").new()
	bike.set("rules", JoustRules.new())
	(Engine.get_main_loop() as SceneTree).root.add_child(bike)
	bike.call("set_weapons", [WeaponCatalog.SHIELD])
	bike.set("sim", BikeSim.new(BikeStats.new(), track))
	var intent := BikeIntent.new(1.0, 0.0, 0.0)
	intent.shield = true
	assert_false(bike.call("weapon_input", intent, false), "nada vai para o bastonete")
	assert_true(bike.get("guard_held"), "a guarda abre")
	intent.shield = false
	var thrown := []
	bike.connect("shield_thrown", func(_o: Vector3, _d: Vector3, k: float) -> void: thrown.append(k))
	bike.call("weapon_input", intent, false)
	bike.call("weapon_input", intent, true)
	bike.call("weapon_input", intent, true)
	assert_eq(thrown, [1.0], "atacar arremessa, uma vez por aperto")
	assert_true((bike.get("guard") as ShieldState).away)
	bike.free()


## Solta o disco e roda até ele voltar. Devolve [acertos, ricochetes, s de voo].
func _throw(ref: Node, dir: Vector3) -> Array:
	var hits := []
	var bounced := []
	ref.connect("disc_hit", func(_a: int, b: int, k: float, _p: Vector3) -> void: hits.append([b, k]))
	ref.connect("disc_bounced", func(_a: int, p: Vector3) -> void: bounced.append(p))
	var me: Object = ref.get("fighters")[0]
	ref.call("throw_shield", 0, me.sim.world_position() + Vector3.UP * 1.2, dir, me.guard.launch(JoustRules.new()))
	var time := 0.0
	while not (ref.get("discs") as Array).is_empty() and time < 8.0:
		ref.call("_step_discs", 1.0 / 60.0)
		time += 1.0 / 60.0
		me.guard.step(1.0 / 60.0, JoustRules.new(), false)
	return [hits, bounced, time]


func test_thrown_disc_hits_and_returns() -> void:
	var ref := _arena(0.0, 0.0, 30.0)
	var me: Object = ref.get("fighters")[0]
	var foe: Object = ref.get("fighters")[1]
	foe.guard.drain()
	var out := _throw(ref, (foe.sim.world_position() - me.sim.world_position()).normalized())
	assert_eq(out[0].size(), 1, "uma vez: não dobra ao virar")
	assert_almost_eq(foe.rider, 76.0, 0.1)
	assert_true(out[2] < 2.0, "voltou (%.1f s)" % out[2])
	assert_false(me.guard.away, "está na mão")
	assert_true(me.guard.reserve < 0.75, "custou reserva e não recarregou no ar")
	_done()


func test_thrown_disc_bounces_on_walls() -> void:
	for track: RingTrack in [RingTrack.new(), load("res://src/tracks/torcido_track.gd").new(), load("res://src/tracks/serra_track.gd").new()]:
		var ref := _arena(0.0, 0.0, 30.0)
		for i in 2:
			var node: Dummy = ref.get("fighters")[i].node
			node.sim = BikeSim.new(BikeStats.new(), track)
			node.sim.s = 60.0 + 200.0 * i
			ref.get("fighters")[i].sim = node.sim
		var me: Object = ref.get("fighters")[0]
		var out := _throw(ref, (me.sim.forward_vector() + track.outward(60.0) * 0.8).normalized())
		assert_true(out[1].size() >= 1, "%s: bateu no muro (%d)" % [track.get_script().resource_path.get_file(), out[1].size()])
		for p: Vector3 in out[1]:
			var at := track.project(p)
			assert_true(absf(at.y) <= track.half_width + 0.5, "%s: dentro da pista %s %s" % [track.get_script().resource_path.get_file(), at, p])
		assert_true(out[2] < 6.2, "volta sempre (%.1f)" % out[2])
		assert_false(me.guard.away)
		_done()


## Um rival em fuga na curva: o ímã mira onde ele vai estar.
func test_disc_leads_a_fleeing_rival() -> void:
	var ref := _arena(0.0, 40.0, 38.0)
	var foe: Object = ref.get("fighters")[1]
	foe.sim.direction = 1
	foe.guard.drain()
	var me: Object = ref.get("fighters")[0]
	me.aim_help = true
	var hits := []
	ref.connect("disc_hit", func(_a: int, b: int, _k: float, _p: Vector3) -> void: hits.append(b))
	ref.call("throw_shield", 0, me.sim.world_position() + Vector3.UP * 1.2, me.sim.forward_vector(), 1.0)
	for i in 90:
		foe.sim.s = foe.sim.track.wrap_s(foe.sim.s + 40.0 * _way(foe.sim.track) / 60.0)
		ref.call("_step_discs", 1.0 / 60.0)
	assert_true(hits.size() >= 1, "pegou o rival em fuga")
	_done()


func test_disc_can_be_parried() -> void:
	var ref := _arena(0.0, 0.0, 30.0)
	var foe: Object = ref.get("fighters")[1]
	foe.guard.drain()
	foe.lance.shield_time = 0.1
	var me: Object = ref.get("fighters")[0]
	var out := _throw(ref, (foe.sim.world_position() - me.sim.world_position()).normalized())
	assert_eq(out[0].size(), 0, "não acertou")
	assert_true(out[2] < 1.0, "e voltou na hora (%.1f)" % out[2])
	assert_eq(foe.rider, 100.0, "a aura segura o disco")
	_done()


## O caminho online: foto da moto → servidor abre → aviso de batida → o cliente acerta a reserva.
func test_online_path() -> void:
	var track := RingTrack.new()
	var rules := JoustRules.new()
	var run := PvpRun.new()
	run.weapons.assign([WeaponCatalog.SHIELD])
	var bike := ServerBike.new()
	bike.setup(track, BikeStats.new(), rules, run, [40.0, 0.0, 1])
	for i in 60:
		var p := BikeSample.new()
		p.t = 0.02 * (i + 1)
		p.s = 40.0
		p.weapon = WeaponCatalog.SHIELD
		p.attack = i > 5
		var back := BikeSample.read(p.write())
		assert_eq(back.weapon, WeaponCatalog.SHIELD)
		assert_true(bike.receive(back, p.t), "foto %d aceita" % i)
		bike.advance(p.t, 0.02)
	assert_true(bike.guard.open and bike.guard.reserve < 0.65, "o servidor abriu e está gastando (%.2f)" % bike.guard.reserve)
	var last := BikeSample.new()
	last.t = 1.22
	last.s = 40.0
	last.weapon = WeaponCatalog.SHIELD
	last.shots = [{"kind": BikeSample.Shot.SHIELD, "t": 1.21, "origin": track.to_world(40.0, 0.0) + Vector3.UP, "dir": track.tangent(40.0)}]
	bike.receive(BikeSample.read(last.write()), 1.22)
	bike.advance(1.23, 0.02)
	assert_eq(bike.ready_shots.size(), 1, "o servidor aceita o arremesso")
	assert_true(bike.guard.away)
	bike.free()
	var ref := _arena(TOP, 40.0, 2.0, 0.0, load("res://src/net/net_referee.gd"))
	var heard := []
	ref.connect("bashed", func(a: int, b: int, power: float, _p: Vector3) -> void: heard.append([a, b, power]))
	ref.call("apply_events", [["shielded", 0, 1, 0.4, [0, 0, 0]], ["bashed", 1, 0, 0.8, [0, 0, 0]], ["shield_perfect", 0, 1, [0, 0, 0]]])
	assert_almost_eq(ref.get("fighters")[0].guard.reserve, 0.4, 0.001, "vale a reserva do servidor")
	assert_eq(heard, [[1, 0, 0.8]])
	_done()
	for name: StringName in [&"bashed", &"shielded", &"shield_perfect"]:
		assert_true(PvpWire.RELAYED.has(name))
