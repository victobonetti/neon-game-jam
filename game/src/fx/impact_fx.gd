class_name ImpactFx
extends RefCounted
## Efeitos de impacto (ADR-27), sem texto: lascas, faíscas e fumaça em partículas de CPU
## (funcionam no renderizador de compatibilidade/web). Cubinhos sem luz, no espírito PS1.

const SPLINTER_RED := Color(0.75, 0.15, 0.12)
const SPLINTER_WOOD := Color(0.85, 0.75, 0.55)
const SPARK := Color(1.0, 0.7, 0.3)
const CRIT_GOLD := Color(1.0, 0.85, 0.35)
const PARRY_CYAN := Color(0.35, 0.95, 1.0)
const SMOKE := Color(0.18, 0.18, 0.2, 0.75)
const BLOOD := Color(0.55, 0.02, 0.03)
const BLOOD_DARK := Color(0.3, 0.0, 0.02, 0.85)


## Estouro único no ponto `at` (mundo). Some sozinho.
static func burst(parent: Node, at: Vector3, color: Color, amount: int = 24, speed: float = 6.0,
		size: float = 0.05, lifetime: float = 0.7, gravity: float = 9.8) -> CPUParticles3D:
	var p := _emitter(color, size)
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
	var p := burst(parent, at, color, amount, speed, 0.02, lifetime, 6.0)
	(p.mesh as BoxMesh).size = Vector3(0.018, 0.16, 0.018)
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
	var p := burst(parent, at, BLOOD, amount, lerpf(3.0, 7.0, strength), 0.045, 0.9, 14.0)
	p.direction = (direction.normalized() + Vector3.UP * 0.4).normalized()
	p.spread = 35.0
	burst(parent, at, BLOOD_DARK, amount / 2, 2.5, 0.07, 0.7, 12.0)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in int(lerpf(1.0, 4.0, strength)):
		var drop := at + direction.normalized() * rng.randf_range(0.4, 2.2) + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))
		blood_pool(parent, Vector3(drop.x, ground_y + 0.02, drop.z), rng.randf_range(0.18, 0.45) * (0.6 + strength))


## Poça de sangue chapada no chão, que esmaece em alguns segundos.
static func blood_pool(parent: Node, at: Vector3, radius: float, seconds: float = 8.0) -> void:
	var quad := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(radius * 2.0, radius * 1.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = BLOOD_DARK
	mesh.material = mat
	quad.mesh = mesh
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(quad)
	quad.global_position = at
	quad.rotate_y(randf() * TAU)
	var tween := quad.create_tween()
	tween.tween_interval(seconds * 0.6)
	tween.tween_property(mat, "albedo_color:a", 0.0, seconds * 0.4)
	tween.tween_callback(quad.queue_free)


## Lança que estoura: lascas nas cores da equipe e da madeira, mais faíscas.
static func splinters(parent: Node, at: Vector3, team: Color) -> void:
	burst(parent, at, team, 18, 7.0, 0.07, 1.0)
	burst(parent, at, SPLINTER_WOOD, 14, 6.0, 0.05, 1.0)
	burst(parent, at, SPARK, 16, 9.0, 0.025, 0.35, 2.0)


## Fumaça contínua (moto danificada). Ligue com `emitting`.
static func smoke(parent: Node3D, local_position: Vector3) -> CPUParticles3D:
	var p := _emitter(SMOKE, 0.22)
	p.amount = 18
	p.lifetime = 1.4
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, 0.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.8
	p.emitting = false
	p.position = local_position
	parent.add_child(p)
	return p


## Faíscas contínuas (moto muito danificada).
static func sparks(parent: Node3D, local_position: Vector3) -> CPUParticles3D:
	var p := _emitter(SPARK, 0.02)
	p.amount = 14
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


static func _emitter(color: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
