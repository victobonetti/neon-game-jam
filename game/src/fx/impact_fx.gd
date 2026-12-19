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
