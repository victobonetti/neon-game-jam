extends Node3D
## O mundo do tutorial (ADR-114): um simulador. Só o que a lição precisa: a pista em grade, as muretas acesas,
## blocos ao longe para dar noção de velocidade e um sol vermelho. Quatro desenhos, sem textura.

const FLOOR := preload("res://src/tracks/treino_floor.gdshader")
const SEGMENTS := 180
const COLUMNS := [-14.0, -9.0, -4.0, 0.0, 4.0, 6.0, 8.0, 10.0, 12.0, 14.0]
const WALL := 1.1
const BLOCKS := 90
const CREAM := Color(0.93, 0.87, 0.8)
const RED := Color(0.95, 0.12, 0.18)

var track: RingTrack


func build(p_track: RingTrack) -> void:
	for step in build_steps(p_track):
		step.call()


func build_steps(p_track: RingTrack) -> Array[Callable]:
	track = p_track
	return [_build_floor, _build_walls, _build_blocks] as Array[Callable]


static func make_environment(parent: Node) -> void:
	var sky := Sky.new()
	sky.sky_material = SceneLook.sky({"top": Color(0.05, 0.035, 0.1), "middle": Color(0.22, 0.1, 0.24), "horizon": Color(0.62, 0.2, 0.24),
			"ground": Color(0.05, 0.04, 0.08), "disc": Color(1.0, 0.16, 0.14), "disc_dir": Vector3(0.2, 0.2, -0.95), "disc_size": 0.34, "halo": 0.35,
			"cloud": Color(0.1, 0.05, 0.12), "clouds": 0.0, "city": Color(0.1, 0.05, 0.1), "city_height": 0.0})
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.66, 0.8)
	env.ambient_light_energy = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.34, 0.14, 0.2)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	for spec: Array in [[Vector3(-70, -20, 0), Color(1.0, 0.92, 0.84), 1.1], [Vector3(-12, 165, 0), Color(1.0, 0.35, 0.3), 0.6]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = spec[0]
		sun.light_color = spec[1]
		sun.light_energy = spec[2]
		parent.add_child(sun)


## Malha em faixas ao longo da pista. `at(s, k)` devolve [ponto, uv, cor] da coluna `k`.
func _strip(columns: int, at: Callable, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS + 1:
		var s := track.length() * i / SEGMENTS
		for k in columns:
			var v: Array = at.call(s, k)
			st.set_uv(v[1])
			st.set_color(v[2])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	for i in SEGMENTS:
		for k in columns - 1:
			var a := i * columns + k
			var b := a + columns
			for j: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(j)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _build_floor() -> void:
	var m := ShaderMaterial.new()
	m.shader = FLOOR
	m.set_shader_parameter("half_width", track.half_width)
	_strip(COLUMNS.size(), func(s: float, k: int) -> Array:
		var x: float = COLUMNS[k]
		return [track.to_world(s, x), Vector2(s, x), Color.WHITE], m)


func _build_walls() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		var x := side * track.half_width
		_strip(4, func(s: float, k: int) -> Array:
			var y: float = [0.0, WALL * 0.86, WALL * 0.86, WALL][k]
			var c: Color = RED.darkened([0.92, 0.6, 0.0, 0.0][k])
			return [track.to_world(s, x) + Vector3.UP * y, Vector2.ZERO, c], m)


func _build_blocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 114
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = BLOCKS
	for i in BLOCKS:
		var a := TAU * i / BLOCKS
		var out := i % 3 != 0
		var r := track.radius + (rng.randf_range(24.0, 90.0) if out else -rng.randf_range(24.0, 60.0))
		var h := rng.randf_range(6.0, 34.0) if out else rng.randf_range(2.0, 9.0)
		var w := rng.randf_range(4.0, 10.0)
		var at := Vector3(cos(a) * r, h * 0.5 - 0.5, sin(a) * r)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a).scaled_local(Vector3(w, h, w)), at))
		mm.set_instance_color(i, RED if i % 15 == 4 else (CREAM.darkened(0.45) if i % 11 == 5 else Color(0.2, 0.15, 0.27)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	add_child(node)
