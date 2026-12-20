class_name RiderTumble
extends Node3D
## Piloto arrancado da moto (ADR-35): o corpo sai voando no sentido do golpe, gira, quica no chão,
## arrasta e para deitado de costas. Física simples, sem colisores: o chão é a superfície do anel
## (plano mais parede inclinada) e o corpo fica entre o muro interno e o externo.
## Serve para o piloto rival (corpo do modelo) e para a câmera do jogador.

const GRAVITY := 15.0  ## m/s², um pouco acima do real: queda com peso
const BODY_RADIUS := 0.28  ## m do quadril ao chão quando deitado
const BOUNCE := 0.3
const GROUND_FRICTION := 3.2  ## 1/s: arrasto no chão
const SPIN_DAMPING := 3.5  ## 1/s no chão
const SETTLE_RATE := 3.0  ## 1/s: vira para deitar de costas quando já está devagar
const LIFETIME := 9.0  ## s até sumir (0 = fica)

var track: RingTrack
var velocity := Vector3.ZERO
var spin := Vector3.ZERO  ## rad/s no mundo
var lifetime := LIFETIME
var grounded := false
var bounces := 0
var _time := 0.0


## Leva `body` (mantendo a pose no mundo) para um novo RiderTumble filho de `world`.
static func throw(body: Node3D, world: Node, p_track: RingTrack, push: Vector3, p_spin: Vector3) -> RiderTumble:
	var tumble := RiderTumble.new()
	tumble.track = p_track
	tumble.velocity = push
	tumble.spin = p_spin
	world.add_child(tumble)
	var pose := body.global_transform
	tumble.global_transform = Transform3D(pose.basis.orthonormalized(), pose.origin)
	body.get_parent().remove_child(body)
	tumble.add_child(body)
	body.transform = Transform3D.IDENTITY
	if body is Camera3D:
		(body as Camera3D).make_current()
	return tumble


func _physics_process(dt: float) -> void:
	step(dt)
	_time += dt
	if lifetime > 0.0 and _time > lifetime:
		queue_free()


## Um passo de física (separado para os testes).
func step(dt: float) -> void:
	velocity.y -= GRAVITY * dt
	var p := position + velocity * dt
	var ground := ground_height(p)
	grounded = false
	if p.y <= ground + BODY_RADIUS:
		p.y = ground + BODY_RADIUS
		if velocity.y < -2.5:
			velocity.y = -velocity.y * BOUNCE
			spin *= 0.6
			bounces += 1
			if is_inside_tree():
				Sfx.play_at(get_parent(), &"thud", global_position, clampf(velocity.y * 1.2 - 10.0, -14.0, 0.0))
		else:
			velocity.y = maxf(velocity.y, 0.0)
			grounded = true
	if grounded:
		var keep := exp(-GROUND_FRICTION * dt)
		velocity.x *= keep
		velocity.z *= keep
		spin *= exp(-SPIN_DAMPING * dt)
	p = _keep_inside(p)
	position = p
	if spin.length() > 0.0001:
		basis = Basis(spin.normalized(), spin.length() * dt) * basis
	if grounded and Vector2(velocity.x, velocity.z).length() < 4.0:
		_settle(dt)
	basis = basis.orthonormalized()


## Altura do chão do anel sob um ponto do mundo.
func ground_height(p: Vector3) -> float:
	if track == null:
		return 0.0
	var x := Vector2(p.x, p.z).length() - track.radius
	return track.height(clampf(x, -track.half_width, track.half_width))


## Muros: o corpo não sai do anel; a componente radial quica.
func _keep_inside(p: Vector3) -> Vector3:
	if track == null:
		return p
	var flat := Vector2(p.x, p.z)
	var r := flat.length()
	var inner := track.radius - track.half_width + 0.3
	var outer := track.radius + track.half_width - 0.3
	if r < inner or r > outer:
		var n := flat / maxf(r, 0.001)
		var radial := Vector2(velocity.x, velocity.z).dot(n)
		if (r < inner and radial < 0.0) or (r > outer and radial > 0.0):
			velocity.x -= n.x * radial * 1.4
			velocity.z -= n.y * radial * 1.4
		flat = n * clampf(r, inner, outer)
	return Vector3(flat.x, p.y, flat.y)


## Deitado de costas: o "para cima" do corpo fica deitado ao longo do chão e o rosto olha o céu.
func _settle(dt: float) -> void:
	var head := basis.y
	head.y = 0.0
	if head.length() < 0.1:
		head = -basis.z
		head.y = 0.0
	head = head.normalized() if head.length() > 0.01 else Vector3.FORWARD
	# Rosto (−Z do corpo) para cima: z local aponta para baixo (x = y × z, mão direita).
	var lying := Basis(-head.cross(Vector3.UP).normalized(), head, -Vector3.UP)
	basis = Basis(basis.get_rotation_quaternion().slerp(lying.get_rotation_quaternion(), 1.0 - exp(-SETTLE_RATE * dt)))
