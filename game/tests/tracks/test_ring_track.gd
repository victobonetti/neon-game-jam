extends "res://tests/test_case.gd"
## ADR-16 e ADR-21: geometria do anel.


func test_length_and_wrap() -> void:
	var track := RingTrack.new(100.0)
	assert_almost_eq(track.length(), TAU * 100.0, 0.001, "comprimento")
	assert_almost_eq(track.wrap_s(track.length() + 5.0), 5.0, 0.001, "envolve para a frente")
	assert_almost_eq(track.wrap_s(-5.0), track.length() - 5.0, 0.001, "envolve para trás")


func test_world_position_follows_radius_and_bank() -> void:
	var track := RingTrack.new(100.0, 14.0, 4.0, 7.0)  # parede alta só para o teste
	var center := track.to_world(123.0, 0.0)
	assert_almost_eq(Vector2(center.x, center.z).length(), 100.0, 0.001, "raio na linha central")
	assert_almost_eq(center.y, 0.0, 0.001, "plano no centro")
	assert_almost_eq(track.height(-14.0), 0.0, 0.001, "plano no lado interno")
	assert_almost_eq(track.height(4.0), 0.0, 0.001, "início da parede")
	assert_almost_eq(track.height(14.0), 7.0, 0.001, "topo da parede")
	assert_true(track.height(10.0) > track.height(8.0), "a parede sobe para fora")


func test_outward_is_right_of_tangent_and_normal_leans_inward_on_bank() -> void:
	var track := RingTrack.new()
	for s: float in [0.0, 50.0, 300.0]:
		var right_of_tangent := track.tangent(s).cross(Vector3.UP)
		assert_almost_eq(right_of_tangent.dot(track.outward(s)), 1.0, 0.001, "lado externo à direita em s=%s" % s)
	var normal := track.surface_normal(10.0, 12.0)
	assert_true(normal.dot(track.outward(10.0)) < 0.0, "normal inclina para o centro na parede")
	assert_almost_eq(track.surface_normal(10.0, 0.0).dot(Vector3.UP), 1.0, 0.001, "normal vertical no plano")
