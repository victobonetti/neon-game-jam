class_name ImpactFx
extends RefCounted
## Efeitos de impacto (ADR-27, refeitos no ADR-85), sem texto: faíscas em risco, centelhas, lascas
## com luz, sangue, estrela de impacto, anel de choque e fumaça, em partículas de CPU (funcionam no
## renderizador de compatibilidade/web). Malhas e materiais são guardados por cor.

const SPLINTER_RED := Color(0.75, 0.15, 0.12)
const SPLINTER_WOOD := Color(0.85, 0.75, 0.55)
const SPARK := Color(1.0, 0.7, 0.3)
const CRIT_GOLD := Color(1.0, 0.85, 0.35)
const PARRY_CYAN := Color(0.35, 0.95, 1.0)
const SMOKE := Color(0.18, 0.18, 0.2, 0.75)
const BLOOD := Color(0.55, 0.02, 0.03)
const BLOOD_DARK := Color(0.3, 0.0, 0.02, 0.85)


const SPRITE := preload("res://src/fx/sprite.gdshader")
enum Look { SPARK, EMBER, RING, STAIN }

static var _meshes := {}


## Material de `sprite.gdshader`. Os de partícula são guardados; os soltos têm idade própria.
static func sprite_material(look: Look, color: Color, particle: bool = true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SPRITE
	m.set_shader_parameter("mode", look)
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("particle", particle)
	m.set_shader_parameter("billboard", look == Look.EMBER)
	m.set_shader_parameter("seed", randf())
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	return m


## Risco de faísca: dois quads cruzados ao longo de Y, a cabeça para +Y (o sentido do voo).
static func spark_mesh(width: float, length: float, color: Color) -> Mesh:
	var key := "s%.3f,%.3f,%s" % [width, length, color.to_html()]
	if not _meshes.has(key):
		var b := SurfaceTool.new()
		b.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var w := side * width
			var h := Vector3.UP * length * 0.5
			var corners := [[-w - h, Vector2(0, 1)], [w - h, Vector2(1, 1)], [w + h, Vector2(1, 0)], [-w + h, Vector2(0, 0)]]
			for i: int in [0, 1, 2, 0, 2, 3]:
				b.set_uv(corners[i][1])
				b.add_vertex(corners[i][0])
		b.set_material(sprite_material(Look.SPARK, color))
		_meshes[key] = b.commit()
	return _meshes[key]


## Centelha virada para a câmera.
static func ember_mesh(size: float, color: Color) -> Mesh:
	var key := "e%.3f,%s" % [size, color.to_html()]
	if not _meshes.has(key):
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * size
		quad.material = sprite_material(Look.EMBER, color)
		_meshes[key] = quad
	return _meshes[key]


## Lasca de verdade: um caco irregular que recebe luz. `long` = farpa de madeira.
static func shard_mesh(size: float, color: Color, long: bool = false) -> Mesh:
	var key := "c%.3f,%s,%s" % [size, color.to_html(), long]
	if not _meshes.has(key):
		var outline := PackedVector2Array([Vector2(-0.5, -0.32), Vector2(0.1, -0.5), Vector2(0.52, -0.08), Vector2(0.2, 0.44), Vector2(-0.24, 0.3)])
		if long:
			outline = PackedVector2Array([Vector2(-0.16, -0.7), Vector2(0.05, -1.1), Vector2(0.17, -0.5), Vector2(0.1, 0.5), Vector2(0.0, 1.2), Vector2(-0.1, 0.4)])
		for i in outline.size():
			outline[i] *= size
		var mesh := LowPoly.plate(outline, size * 0.32, size * 0.08)
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.45
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.22  # não some na sombra dos túneis
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, m)
		_meshes[key] = mesh
	return _meshes[key]


## Gota comprida, molhada.
static func drop_mesh(size: float, color: Color) -> Mesh:
	var key := "d%.3f,%s" % [size, color.to_html()]
	if not _meshes.has(key):
		var mesh := LowPoly.lathe(Vector3.ZERO, Vector3.UP, PackedVector2Array([Vector2(-1.7 * size, 0.0), Vector2(-0.5 * size, 0.22 * size), Vector2(0.15 * size, 0.42 * size), Vector2(0.45 * size, 0.3 * size), Vector2(0.55 * size, 0.0)]), 8)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color, 1.0)
		m.roughness = 0.12
		m.metallic_specular = 0.8
		m.emission_enabled = true
		m.emission = Color(color, 1.0)
		m.emission_energy_multiplier = 0.25
		mesh.surface_set_material(0, m)
		_meshes[key] = mesh
	return _meshes[key]


## Estrela recortada no ponto do golpe, como o clarão de impacto do mangá.
static func star(parent: Node, at: Vector3, color: Color, radius: float = 0.8, seconds: float = 0.14) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var quad := MeshInstance3D.new()
	quad.mesh = MuzzleFlash.quad(radius * 2.0)
	quad.material_override = MuzzleFlash.material(color, 13.0)
	_fade(parent, quad, at, seconds)
	quad.scale = Vector3.ONE * 0.5
	quad.create_tween().tween_property(quad, "scale", Vector3.ONE, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## Anel de choque em pincelada: no plano de `normal`, abre até `radius` e seca.
static func ring(parent: Node, at: Vector3, normal: Vector3, color: Color, radius: float, seconds: float = 0.4) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var quad := MeshInstance3D.new()
	quad.mesh = MuzzleFlash.quad(2.0)
	quad.material_override = sprite_material(Look.RING, color, false)
	_fade(parent, quad, at, seconds)
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT
	quad.basis = Basis.looking_at(normal, up).scaled(Vector3.ONE * 0.1)
	quad.create_tween().tween_property(quad, "scale", Vector3.ONE * radius, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)


## Põe o desenho no mundo e leva a idade dele de 0 a 1.
static func _fade(parent: Node, quad: MeshInstance3D, at: Vector3, seconds: float, wait: float = 0.0) -> void:
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(quad)
	quad.global_position = at
	var mat := quad.material_override as ShaderMaterial
	var tween := quad.create_tween()
	if wait > 0.0:
		tween.tween_interval(wait)
	tween.tween_method(func(k: float) -> void: mat.set_shader_parameter("age", k), 0.0, 1.0, seconds)
	tween.tween_callback(quad.queue_free)


## Estouro único no ponto `at` (mundo). Some sozinho. Sem `mesh`, solta centelhas de luz.
static func burst(parent: Node, at: Vector3, color: Color, amount: int = 24, speed: float = 6.0,
		size: float = 0.05, lifetime: float = 0.7, gravity: float = 9.8, mesh: Mesh = null) -> CPUParticles3D:
	var p := _emitter(mesh if mesh != null else ember_mesh(size * 3.2, color))
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = lifetime
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


## Faíscas em risco (ADR-39): partículas alongadas que apontam para onde voam.
static func streaks(parent: Node, at: Vector3, color: Color, amount: int = 30, speed: float = 12.0, lifetime: float = 0.4) -> CPUParticles3D:
	var p := burst(parent, at, color, amount, speed, 0.02, lifetime, 6.0, spark_mesh(0.022, 0.03 * speed, color))
	p.particle_flag_align_y = true
	p.angular_velocity_min = 0.0
	p.angular_velocity_max = 0.0
	return p


## Clarão de luz curto no ponto do impacto (ADR-39).
static func light_flash(parent: Node, at: Vector3, color: Color, energy: float = 4.0, light_range: float = 6.0, seconds: float = 0.15) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	parent.add_child(light)
	light.global_position = at
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, seconds)
	tween.tween_callback(light.queue_free)


## Sangue (ADR-39): jato no sentido do golpe e gotas que caem; poças no chão que somem.
static func blood(parent: Node, at: Vector3, direction: Vector3, strength: float, ground_y: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var amount := int(lerpf(10.0, 40.0, clampf(strength, 0.0, 1.0)))
	var p := burst(parent, at, BLOOD, amount, lerpf(3.0, 7.0, strength), 0.045, 0.9, 14.0, drop_mesh(0.06, BLOOD))
	p.particle_flag_align_y = true
	p.angular_velocity_min = 0.0
	p.angular_velocity_max = 0.0
	p.direction = (direction.normalized() + Vector3.UP * 0.4).normalized()
	p.spread = 35.0
	var mist := burst(parent, at, BLOOD_DARK, amount / 3, 2.2, 0.07, 0.5, 5.0, puff_mesh(0.34))
	mist.color = Color(BLOOD, 0.55)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in int(lerpf(1.0, 4.0, strength)):
		var drop := at + direction.normalized() * rng.randf_range(0.4, 2.2) + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))
		blood_pool(parent, Vector3(drop.x, ground_y + 0.02, drop.z), rng.randf_range(0.18, 0.45) * (0.6 + strength))


## Poça de sangue chapada no chão, que esmaece em alguns segundos.
static func blood_pool(parent: Node, at: Vector3, radius: float, seconds: float = 8.0) -> void:
	stain(parent, at, BLOOD_DARK, radius, seconds)


## Mancha deitada no chão (sangue, fuligem) que dura `seconds` e esmaece no fim.
static func stain(parent: Node, at: Vector3, color: Color, radius: float, seconds: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var quad := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE * radius * 3.2
	quad.mesh = mesh
	quad.material_override = sprite_material(Look.STAIN, color, false)
	_fade(parent, quad, at, seconds * 0.4, seconds * 0.6)
	quad.rotate_y(randf() * TAU)


## Baforada para partículas de CPU: a cor vem da partícula.
static func puff_mesh(size: float, is_fire: bool = false) -> Mesh:
	var key := "p%.3f,%s" % [size, is_fire]
	if not _meshes.has(key):
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * size
		quad.material = PuffCloud.material(is_fire)
		_meshes[key] = quad
	return _meshes[key]


## Lança que estoura: lascas nas cores da equipe e da madeira, mais faíscas.
static func splinters(parent: Node, at: Vector3, team: Color) -> void:
	var chips := [burst(parent, at, team, 14, 7.0, 0.07, 1.0, 9.8, shard_mesh(0.085, team)),
			burst(parent, at, SPLINTER_WOOD, 16, 6.5, 0.05, 1.1, 9.8, shard_mesh(0.07, SPLINTER_WOOD, true))]
	burst(parent, at, SPARK, 16, 9.0, 0.02, 0.35, 2.0)
	for shards: CPUParticles3D in chips:
		shards.particle_flag_rotate_y = true
	var dust := burst(parent, at, SPLINTER_WOOD, 8, 1.8, 0.1, 0.6, -0.5, puff_mesh(0.6))
	dust.color = Color(0.86, 0.8, 0.7, 0.45)


## Fumaça contínua (moto danificada). Ligue com `emitting`.
static func smoke(parent: Node3D, local_position: Vector3) -> CPUParticles3D:
	var p := _emitter(puff_mesh(0.62))
	p.color = SMOKE
	p.amount = 22
	p.lifetime = 1.4
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, 0.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.8
	p.scale_amount_curve = _grow()
	p.emitting = false
	p.position = local_position
	parent.add_child(p)
	return p


## Faíscas contínuas (moto muito danificada).
static func sparks(parent: Node3D, local_position: Vector3) -> CPUParticles3D:
	var p := _emitter(spark_mesh(0.014, 0.12, SPARK))
	p.particle_flag_align_y = true
	p.amount = 18
	p.lifetime = 0.35
	p.local_coords = false
	p.direction = Vector3(0, 0.6, 1)
	p.spread = 45.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -9.8, 0)
	p.emitting = false
	p.position = local_position
	parent.add_child(p)
	return p


## Fumaça que cresce enquanto sobe.
static func _grow() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.35))
	c.add_point(Vector2(1.0, 1.0))
	return c


static func _emitter(mesh: Mesh) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.angle_max = 360.0  # vira o sorteio de cada partícula nos shaders
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
