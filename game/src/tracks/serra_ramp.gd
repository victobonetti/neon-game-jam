class_name SerraRamp
extends RefCounted
## O SALTO DA REPRESA (ADR-52): um desvio que sai da faixa de dentro da reta da barragem,
## faz uma curva de 90° para a esquerda, cruza a represa por um aterro reto com a rampa NO
## CENTRO do mapa (um vão de água de 12 m entre duas rampas iguais), faz outra curva de 90° e
## entra na faixa de dentro da reta da encosta. Vale nos dois sentidos: quem vai para a frente
## na pista (sentido +1) entra pela barragem; quem vai ao contrário entra pela encosta.
##
## Coordenadas do desvio: `u` ao longo, de 0 (barragem) a `length()` (encosta); `w` lateral,
## positivo à direita de quem anda com `u` crescente (na junção, w = x + 6 nas duas pontas).
##
## Física (ver o ADR): a rampa lança a ~7°; abaixo de `MIN_JUMP_SPEED` não se cruza o vão e
## a moto cai na água; acima de `MAX_SPEED` (o limite do desvio) o pouso ainda cai no fim do
## aterro ou no começo da segunda curva. Por isso o desvio segura a velocidade em `MAX_SPEED`.

const CURVE_RADIUS := 16.0
const INNER_X := -6.0  ## x da pista onde o desvio encosta nas duas pontas
const ENTRY_X := -5.0  ## a faixa de entrada: x ≤ isso no ponto de junção pega o desvio
const ROAD_HALF := 4.5  ## meia largura do desvio (com guarda-corpo dos dois lados)
const CAUSEWAY := 44.0  ## m do aterro reto
const KICK_START := 4.0  ## m do aterro onde a rampa começa a subir
const LIP := 16.0  ## m do aterro na boca da rampa; o vão vai de LIP a CAUSEWAY − LIP
const LIP_HEIGHT := 1.2
const KICK_POWER := 1.2  ## curvatura da rampa (h ∝ t^p): inclinação na boca = 0,12 (≈ 7°)
const MAX_SPEED := 32.0  ## m/s: limite do desvio (a curva fechada não comporta mais)
const SCRUB := 45.0  ## m/s² de freada automática da moto que entra acima do limite
const MIN_JUMP_SPEED := 19.5  ## m/s mínimos na boca para cruzar o vão (medido no teste; ver o ADR)
const WATER_Y := -2.4

var junction_z: float  ## z do mundo das duas junções (o aterro fica em z = 0)
## Medidas da pista copiadas (sem guardar a pista: ela guarda o desvio, e um ciclo vazaria).
var track_radius: float
var straight: float
var slope_start: float


func _init(p_track: SerraTrack) -> void:
	track_radius = p_track.radius
	straight = p_track.straight
	slope_start = p_track.section_starts()[2]
	junction_z = CURVE_RADIUS


func arc_length() -> float:
	return PI * 0.5 * CURVE_RADIUS


func length() -> float:
	return 2.0 * arc_length() + CAUSEWAY


## s da junção na barragem e na encosta.
func dam_s() -> float:
	return straight * 0.5 - junction_z


func slope_s() -> float:
	return slope_start + junction_z + straight * 0.5


func _cx() -> float:
	return track_radius + INNER_X - CURVE_RADIUS  # x do centro da 1ª curva (e −x da 2ª)


## Linha central no chão (y = 0) e direção de u crescente, no plano.
func _center(u: float) -> Array:
	var a := arc_length()
	var cx := _cx()
	if u < a:
		var phi := -u / CURVE_RADIUS
		return [Vector3(cx + cos(phi) * CURVE_RADIUS, 0.0, junction_z + sin(phi) * CURVE_RADIUS), Vector3(sin(phi), 0.0, -cos(phi))]
	if u <= a + CAUSEWAY:
		return [Vector3(cx - (u - a), 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)]
	var phi := -PI * 0.5 - (u - a - CAUSEWAY) / CURVE_RADIUS
	return [Vector3(-cx + cos(phi) * CURVE_RADIUS, 0.0, junction_z + sin(phi) * CURVE_RADIUS), Vector3(sin(phi), 0.0, -cos(phi))]


func tangent(u: float) -> Vector3:
	return _center(u)[1]


## À direita de quem anda com u crescente.
func right(u: float) -> Vector3:
	var t: Vector3 = _center(u)[1]
	return Vector3(-t.z, 0.0, t.x)


## m ao longo do aterro (negativo/maior que CAUSEWAY = nas curvas).
func causeway_at(u: float) -> float:
	return u - arc_length()


func _kick(c: float) -> float:
	if c <= KICK_START:
		return 0.0
	return LIP_HEIGHT * pow(minf(c - KICK_START, LIP - KICK_START) / (LIP - KICK_START), KICK_POWER)


## Altura do piso (as duas rampas são iguais, espelhadas no centro do aterro).
func height(u: float) -> float:
	var c := causeway_at(u)
	if c <= 0.0 or c >= CAUSEWAY:
		return 0.0
	return _kick(c) if c <= CAUSEWAY * 0.5 else _kick(CAUSEWAY - c)


## dh/du (para a direção de lançamento e a normal do piso).
func slope(u: float) -> float:
	return (height(u + 0.05) - height(u - 0.05)) / 0.1


## Tem chão aqui? (falso só no vão de água no meio do aterro)
func has_surface(u: float) -> bool:
	var c := causeway_at(u)
	return c <= LIP or c >= CAUSEWAY - LIP


## u das duas bocas: a de ida (para quem anda com u crescente) e a de volta.
func lip_u(route_dir: int) -> float:
	return arc_length() + (LIP if route_dir > 0 else CAUSEWAY - LIP)


func to_world(u: float, w: float) -> Vector3:
	var c: Array = _center(clampf(u, 0.0, length()))
	var t: Vector3 = c[1]
	return (c[0] as Vector3) + Vector3(-t.z, 0.0, t.x) * w + Vector3.UP * height(u)


func normal(u: float) -> Vector3:
	return (Vector3.UP - tangent(u) * slope(u)).normalized()


## Ponto do mundo → (u, w, distância fora do desvio). Fora de [0, length] a distância é > 0.
func project(p: Vector3) -> Vector3:
	var a := arc_length()
	var cx := _cx()
	if p.x <= cx and p.x >= -cx and p.z <= junction_z:
		return Vector3(a + (cx - p.x), -p.z, 0.0)
	# Curvas: a mais perto pelo lado do x.
	var center := Vector2(cx, junction_z) if p.x > 0.0 else Vector2(-cx, junction_z)
	var v := Vector2(p.x, p.z) - center
	var ang := atan2(v.y, v.x)
	var w := v.length() - CURVE_RADIUS
	var u: float
	if p.x > 0.0:
		# 1ª curva: ângulo de 0 (u = 0) a −π/2 (u = a); w positivo para fora da curva.
		u = -ang * CURVE_RADIUS
	else:
		# 2ª curva: de −π/2 (u = a + aterro) a −π (u = length); ±π no lado de cima.
		var phi := ang if ang <= 0.0 else ang - TAU
		u = a + CAUSEWAY + (-PI * 0.5 - phi) * CURVE_RADIUS
	var outside := 0.0
	if u < 0.0:
		outside = -u
	elif u > length():
		outside = u - length()
	return Vector3(clampf(u, 0.0, length()), w, outside)


## Entrada no desvio vinda da pista: devolve [u, sentido no desvio, w] ou [] se não entra.
## `old_s` → `new_s` foi o passo da moto; entra quem cruza a junção na faixa de dentro, no
## sentido certo (+1 na barragem, −1 na encosta).
func entry(old_s: float, new_s: float, x: float, direction: int) -> Array:
	if x > ENTRY_X:
		return []
	if direction > 0 and _crossed(old_s, new_s, dam_s()):
		return [0.0, 1, x - INNER_X]
	if direction < 0 and _crossed(new_s, old_s, slope_s()):
		return [length(), -1, x - INNER_X]
	return []


func _crossed(a: float, b: float, at: float) -> bool:
	# a → b crescendo (sem dar a volta no anel) passou por `at`.
	return b - a > 0.0 and b - a < 20.0 and a < at and b >= at


## Saída do desvio para a pista: [s, x, sentido] na ponta em que a moto chegou.
func exit_to_track(route_dir: int, w: float) -> Array:
	if route_dir > 0:
		return [slope_s(), w + INNER_X, 1]
	return [dam_s(), w + INNER_X, -1]
