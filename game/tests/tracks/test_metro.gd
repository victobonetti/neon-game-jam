extends "res://tests/test_case.gd"
## ADR-164: LINHA ZERO. As paredes seguram motos, tiros e explosões; os túneis ligam os lados; o trem tem hora.

const Referee := preload("res://src/joust/joust_referee.gd")
const RivalBike := preload("res://src/vehicle/rival_bike.gd")
const Arena := preload("res://src/tracks/metro_arena.gd")
const STATS: BikeStats = preload("res://src/vehicle/bike_stats_default.tres")

var t := MetroTrack.new()


func _sim(s: float = 0.0, x: float = 0.0, way: int = 1) -> BikeSim:
	var sim := BikeSim.new(STATS, t)
	sim.s = s
	sim.x = x
	sim.direction = way
	return sim


func test_measures_are_the_ones_agreed() -> void:
	assert_almost_eq(t.length(), 350.0, 10.0)
	assert_eq(t.half_width * 2.0, 12.0)
	assert_eq(MetroField.HALF * 2.0, 8.0)
	for s: float in [0.0, t.length() * 0.42, t.length() / 3.0, t.length() * 2.0 / 3.0, t.length() * 0.25, t.length() * 0.5, t.length() * 0.75]:
		assert_true(t.field.guarded(s), "largada em %d longe das bocas" % int(s))
	for k in MetroField.TUNNELS:
		assert_false(t.field.guarded((t.field as MetroField).mouth_s(k)), "boca %d aberta" % k)


func test_the_rock_is_solid_and_the_tunnels_are_not() -> void:
	var w := MetroField.way(0)
	assert_false(t.blocks(w * 55.0 + Vector3.UP, w * 20.0 + Vector3.UP), "pelo túnel se vê")
	assert_true(t.blocks(Vector3(55, 1, 0), Vector3(-55, 1, 0)), "pela rocha não")
	assert_true(t.blocks(Vector3(55, 1, 0), Vector3(55, 9, 0)), "nem pelo teto")
	assert_true(t.blocks(Vector3(55, 1, 0), Vector3(66, 1, 0)), "nem para fora")
	var far := 0.0
	for i in 200:
		var s := t.length() * i / 200.0
		for x: float in [-5.0, 0.0, 5.0]:
			for d in range(5, 170, 5):
				if t.blocks(t.to_world(0.0, 5.0) + Vector3.UP * 1.5, t.to_world(s, x) + Vector3.UP * 1.5):
					break
				far = maxf(far, t.to_world(0.0, 5.0).distance_to(t.to_world(s, x)))
				break
	assert_true(far < 80.0, "do corredor se vê até %.0f m" % far)


## Guidão ao acaso, por muito tempo: a moto nunca entra na parede.
func test_the_bike_never_leaves_the_open_space() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var visits := {}
	for n in 6:
		var sim := _sim(rng.randf() * t.length(), 0.0, 1 if n % 2 == 0 else -1)
		var want := BikeIntent.new()
		for i in 3600:
			if i % 40 == 0:
				want = BikeIntent.new(rng.randf(), 1.0 if rng.randf() < 0.25 else 0.0, rng.randf_range(-1.0, 1.0))
			if i % 700 == 350:
				sim.blast(Vector3(rng.randf_range(-14, 14), 9.0, rng.randf_range(-14, 14)))
			sim.step(want, 1.0 / 60.0)
			var p := sim.world_position()
			visits[sim.mode] = true
			if not t.is_free(Vector3(p.x, clampf(p.y, 0.0, 5.0), p.z)) or p.y > MetroTrack.CEILING or p.y < -0.05:
				assert_true(false, "fora em %s (modo %d)" % [p, sim.mode])
				return
	assert_true(visits.has(BikeSim.Mode.FIELD) and visits.has(BikeSim.Mode.AIR) and not visits.has(BikeSim.Mode.FALLEN), "túnel, ar e nenhuma queda")


## De moto, por dentro: entra por uma boca e sai pela oposta.
func test_a_bike_crosses_the_station() -> void:
	var f := t.field as MetroField
	var sim := _sim(f.mouth_s(0), -t.half_width + 0.7)
	sim.heading = -PI * 0.5 + 0.02
	sim.speed = 14.0
	for i in 600:
		sim.step(BikeIntent.new(0.4), 1.0 / 60.0)
		if i > 60 and sim.mode == BikeSim.Mode.TRACK:
			break
	assert_eq(sim.mode, BikeSim.Mode.TRACK, "saiu do outro lado")
	assert_true(absf(wrapf(sim.s - f.mouth_s(2), -t.length() * 0.5, t.length() * 0.5)) < 14.0, "na boca oposta")




func _arena(spots: Array[Vector3]) -> Node:
	var rules := JoustRules.new()
	var ref: Node = Referee.new()
	ref.set("rules", rules)
	for p in spots:
		var bike: Node3D = RivalBike.new()
		bike.call("setup", t, BikeStats.new(), null, rules, 0.0, 0.0, 1)
		ref.call("add_fighter", bike, Color.RED)
		ref.add_child(bike)
		var sim: BikeSim = bike.get("sim")
		sim.mode = BikeSim.Mode.FIELD
		sim.field_pos = p
	return ref


## O trem derruba quem está no trilho, uma vez só; tira um quarto do chefe; o Fantasma atravessa; quem bateu por
## último leva o abate.
func test_train_runs_people_over() -> void:
	var train := MetroTrain.make(3)
	var w := train.way(0)
	var side := w.rotated(Vector3.UP, PI * 0.5)
	var ref := _arena([-w * 8.0, side * 9.0, w * 2.0, w * 8.0])
	ref.set("train", train)
	var f: Array = ref.get("fighters")
	f[2].is_boss = true
	f[3].ghost_until = 1e6
	f[0].last_hit_by = 1
	var hits: Array[int] = []
	ref.connect("run_over", func(i: int, _p: Vector3) -> void: hits.append(i))
	ref.set("clock", train.leaves_at(0) - 1.0)
	ref.call("_step_train")
	assert_eq(hits, [] as Array[int], "no aviso ninguém cai")
	for i in 40:
		ref.set("clock", train.eta(-w * 8.0, 0, train.leaves_at(0)) + train.leaves_at(0) + i * 0.02)
		ref.call("_step_train")
	assert_eq(hits, [0, 2] as Array[int], "pegou o rival e o chefe, uma vez cada")
	assert_eq(f[0].rider, 0.0)
	assert_almost_eq(f[2].rider, f[2].max_rider * 0.75, 0.01)
	assert_eq(f[1].rider, f[1].max_rider, "fora do trilho não leva nada")
	assert_eq(f[3].rider, f[3].max_rider, "o Fantasma atravessa")
	assert_eq(f[0].last_hit_by, 1, "o abate é de quem empurrou")
	ref.free()


func test_hunt_has_no_metro() -> void:
	assert_true(PvpRules.all_maps().has("metro"))
	assert_false(CampaignRun.MAP_ORDER.has(&"metro"), "o roguelike ainda não passa por aqui")


func test_train_timetable() -> void:
	for seed_value in 12:
		var train := MetroTrain.make(seed_value * 7717)
		assert_true(train.leaves_at(0) >= 12.0)
		assert_eq(train.pass_at(train.leaves_at(0) - MetroTrain.WARN - 0.1), -1)
		for k in 6:
			var at := train.leaves_at(k)
			assert_true(train.leaves_at(k + 1) - at > 20.0 and train.leaves_at(k + 1) - at < 30.0, "a cada ~25 s")
			assert_eq(train.pass_at(at - MetroTrain.WARN + 0.05), k, "avisa 4 s antes")
			assert_false(train.moving(at - 0.05))
			assert_true(train.moving(at + 0.05))
			assert_eq(train.pass_at(at + MetroTrain.crossing() + 0.05), -1, "linha livre depois")
			var w := train.way(k)
			for end: float in [-1.0, 1.0]:
				var p := w * 55.0 * end
				var when := train.eta(p, k, at) + at
				assert_false(train.hits(p, when - 0.1))
				assert_true(train.hits(p, when + 0.1), "fura o círculo dos dois lados")
			assert_false(train.hits(w.rotated(Vector3.UP, PI * 0.5) * 12.0, at + 1.5), "fora do trilho, na estação, se salva")
	var seen := {}
	for k in 40:
		seen[MetroTrain.make(99).way(k).snappedf(0.1)] = true
	assert_eq(seen.size(), 4, "os dois túneis, nos dois sentidos")


func test_nothing_crosses_the_way() -> void:
	var arena := Arena.new()
	arena.build(t)
	var hits := {}
	var f := t.field as MetroField
	for node: Node in arena.get_children():
		var part := node as MeshInstance3D
		if part == null or String(part.name).contains("Halo") or part.mesh.get_surface_count() == 0:
			continue
		var shape := part.mesh.generate_triangle_mesh()
		for y: float in [0.4, 1.2, 2.2, 3.4]:
			for i in 173:
				var s := i * 2.0
				var from := -5.45 if f.guarded(s) else -6.3
				var hit := shape.intersect_segment(t.to_world(s, from) + Vector3.UP * y, t.to_world(s, 5.45) + Vector3.UP * y)
				if not hit.is_empty():
					hits["%s em s %d" % [part.name, int(s)]] = (hit.position as Vector3).round()
			for k in MetroField.TUNNELS:
				for i in 16:
					var r := 17.0 + i * 2.0
					var half := f.half_at(r) - 0.6
					var w := MetroField.way(k)
					var v := Vector3(-w.z, 0, w.x)
					var c := w * r + Vector3.UP * y
					var hit := shape.intersect_segment(c - v * half, c + v * half)
					if not hit.is_empty():
						hits["%s no túnel %d a %d m" % [part.name, k, int(r)]] = (hit.position as Vector3).round()
	assert_eq(hits.size(), 0, "caminho livre: %s" % [hits])
	arena.free()
