class_name FlashTrail
extends MeshInstance3D
## O rastro da granada no ar (ADR-159): uma fita que olha para a câmera, com os últimos pontos por onde ela passou.

const LAST := 0.2  ## s de rastro
const POINTS := 14
const WIDE := 0.2  ## m, na ponta
const GLOW := 0.95  ## m do clarão em volta dela

var _spots: Array[Vector3] = []
var _ages: Array[float] = []
var _ribbon := ImmediateMesh.new()
var _mat := ShaderMaterial.new()
var _ball := ShaderMaterial.new()


func _init() -> void:
	mesh = _ribbon
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 200.0
	_mat.shader = preload("res://src/fx/flash_trail.gdshader")
	_ball.shader = _mat.shader
	_ball.set_shader_parameter("ball", true)
	# Um pedaço qualquer, para o aquecimento desenhar o shader antes do primeiro arremesso.
	draw([Vector3.ZERO, Vector3.FORWARD * 0.2], Vector3(0, 2, 0))


func clear() -> void:
	_spots.clear()
	_ages.clear()


func step(at: Vector3, tint: Color, eye: Vector3, delta: float) -> void:
	for i in _ages.size():
		_ages[i] += delta
	while _ages.size() > 1 and (_ages.back() > LAST or _ages.size() >= POINTS):
		_ages.pop_back()
		_spots.pop_back()
	_spots.push_front(at)
	_ages.push_front(0.0)
	_mat.set_shader_parameter("tint", tint)
	_ball.set_shader_parameter("tint", tint)
	draw(_spots, eye)


func draw(spots: Array, eye: Vector3) -> void:
	_ribbon.clear_surfaces()
	if spots.is_empty():
		return
	if spots.size() > 1:
		_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
		for i in spots.size():
			var here: Vector3 = spots[i]
			var way: Vector3 = (spots[maxi(i - 1, 0)] as Vector3) - (spots[mini(i + 1, spots.size() - 1)] as Vector3)
			var side := way.cross(eye - here)
			side = side.normalized() if side.length_squared() > 1e-8 else Vector3.UP
			var back := float(i) / (spots.size() - 1)
			# De longe ela afina menos: a 60 m ainda se vê para onde foi.
			var wide := WIDE * (1.0 - 0.7 * back) * (1.0 + here.distance_to(eye) * 0.05)
			for way_out: float in [0.0, 1.0]:
				_ribbon.surface_set_uv(Vector2(back, way_out))
				_ribbon.surface_add_vertex(here + side * wide * (way_out * 2.0 - 1.0))
		_ribbon.surface_end()
	var head: Vector3 = spots[0]
	var ahead := (head - eye).normalized()
	head -= ahead * minf(0.3, head.distance_to(eye) * 0.5)  # na frente dela: a luz a cobre em vez de ficar atrás
	var right := ahead.cross(Vector3.UP).normalized() * GLOW * (1.0 + head.distance_to(eye) * 0.02)
	var up := right.cross(ahead)
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _ball)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		_ribbon.surface_set_uv(c)
		_ribbon.surface_add_vertex(head + right * (c.x * 2.0 - 1.0) + up * (c.y * 2.0 - 1.0))
	_ribbon.surface_end()
