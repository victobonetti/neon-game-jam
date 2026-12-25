class_name ShieldState
extends RefCounted
## O escudo de choque (ADR-136): uma reserva só, gasta pelo tempo aberto e pelo dano que ele segura, e
## que volta com ele fechado. A força vale para a defesa e para a batida: abrir na hora certa é o jogo.
## O servidor, o jogo e quem vê de fora rodam a mesma conta (`step`).

const MIN_OPEN := 0.15  ## reserva mínima para abrir: não dá para piscar no fim
const THROW_MIN := 0.35  ## reserva mínima para arremessar (ADR-137)
const THROW_COST := 0.3
const THROW_REST := 0.35  ## s na mão antes de arremessar de novo
const BLAST_COST := 3.0  ## explosão gasta mais: um foguete em cheio zera
const CRUSH_BLOCK := 0.67  ## o Blindado passa por cima: um terço do dano atravessa
const BEHIND := 0.8  ## m: o leque de proteção nasce um pouco atrás do piloto

var reserve := 1.0
var open := false
var open_for := 0.0  ## s desde que abriu: um golpe nos primeiros instantes é defesa perfeita
var closed_for := 10.0  ## s fechado: reabrir logo não dá outra defesa perfeita (ADR-138)
var opened_now := false  ## abriu neste passo
var dry := false  ## pediram para abrir sem reserva, neste passo
var flash := 0.0  ## 1 ao segurar um golpe, some em instantes (só visual)
var away := false  ## arremessado: sem defesa e sem recarregar até voltar
var rest := 0.0
var _held := false


func refill() -> void:
	reserve = 1.0
	open = false
	away = false
	rest = 0.0


## `want`: o ataque está seguro com o escudo na mão. Fechou sozinho: só abre soltando e apertando.
func step(dt: float, rules: JoustRules, want: bool) -> void:
	opened_now = false
	dry = false
	closed_for = 0.0 if open else closed_for + dt
	flash = move_toward(flash, 0.0, dt * 4.0)
	if away:
		open = false
		_held = false  # voltou com a guarda ainda segura: abre na hora
		rest = THROW_REST
		return
	rest = maxf(0.0, rest - dt)
	if not want:
		open = false
	elif not _held:
		open = reserve >= MIN_OPEN
		open_for = 0.0 if closed_for >= rules.shield_cooldown else 10.0
		opened_now = open
		dry = not open
	_held = want
	if open:
		open_for += dt
		reserve -= dt / rules.holo_time
		if reserve <= 0.0:
			drain()
	else:
		reserve = minf(1.0, reserve + dt / rules.holo_regen)


## 0 a 1: cheia na primeira parte da reserva, depois cai junto com ela.
func strength(rules: JoustRules) -> float:
	return clampf(reserve / (1.0 - rules.holo_peak), 0.0, 1.0) if open else 0.0


## Arremessa: devolve a força do disco (0 = não dá). `slack`: folga na reserva e no descanso, para o servidor.
func launch(rules: JoustRules, slack: float = 0.0) -> float:
	if away or reserve < THROW_MIN - slack or (rest > 0.0 and slack <= 0.0):
		return 0.0
	var force := clampf(reserve / (1.0 - rules.holo_peak), 0.0, 1.0)
	reserve = maxf(0.0, reserve - THROW_COST)
	open = false
	away = true
	return force


## Gasta `part` da reserva. Verdadeiro se acabou agora.
func spend(part: float) -> bool:
	flash = 1.0
	reserve -= part
	if reserve > 0.0:
		return false
	drain()
	return true


func drain() -> void:
	reserve = 0.0
	open = false


## `from` (mundo) está dentro do leque de `arc` graus à frente de quem está em `pose`?
static func faces(pose: Transform3D, from: Vector3, arc: float) -> bool:
	var at := pose.affine_inverse() * from
	return absf(atan2(at.x, BEHIND - at.z)) <= deg_to_rad(arc * 0.5)


## Parte do dano máximo da batida pela velocidade de quem bate (m/s). Devagar é quase nada.
static func pace(speed: float, rules: JoustRules) -> float:
	return pow(clampf(speed / rules.bash_speed, 0.0, 1.15), rules.bash_curve)
