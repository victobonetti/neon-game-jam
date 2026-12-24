class_name WeaponMotion
extends RefCounted
## O peso da arma na mão (ADR-86), como nos jogos de tiro em primeira pessoa. Só visual: a mira, o
## erro e o caminho das balas saem do olhar, não daqui.
##
## - ATRASO: a arma vem atrás do olhar e das curvas, numa mola, e passa um pouco do ponto ao parar;
## - PASSO: a estrada treme na arma; pouso e solavanco empurram para baixo;
## - COICE: um tranco numa mola rápida (a arma pula e volta) e outro na cabeça, menor e mais lento;
## - TROCA: a arma que sai desce, a que entra sobe com um giro e assenta.
## Mirando, tudo isso encolhe: a mira fica no centro.

const LOWER_TIME := 0.1  ## s para a arma velha descer
const RAISE_TIME := 0.34  ## s para a nova subir
const LAND_KICK := 0.05

var ads := 0.0
var _lag := Spring3.new(3.4, 0.55)
var _drift := Spring3.new(3.0, 0.6)
var _kick_rot := Spring3.new(5.5, 0.42)
var _kick_pos := Spring3.new(6.0, 0.5)
var _view := Spring3.new(3.6, 0.7)
var _last_look := Vector2.ZERO
var _last_up := 0.0
var _swap := 10.0  ## s desde a troca
var _t := 0.0
var _ratio := 0.0


## `look`: olhar (rad); `up_speed`: velocidade vertical da moto (m/s).
func step(dt: float, look: Vector2, yaw_rate: float, accel: float, ratio: float, up_speed: float, p_ads: float) -> void:
	if dt <= 0.0:
		return
	ads = p_ads
	_ratio = ratio
	_t += dt
	_swap += dt
	var turn := (look - _last_look) / dt
	_last_look = look
	var calm := lerpf(1.0, 0.05, ads)  # numa curva longa a mola não volta ao zero: mirando, quase nada (ADR-108)
	_lag.step(Vector3(clampf(-turn.y * 0.035, -0.12, 0.12), clampf(-turn.x * 0.035 - yaw_rate * 0.03, -0.16, 0.16),
			clampf(turn.x * 0.03 + yaw_rate * 0.05, -0.16, 0.16)) * calm, dt)
	_drift.step(Vector3(clampf(turn.x * 0.006 + yaw_rate * 0.008, -0.03, 0.03), clampf(-turn.y * 0.005, -0.02, 0.02),
			clampf(accel * 0.0012, -0.02, 0.025)) * calm, dt)
	var jolt := up_speed - _last_up
	_last_up = up_speed
	if absf(jolt) > 1.5:  # pousou, bateu numa lombada ou saiu da rampa
		var k := clampf(jolt * LAND_KICK, -0.5, 0.7) * calm
		_drift.kick(Vector3(0.0, -k * 1.4, 0.0))
		_lag.kick(Vector3(-k * 3.0, 0.0, k * 0.8))
		_view.kick(Vector3(-k * 1.3, 0.0, 0.0))
	_kick_rot.step(Vector3.ZERO, dt)
	_kick_pos.step(Vector3.ZERO, dt)
	_view.step(Vector3.ZERO, dt)


## Coice: `rot` em rad/s (arfagem, giro, rolagem), `back` em m/s, `view` em rad/s na cabeça.
func recoil(rot: Vector3, back: float, view: Vector3) -> void:
	var calm := lerpf(1.0, 0.45, ads)
	_kick_rot.kick(rot * calm)
	_kick_pos.kick(Vector3(rot.y * 0.01, 0.12 * back, back) * lerpf(1.0, 0.7, ads))
	_view.kick(view)
	_swap = maxf(_swap, LOWER_TIME + RAISE_TIME * 0.7)  # atirou: a arma já está no lugar


func view_kick(rot: Vector3) -> void:
	_view.kick(rot)


func swap() -> void:
	_swap = 0.0


## Ainda mostrando a arma que sai?
func lowering() -> bool:
	return _swap < LOWER_TIME


## Quanto a arma está abaixada pela troca: 0 no lugar, 1 fora da tela.
func lowered() -> float:
	if _swap < LOWER_TIME:
		var d := _swap / LOWER_TIME
		return d * d
	var u := clampf((_swap - LOWER_TIME) / RAISE_TIME, 0.0, 1.0)
	if u >= 1.0:
		return 0.0
	# Sobe rápido, passa 6% do ponto e assenta.
	return 1.0 - (1.0 + 2.1 * pow(u - 1.0, 3.0) + 1.1 * pow(u - 1.0, 2.0))


## O que somar à arma, no espaço dela, girando em volta de `pivot`. `size`: 1 para armas de tiro;
## menos para a lança, que é comprida e não pode varrer a tela.
func pose(pivot: Vector3, size: float = 1.0) -> Transform3D:
	var calm := lerpf(1.0, 0.06, ads)
	var road := Vector3(sin(_t * 23.0) + 0.5 * sin(_t * 41.0 + 1.0), sin(_t * 19.0 + 0.7) + 0.6 * sin(_t * 37.0), 0.0) * 0.0016 * _ratio * calm
	var idle := Vector3(sin(_t * 1.7) * 0.006, sin(_t * 0.9 + 0.5) * 0.007, sin(_t * 1.3) * 0.005) * (1.0 - 0.6 * _ratio) * calm
	var rot := (_lag.value + idle) * size + _kick_rot.value * size + Vector3(road.y, road.x, 0.0) * 1.6 * size
	var down := lowered()
	rot += Vector3(-0.75 * down, 0.35 * down, -0.5 * down) * size
	# Entre o quadril e o olho a arma deita um pouco: a mão gira para alinhar as miras.
	rot.z -= sin(ads * PI) * 0.16 * size
	var at := _drift.value + road + _kick_pos.value * size + Vector3(-0.05, -0.34, 0.1) * down
	at.y -= sin(ads * PI) * 0.012 * size
	return Transform3D(Basis.IDENTITY, pivot + at) * Transform3D(Basis.from_euler(rot), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -pivot)


func view_rotation() -> Vector3:
	return _view.value
