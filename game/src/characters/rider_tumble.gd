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
var _s := -1.0  ## onde o corpo está na fita torcida; −1 = ainda não se sabe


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
	if track != null and track.twisted:
		_step_twisted(dt)
		return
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


## O tombo na fita torcida (ADR-103): cai para o asfalto, esteja ele na parede ou no teto.
func _step_twisted(dt: float) -> void:
	if _s < 0.0:
		_s = track.project(position).x
	var up := track.up_at(_s)
	velocity -= up * GRAVITY * dt
	var p := position + velocity * dt
	var at := track.project(p, _s)
	_s = at.x
	up = track.up_at(_s)
	var side := track.outward(_s)
	var limit := track.half_width - 0.3
	if absf(at.y) > limit:
		var lateral := velocity.dot(side)
		if lateral * at.y > 0.0:
			velocity -= side * lateral * 1.4
		p += side * (clampf(at.y, -limit, limit) - at.y)
	var high := (p - track.to_world(_s, 0.0)).dot(up)
	var fall := velocity.dot(up)
	grounded = false
	if high <= BODY_RADIUS:
		p += up * (BODY_RADIUS - high)
		if fall < -2.5:
			velocity -= up * fall * (1.0 + BOUNCE)
			spin *= 0.6
			bounces += 1
			if is_inside_tree():
				Sfx.play_at(get_parent(), &"thud", global_position, clampf(-fall * BOUNCE * 1.2 - 10.0, -14.0, 0.0))
		else:
			velocity -= up * minf(fall, 0.0)
			grounded = true
	if grounded:
		velocity *= exp(-GROUND_FRICTION * dt)
		spin *= exp(-SPIN_DAMPING * dt)
	position = p
	if spin.length() > 0.0001:
		basis = Basis(spin.normalized(), spin.length() * dt) * basis
	if grounded and velocity.length() < 4.0:
		var head := basis.y - up * basis.y.dot(up)
		if head.length() < 0.1:
			head = -basis.z + up * basis.z.dot(up)
		head = head.normalized() if head.length() > 0.01 else track.tangent(_s)
		var lying := Basis(-head.cross(up).normalized(), head, -up)
		basis = Basis(basis.get_rotation_quaternion().slerp(lying.get_rotation_quaternion(), 1.0 - exp(-SETTLE_RATE * dt)))
	basis = basis.orthonormalized()


## "Para cima" do chão onde o corpo está.
func ground_up() -> Vector3:
	return track.up_at(maxf(_s, 0.0)) if track != null and track.twisted else Vector3.UP


## Altura de um ponto do mundo sobre o chão da pista.
func above(p: Vector3) -> float:
	if track != null and track.twisted:
		var s := track.project(p, _s).x if _s >= 0.0 else track.project(p).x
		return (p - track.to_world(s, 0.0)).dot(track.up_at(s))
	return p.y - ground_height(p)


## O ponto, erguido até `margin` m do chão se estiver abaixo disso.
func lifted(p: Vector3, margin: float) -> Vector3:
	return p + ground_up() * maxf(0.0, margin - above(p))


## Altura do chão da pista sob um ponto do mundo.
func ground_height(p: Vector3) -> float:
	if track == null:
		return 0.0
	var at := track.project(p)
	return track.ground_at(at.x, at.y)


## Muros: o corpo não sai da pista; a componente lateral quica.
func _keep_inside(p: Vector3) -> Vector3:
	if track == null:
		return p
	if track.walled:  # corredor, túneis e teto (ADR-164)
		if p.y > track.ceiling - 0.4:
			p.y = track.ceiling - 0.4
			velocity.y = minf(velocity.y, 0.0)
		var kept := track.keep(position, p, 0.35)
		var out := kept - p
		if out.length() > 0.001:
			velocity -= out.normalized() * minf(0.0, velocity.dot(out.normalized())) * 1.4
		return kept
	var sx := track.project(p)
	var limit := track.half_width - 0.3
	if absf(sx.y) <= limit or sx.y > 0.0 and track.wall_point(p).z < INF and p.y > track.bank_height + 0.5:
		return p  # caindo de uma parede de subir (ADR-172): ainda não chegou na borda
	var o := track.outward(sx.x)
	var n := Vector2(o.x, o.z)
	var lateral := Vector2(velocity.x, velocity.z).dot(n)
	if (sx.y < 0.0 and lateral < 0.0) or (sx.y > 0.0 and lateral > 0.0):
		velocity.x -= n.x * lateral * 1.4
		velocity.z -= n.y * lateral * 1.4
	var inside := track.to_world(sx.x, clampf(sx.y, -limit, limit))
	return Vector3(inside.x, p.y, inside.z)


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
