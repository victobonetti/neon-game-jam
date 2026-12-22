extends "res://tests/test_case.gd"
## ADR-81: o relógio com câmera lenta anda sempre para a frente e volta ao normal.


func test_clock_bends_and_recovers() -> void:
	var c := SlowClock.new()
	assert_almost_eq(c.at(5.0), 5.0, 0.0001)
	c.begin(10.0)
	var last := 9.9
	var real := 9.9
	while real < 14.0:
		real += 0.01
		var now := c.at(real)
		assert_true(now > last, "nunca volta")
		assert_almost_eq((now - last) / 0.01, c.rate(real - 0.005), 0.02)
		assert_almost_eq(c.real_of(now, real + 0.1), real, 0.002)
		last = now
	assert_almost_eq(c.rate(11.0), SlowClock.SCALE, 0.0001)
	assert_true(c.active(11.0) and not c.active(9.9) and not c.active(13.0))
	assert_almost_eq(c.at(20.0) - c.at(15.0), 5.0, 0.0001)
	c.begin(30.0)
	assert_almost_eq(c.at(29.0) - c.at(20.0), 9.0, 0.0001, "o uso novo não muda o passado")
