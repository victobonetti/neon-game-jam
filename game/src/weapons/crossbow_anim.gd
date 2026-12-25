class_name CrossbowAnim
extends RefCounted
## A besta com as duas mãos (ADR-143). Carregando, a direita larga o guidão, pega o puxador e estica a corda até
## o fim; ao soltar, a corda estala e a mão pula para trás; rearmando, ela busca um virote no cinto e o encaixa.
## Só poses: os tempos são os do `CrossbowState`.

const REACH := 0.2  ## da carga em que a mão ainda está chegando ao puxador
const FETCH := 0.36  ## do rearme: pegou o virote no cinto
const LAID := 0.62  ## pousou no trilho
const PUSHED := 0.74  ## empurrou até a corda
const POUCH := Vector3(0.2, 0.96, 0.04)

var blend := 0.0  ## 0 = no guidão, 1 = na besta


## Quanto da corda está puxada com esta carga.
static func pull(charge: float) -> float:
	return smoothstep(REACH, 1.0, charge)


## `gun`: a besta agora, no espaço do corpo. `size`: o tamanho dela. `p`: fração do rearme (1 = armada).
## Devolve {xf, blend, grip, bolt (Transform3D no espaço da besta, ou null), lean (quanto a besta vem ao peito)}.
func step(dt: float, charge: float, p: float, gun: Transform3D, size: float = 1.0) -> Dictionary:
	var busy := charge > 0.0 or p < PUSHED
	blend = move_toward(blend, 1.0 if busy else 0.0, dt * (9.0 if busy else 4.0))
	var frame := gun.orthonormalized()
	var out := {"blend": smoothstep(0.0, 1.0, blend), "grip": 1.0, "bolt": null, "lean": smoothstep(0.0, 1.0, blend)}
	if p >= PUSHED:
		var open := 1.0 - smoothstep(REACH * 0.4, REACH, charge)
		out.xf = frame * _wrist(CrossbowModel.handle_at(pull(charge)) * size + Vector3(0, 0.03, 0.02) * open)
		out.grip = 1.0 - 0.75 * open
		return out
	var free := frame * _wrist(CrossbowModel.handle_at(1.15) * size + Vector3(0.09, -0.03, 0.0))
	var pouch := Transform3D(Basis.from_euler(Vector3(0.45, 0.25, -0.4)), POUCH)
	if p < FETCH:
		out.xf = _arc(free, pouch, p / FETCH, Vector3(0.05, 0.04, 0.05))
		out.grip = smoothstep(FETCH - 0.08, FETCH, p)
		return out
	# O virote na mão: entra por cima, deitado, e desliza para a frente até a corda.
	var slide := 1.0 - smoothstep(LAID, PUSHED, p)
	var nock := CrossbowModel.REST * size
	var laid := frame * _wrist(nock + Vector3(0.0, 0.03, 0.02 + 0.09 * slide))
	out.xf = _arc(pouch, laid, (p - FETCH) / (LAID - FETCH), Vector3(0.04, 0.05, 0.0)) if p < LAID else laid
	out.bolt = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE), Vector3(0, -0.03, -0.02) / size) if p < LAID else Transform3D(Basis.IDENTITY, CrossbowModel.REST + Vector3(0, 0, 0.09 * slide / size))
	if p < LAID:  # preso nos dedos: segue a mão e vai deitando no trilho
		var held: Transform3D = frame.affine_inverse() * (out.xf as Transform3D) * _wrist(Vector3(0, 0.03, 0.02)).affine_inverse()
		out.bolt = Transform3D(held.basis, held.origin / size)
	return out


## Punho direito com a mão fechada numa barra atravessada em `at`.
static func _wrist(at: Vector3) -> Transform3D:
	var arms := load("res://src/characters/rider_arms_model.gd")
	return arms.grip_frame(at, Vector3.RIGHT, Vector3(0.12, 1.0, 0.0), 0.009)


static func _arc(a: Transform3D, b: Transform3D, t: float, lift: Vector3) -> Transform3D:
	var k := smoothstep(0.0, 1.0, t)
	var out := a.interpolate_with(b, k)
	out.origin += lift * sin(k * PI)
	return out
