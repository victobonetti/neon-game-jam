class_name WeaponDrop
extends Node3D
## Arma que escapa da mão de quem é arrancado da moto (ADR-86): voa girando, quica e fica deitada
## na pista até sumir.

const GRAVITY := 14.0
const LIFETIME := 6.0

var velocity := Vector3.ZERO
var spin := Vector3.ZERO  ## rad/s no mundo
var floor_y := 0.0
var _life := LIFETIME


## Solta `node` (mantendo a pose no mundo) em `world`.
static func let_go(node: Node3D, world: Node, push: Vector3, p_spin: Vector3, p_floor: float) -> WeaponDrop:
	var drop := WeaponDrop.new()
	drop.velocity = push
	drop.spin = p_spin
	drop.floor_y = p_floor
	world.add_child(drop)
	drop.global_transform = node.global_transform.orthonormalized()
	node.get_parent().remove_child(node)
	drop.add_child(node)
	node.transform = Transform3D.IDENTITY
	return drop


func _process(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	position += velocity * delta
	if spin.length() > 0.001:
		basis = (Basis(spin.normalized(), spin.length() * delta) * basis).orthonormalized()
	if position.y < floor_y and velocity.y < 0.0:
		position.y = floor_y
		velocity = Vector3(velocity.x * 0.7, -velocity.y * 0.35 if velocity.y < -1.5 else 0.0, velocity.z * 0.7)
		spin *= 0.6
	if position.y <= floor_y + 0.02:
		# Deita: o eixo comprido (−Z) fica paralelo ao chão.
		var ahead := -basis.z
		ahead.y = 0.0
		if ahead.length() > 0.05:
			basis = Basis(basis.get_rotation_quaternion().slerp(Basis.looking_at(ahead.normalized(), Vector3.UP).get_rotation_quaternion(), 1.0 - exp(-8.0 * delta)))
	_life -= delta
	if _life <= 0.0:
		queue_free()
