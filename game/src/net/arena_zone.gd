class_name ArenaZone
extends RefCounted
## A zona do online (ADR-124), no lugar da morte súbita: um trecho da pista que vai encolhendo. Fora dele a
## tempestade fere cada vez mais; no fim ele some e ninguém ganha fugindo. Tudo sai de três números (centro,
## comprimento da pista e hora em que começa a fechar), que servidor e clientes têm iguais.

const WARN := 10.0  ## s de aviso antes de começar a fechar
## [s desde o começo, parte da pista que ainda está a salvo]
const STAGES: Array[Vector2] = [Vector2(0, 1.0), Vector2(12, 0.6), Vector2(19, 0.6), Vector2(28, 0.35), Vector2(34, 0.35), Vector2(42, 0.18), Vector2(49, 0.18), Vector2(62, 0.0)]
const HURT := Vector2(0.03, 0.12)  ## parte da vida por s fora da zona: no começo e quando ela some
const HURT_AFTER := 0.01  ## e o que isso cresce por s depois

var center := 0.0  ## s
var length := 1.0
var begins := INF


static func make(p_center: float, p_length: float, p_begins: float) -> ArenaZone:
	var z := ArenaZone.new()
	z.center = p_center
	z.length = p_length
	z.begins = p_begins
	return z


## Parte da pista a salvo no instante `t` da luta.
func part(t: float) -> float:
	var at := t - begins
	if at <= 0.0:
		return 1.0
	for i in range(1, STAGES.size()):
		if at < STAGES[i].x:
			return lerpf(STAGES[i - 1].y, STAGES[i].y, inverse_lerp(STAGES[i - 1].x, STAGES[i].x, at))
	return 0.0


## m do centro até cada borda.
func half(t: float) -> float:
	return part(t) * length * 0.5


## m do centro, com sinal, pelo caminho mais curto.
func offset(s: float) -> float:
	return wrapf(s - center, -length * 0.5, length * 0.5)


func outside(s: float, t: float) -> bool:
	return t > begins and absf(offset(s)) >= half(t)


## Fração da vida que a tempestade leva por s.
func hurt(t: float) -> float:
	var last := STAGES[STAGES.size() - 1].x
	var at := maxf(0.0, t - begins)
	return lerpf(HURT.x, HURT.y, minf(1.0, at / last)) + maxf(0.0, at - last) * HURT_AFTER


func warned(t: float) -> bool:
	return t >= begins - WARN


## Está encolhendo agora?
func closing(t: float) -> bool:
	return t >= begins and part(t + 0.05) < part(t)


## s até a próxima mudança (começar ou parar de fechar); 0 = já fechou toda.
func next_change(t: float) -> float:
	for stage in STAGES:
		if t < begins + stage.x:
			return begins + stage.x - t
	return 0.0


## O ponto mais perto de `s` que ainda estará a salvo daqui a `ahead` s: esferas e caixas nascem dentro.
func inside(s: float, t: float, ahead: float = 8.0) -> float:
	var room := half(t + ahead) * 0.8
	return fposmod(center + clampf(offset(s), -room, room), length)
