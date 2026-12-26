extends "res://tests/test_case.gd"
## ADR-166: pistas de traçado livre. Ida e volta das coordenadas, curva mais curta por dentro, menus.


func test_project_undoes_to_world() -> void:
	for t: RingTrack in [MetroTrack.new(), BrejoTrack.new()]:
		var worst := 0.0
		for i in 300:
			var s := t.length() * i / 300.0
			for x: float in [-t.half_width, 0.0, t.half_width]:
				var q := t.project(t.flat_to_world(s, x))
				worst = maxf(worst, absf(wrapf(q.x - s, -20.0, 20.0)) + absf(q.y - x))
		assert_true(worst < 0.03, "erro de %.3f m" % worst)


## Por dentro da curva a mesma velocidade anda mais `s`: no mundo, os metros são os do velocímetro.
func test_speed_is_the_same_on_both_sides_of_a_bend() -> void:
	var t := BrejoTrack.new()
	var at := 0
	while absf(t.bends[at]) < 0.02 or absf(t.bends[at + 20]) < 0.02:
		at += 1
	for x: float in [-9.0, 0.0, 9.0]:
		var sim := BikeSim.new(BikeStats.new(), t)
		sim.s = at + 8.0
		sim.x = x
		sim.speed = 20.0
		var from := sim.world_position()
		sim.step(BikeIntent.new(), 0.05)
		assert_almost_eq(sim.world_position().distance_to(from), 1.0, 0.06, "x = %.0f" % x)


func test_tiles_draw_the_ways_inside() -> void:
	assert_eq(MapTile.paths("metro").size(), 9)
	assert_eq(MapTile.paths("brejo").size(), 1)
	assert_eq(MapTile.paths("anel").size(), 0)
