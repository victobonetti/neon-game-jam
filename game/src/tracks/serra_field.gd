class_name SerraField
extends RefCounted
## O MIOLO LIVRE da Serra (ADR-62, substitui o desvio do ADR-52): todo o lado de dentro do
## estádio é um platô de neve onde a moto anda solta, em coordenadas do mundo. A borda de dentro
## da pista é aberta: quem sai por ela entra no platô, e quem volta a ela volta para a pista.
##
## Uma FENDA corta o platô de um lado ao outro, de través (perpendicular às retas), sinuosa e
## de largura variável (≈ 6 a 9 m, ADR-90). As duas margens sobem numa crista de neve natural (o
## "kicker"): subir a crista com embalo lança a moto por cima da fenda; devagar, ela cai lá
## dentro. Cair na fenda (ou para fora do mapa) custa dano à moto e devolve o piloto à pista.
##
## Medidas em metros, no mundo: a fenda acompanha o eixo x, com o centro em z = `center_z(x)`.

const RUN := 13.0  ## m da crista antes da boca: onde a margem começa a subir
const LIP := 1.3  ## m de altura da crista na boca (inclinação na boca ≈ 0,14, uns 8°)
const KICK_POWER := 1.4  ## h ∝ (1 − d/RUN)^p: mais íngreme perto da boca, como neve soprada
const EDGE_BLEND := 14.0  ## m a partir da borda da pista em que o relevo cresce de 0 até o cheio
const MAX_SPEED := 38.0  ## m/s: a neve segura a moto acima disso
const SCRUB := 12.0  ## m/s² de freada da neve acima do limite
const TURN_SLOW := 1.9  ## rad/s de curva devagar na neve (moto solta: mais que na pista)
const TURN_FAST := 1.25  ## rad/s no limite da neve
const FALL_Y := -7.0  ## abaixo disso a moto caiu do mapa
const DEPTH := -34.0  ## fundo visual da fenda (some na névoa)
const JUMP_SPEED := 12.0  ## m/s: chegando à boca com isso, a crista dá o impulso que falta para cruzar (ADR-90)
const MOUTH_GUARD := 2.0  ## m de mureta na borda da pista além da boca da fenda

var banks := true  ## o vazio tem duas margens que se saltam (a fenda); na passarela do Brejo ele é água (ADR-166)
var fall_y := FALL_Y
var inner: float  ## x da pista na borda de dentro (negativo: −half_width)
## A pista guarda o platô; o platô só aponta para ela sem segurar (um ciclo de RefCounted vazaria).
var _track: WeakRef


func _init(p_track: RingTrack) -> void:
	_track = weakref(p_track)
	inner = -p_track.half_width


var track: RingTrack:
	get:
		return _track.get_ref() as RingTrack


# --- Fenda ---------------------------------------------------------------------------------------

## z do meio da fenda no x dado: serpenteia um pouco.
func center_z(x: float) -> float:
	return 2.4 * sin(x * 0.085 + 0.4) + 0.8 * sin(x * 0.23 + 2.0)


## Meia largura da fenda no x dado.
func half_gap(x: float) -> float:
	return 3.7 + 0.5 * sin(x * 0.19 + 1.1) + 0.3 * sin(x * 0.53)


## Distância (com sinal) até a boca mais perto: < 0 dentro da fenda, > 0 na margem.
func gap_distance(x: float, z: float) -> float:
	return absf(z - center_z(x)) - half_gap(x)


## Lado da margem: +1 ao sul (z maior), −1 ao norte.
func bank_side(x: float, z: float) -> int:
	return 1 if z >= center_z(x) else -1


# --- Platô ---------------------------------------------------------------------------------------

## Quantos metros para dentro da borda da pista (≤ 0 = na pista ou fora).
func depth_in(p: Vector3) -> float:
	return inner - track.project(p).y


func contains(p: Vector3) -> bool:
	return depth_in(p) > 0.0


## Metros de vazio à frente de `p` no rumo `dir`, até a outra margem (INF: não chega nela).
func gap_ahead(p: Vector3, dir: Vector3) -> float:
	for k in 60:
		var q := p + dir * (0.5 * (k + 1))
		if solid(q.x, q.z):
			return 0.5 * (k + 1)
	return INF


## Tem chão aqui? Falso só na fenda.
func solid(x: float, z: float) -> bool:
	return gap_distance(x, z) >= 0.0


## Altura do piso de neve (sem a fenda: a boca tem a altura da crista).
func height(x: float, z: float) -> float:
	var blend := clampf(depth_in(Vector3(x, 0.0, z)) / EDGE_BLEND, 0.0, 1.0)
	blend = blend * blend * (3.0 - 2.0 * blend)
	var bumps := 0.16 * sin(x * 0.11 + 0.7) * sin(z * 0.07) + 0.1 * sin(z * 0.05 + x * 0.17 + 1.3) + 0.1
	return blend * (bumps + kick(x, z))


## Crista de neve das duas margens. Dentro da fenda vale a altura da boca: sem isso o piso "sumia" a um
## palmo da beirada e a moto virava de repente.
func kick(x: float, z: float) -> float:
	var d := maxf(0.0, gap_distance(x, z))
	if d >= RUN:
		return 0.0
	return LIP * pow(1.0 - d / RUN, KICK_POWER)


func normal(x: float, z: float) -> Vector3:
	var e := 0.25
	var dx := (height(x + e, z) - height(x - e, z)) / (2.0 * e)
	var dz := (height(x, z + e) - height(x, z - e)) / (2.0 * e)
	return Vector3(-dx, 1.0, -dz).normalized()


## A borda de dentro da pista é fechada em `s`? Onde a fenda encosta na pista (ninguém escorrega
## da pista direto para o abismo sem querer). O resto é aberto, nos dois grampos (ADR-90).
func guarded(s: float) -> bool:
	var t := track
	var p := t.to_world(s, inner)
	return gap_distance(p.x, p.z) < MOUTH_GUARD


## Acima disso o chão freia a moto; INF = chão firme.
func top_speed() -> float:
	return MAX_SPEED


## `p` empurrado para fora das paredes; no platô não há nenhuma (as da LINHA ZERO: `MetroField`).
func confine(p: Vector3, _margin: float) -> Vector3:
	return p


const WALL_REACH := 2.5  ## m para dentro da borda que a mureta/rocha ocupa do lado do platô
