extends "res://tests/test_case.gd"
## ADR-100: a trilha de fogo é contínua e não deixa peças para trás.

const DT := 1.0 / 60.0


func _wall() -> FireWall:
	var wall := FireWall.new()
	wall._ready()
	return wall


## Uma reta a `speed` m/s por `seconds`; a cada passo a trilha é desenhada.
func _ride(trails: FireTrails, wall: FireWall, speed: float, seconds: float, every: int = 1) -> float:
	var clock := 0.0
	var step := 0
	while clock < seconds:
		trails.lay(0, Vector3(0, 0, -speed * clock), speed, clock, 0.0, 0.0, true)
		step += 1
		if step % every == 0:
			wall.update(trails, clock)
		clock += DT
	wall.update(trails, clock)
	return clock


func test_trail_has_no_gaps_at_any_speed() -> void:
	for speed: float in [6.0, 30.0, 58.0, 75.0]:
		var trails := FireTrails.new(JoustRules.new())
		var wall := _wall()
		_ride(trails, wall, speed, 2.0, 1 if speed < 50.0 else 5)  # rápido e com poucos quadros: várias por quadro
		var at: Array[float] = []
		for i in FireWall.MAX_TONGUES:
			var p := wall._tongues.get_instance_transform(i).origin
			if p.y > -100.0:
				at.append(p.z)
		at.sort()
		for i in range(1, at.size()):
			assert_true(at[i] - at[i - 1] < FireWall.WIDTH * 0.4, "%.0f m/s: buraco de %.2f m" % [speed, at[i] - at[i - 1]])
		wall.free()


## Soltar o comando quebra o rastro: os dois pedaços não se ligam.
func test_release_starts_a_new_trail() -> void:
	var trails := FireTrails.new(JoustRules.new())
	trails.lay(0, Vector3.ZERO, 20.0, 0.0, 0.0, 0.0, true)
	trails.release(0)
	assert_true(trails.last_of(0) == null)
	trails.lay(0, Vector3(30, 0, 0), 20.0, 1.0, 0.0, 0.0, true)
	assert_true(not trails.flames[1].linked)


func test_pieces_are_given_back() -> void:
	var trails := FireTrails.new(JoustRules.new())
	var wall := _wall()
	var clock := _ride(trails, wall, 50.0, 3.0)
	assert_true(wall.pieces() > 100, "%d labaredas" % wall.pieces())
	clock += trails.rules.fire_life + FireWall.SWEEP
	trails.step(clock)
	wall.update(trails, clock)
	assert_eq(wall.pieces(), 0, "apagou tudo")
	wall.free()


## A largura que se vê é a que queima.
func test_what_is_seen_is_what_burns() -> void:
	assert_almost_eq(FireWall.WIDTH, JoustRules.new().fire_radius * 2.0, 0.01)
