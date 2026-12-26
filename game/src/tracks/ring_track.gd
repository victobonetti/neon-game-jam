class_name RingTrack
extends RefCounted
## Geometria pura do anel (ADR-16 e ADR-21). Sem nós: usada pela simulação, pelos testes e pela arena.
##
## Coordenadas da pista:
## - `s`: distância ao longo da linha central, em metros, em [0, length).
## - `x`: posição lateral; negativo = lado interno, positivo = lado externo.
##   A partir de `bank_start`, o lado externo sobe pela parede inclinada.
## Com `direction = +1`, o lado externo fica à DIREITA do piloto.

var radius: float
var half_width: float
var bank_start: float
var bank_height: float
## Miolo livre com a fenda e as cristas de salto (ADR-62): só a Serra tem; null no anel.
var field: SerraField = null
## A fita do Universo Torcido (ADR-103): o "para cima" muda ao longo da pista. Falso nas outras, onde
## tudo continua medido no plano do mundo.
var twisted := false
## Corredor com muros altos e teto (LINHA ZERO, ADR-164): paredes seguram tiros, explosões e motos no ar.
var walled := false
var ceiling := INF  ## m


func _init(p_radius: float = 90.0, p_half_width: float = 14.0, p_bank_start: float = 4.0, p_bank_height: float = 4.0) -> void:
	radius = p_radius
	half_width = p_half_width
	bank_start = p_bank_start
	bank_height = p_bank_height


## O miolo é barreira para quem corre: não há platô (a Serra) nem é só parede e túnel (a LINHA ZERO).
func closed_middle() -> bool:
	return field == null or not field.banks and not walled


## Curvatura em `s` (1/m, + = o centro fica do lado de dentro), nas pistas que curvam para os dois lados
## (ADR-166): encurta o lado de dentro da curva e puxa a moto para fora. Zero nas outras.
func bend_at(_s: float) -> float:
	return 0.0


func length() -> float:
	return TAU * radius


func wrap_s(s: float) -> float:
	return fposmod(s, length())


## Altura da superfície na posição lateral `x` (zero no plano; parábola na parede).
func height(x: float) -> float:
	if x <= bank_start:
		return 0.0
	var t := (x - bank_start) / (half_width - bank_start)
	return bank_height * t * t


## Inclinação da superfície (dh/dx) na posição lateral `x`.
func slope(x: float) -> float:
	if x <= bank_start:
		return 0.0
	var span := half_width - bank_start
	return 2.0 * bank_height * (x - bank_start) / (span * span)


func angle_at(s: float) -> float:
	return -s / radius


func to_world(s: float, x: float) -> Vector3:
	var a := angle_at(s)
	var r := radius + x
	return Vector3(cos(a) * r, height(x), sin(a) * r)


## Direção de s crescente, no plano horizontal.
func tangent(s: float) -> Vector3:
	var a := angle_at(s)
	return Vector3(sin(a), 0.0, -cos(a))


## Direção do lado externo, no plano horizontal.
func outward(s: float) -> Vector3:
	var a := angle_at(s)
	return Vector3(cos(a), 0.0, sin(a))


## Posição do mundo → (s, x) da pista: o inverso de `to_world` no plano (usado pelo piloto caído).
## `near`: o `s` de onde se vinha, para a pista que passa por cima dela mesma (ADR-103); as outras o ignoram.
func project(p: Vector3, _near: float = -1.0) -> Vector2:
	return Vector2(wrap_s(-atan2(p.z, p.x) * radius), Vector2(p.x, p.z).length() - radius)


## Normal da superfície: vertical no plano, inclinada para o centro na parede.
func surface_normal(s: float, x: float) -> Vector3:
	return (Vector3.UP - outward(s) * slope(x)).normalized()


## "Para cima" da gravidade em `s`: o do mundo, menos na fita torcida (ADR-103).
func up_at(_s: float) -> Vector3:
	return Vector3.UP


## Puxão da gravidade do mundo ao longo da rua, (+s, +x) em m/s²: só na fita torcida.
func pull_at(_s: float) -> Vector2:
	return Vector2.ZERO


## Um piso no caminho de `from` a `to`: só na fita torcida, que tem andares.
func blocks(_from: Vector3, _to: Vector3) -> bool:
	return false


## O último ponto livre do caminho; só faz diferença entre muros (ADR-164).
func clip(_from: Vector3, to: Vector3) -> Vector3:
	return to


## `to`, a `margin` m dos muros para quem vinha de `from` (ADR-164).
func keep(_from: Vector3, to: Vector3, _margin: float) -> Vector3:
	return to


## Para onde aponta a parede em que bateu quem ia de `from` a `to` (ADR-164).
func wall_normal(_from: Vector3, _to: Vector3) -> Vector3:
	return Vector3.UP
