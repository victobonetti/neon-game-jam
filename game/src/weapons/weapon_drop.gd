class_name WeaponDrop
extends Node3D
## Arma que escapa da mão de quem é arrancado da moto (ADR-86): voa girando, quica e fica deitada
## na pista até sumir.

const GRAVITY := 14.0
const LIFETIME := 6.0

var velocity := Vector3.ZERO
var spin := Vector3.ZERO  ## rad/s no mundo
var floor_y := 0.0  ## altura do chão, medida ao longo de `up`
var up := Vector3.UP  ## na fita torcida (ADR-103) o chão pode ser parede ou teto
var _life := LIFETIME


## Solta `node` (mantendo a pose no mundo) em `world`.
static func let_go(node: Node3D, world: Node, push: Vector3, p_spin: Vector3, p_floor: float, p_up: Vector3 = Vector3.UP) -> WeaponDrop:
	var drop := WeaponDrop.new()
	drop.velocity = push
	drop.spin = p_spin
	drop.floor_y = p_floor
	drop.up = p_up
	world.add_child(drop)
	drop.global_transform = node.global_transform.orthonormalized()
	node.get_parent().remove_child(node)
	drop.add_child(node)
	node.transform = Transform3D.IDENTITY
	return drop


func _process(delta: float) -> void:
	velocity -= up * GRAVITY * delta
	position += velocity * delta
	if spin.length() > 0.001:
		basis = (Basis(spin.normalized(), spin.length() * delta) * basis).orthonormalized()
	var high := position.dot(up) - floor_y
	var fall := velocity.dot(up)
	if high < 0.0 and fall < 0.0:
		position -= up * high
		high = 0.0
		velocity = (velocity - up * fall) * 0.7 + up * (-fall * 0.35 if fall < -1.5 else 0.0)
		spin *= 0.6
	if high <= 0.02:
		# Deita: o eixo comprido (−Z) fica paralelo ao chão.
		var ahead := -basis.z
		ahead -= up * ahead.dot(up)
		if ahead.length() > 0.05:
			basis = Basis(basis.get_rotation_quaternion().slerp(Basis.looking_at(ahead.normalized(), up).get_rotation_quaternion(), 1.0 - exp(-8.0 * delta)))
	_life -= delta
	if _life <= 0.0:
		queue_free()
