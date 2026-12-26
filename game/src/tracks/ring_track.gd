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
## Trechos em que a moto sobe pela parede de fora (ADR-172): [começo, fim] em s. Vazio = nenhum.
## Ali `x` passa da borda e vira distância parede acima: o piso curva a partir de `wall_from`, com raio
## `wall_radius`, até ficar em pé, e segue reto por mais `wall_straight`.
var walls: Array[Vector2] = []
var wall_from := INF  ## m (x)
var wall_radius := 4.5  ## m
var wall_straight := 1.2  ## m
var wall_taper := 28.0  ## m em que a parede cresce no começo do trecho e some no fim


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
	if x > wall_from:
		return _on_wall(s, x)
	return flat_to_world(s, x)


## O mesmo ponto sem contar as paredes de subir: é o que o cenário usa.
func flat_to_world(s: float, x: float) -> Vector3:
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
	if x > wall_from and lift_at(s) > 0.0:
		var a := wall_angle(s, x)
		return Vector3.UP * cos(a) - outward(s) * sin(a)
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


# --- Paredes de subir (ADR-172) -------------------------------------------------------------------

## O anel das lutas: três trechos em que a arquibancada vira parede de subir, longe das pontes.
static func with_walls() -> RingTrack:
	var t := RingTrack.new()
	t.walls = [Vector2(8.0, 92.0), Vector2(196.0, 288.0), Vector2(424.0, 516.0)]
	t.wall_from = t.half_width
	return t


## O trecho de parede que tem `s`, ou −1.
func wall_index(s: float) -> int:
	for i in walls.size():
		if s >= walls[i].x and s <= walls[i].y:
			return i
	return -1


## Quanto a parede já subiu em `s`: 0 fora dos trechos, 1 no meio deles.
func lift_at(s: float) -> float:
	if walls.is_empty():
		return 0.0
	var i := wall_index(wrap_s(s))
	if i < 0:
		return 0.0
	var at := wrap_s(s)
	return smoothstep(0.0, wall_taper, minf(at - walls[i].x, walls[i].y - at))


func _foot_angle() -> float:
	return atan(slope(wall_from))


## Até onde `x` vai em `s`: a borda, ou o alto da parede.
func limit_at(s: float) -> float:
	var k := lift_at(s)
	return half_width if k <= 0.0 else lerpf(half_width, wall_from + (PI * 0.5 - _foot_angle()) * wall_radius + wall_straight, k)


## Ângulo do piso em (s, x), da subida em diante: 0 = deitado, PI/2 = em pé.
func wall_angle(s: float, x: float) -> float:
	var foot := _foot_angle()
	return lerpf(foot, minf(PI * 0.5, foot + maxf(0.0, x - wall_from) / wall_radius), lift_at(s)) if x > wall_from else atan(slope(x))


## [para fora, para cima] do ponto a `x` na parede inteira.
func _curve(x: float) -> Vector2:
	var foot := _foot_angle()
	var a := minf(PI * 0.5, foot + (x - wall_from) / wall_radius)
	var top := maxf(0.0, x - wall_from - (PI * 0.5 - foot) * wall_radius)
	return Vector2(wall_from + wall_radius * (sin(a) - sin(foot)), height(wall_from) + wall_radius * (cos(foot) - cos(a)) + top)


func _on_wall(s: float, x: float) -> Vector3:
	var k := lift_at(s)
	if k <= 0.0:
		return flat_to_world(s, x)
	var c := _profile(s, x)
	var p := flat_to_world(s, c.x)
	p.y = c.y
	return p


## Altura do piso em (s, x), contando a parede.
func rise(s: float, x: float) -> float:
	if x <= wall_from:
		return height(x)
	var k := lift_at(s)
	return height(x) if k <= 0.0 else lerpf(height(minf(x, half_width)), _curve(x).y, k)


## Altura do piso embaixo de quem está a `across` m do meio, medidos no plano.
func ground_at(s: float, across: float) -> float:
	var a := clampf(across, -half_width, half_width)
	if across <= wall_from:
		return height(a)
	var k := lift_at(s)
	if k <= 0.0:
		return height(a)
	var foot := _foot_angle()
	var out := clampf(across - wall_from + wall_radius * sin(foot), 0.0, wall_radius * 0.95)
	return lerpf(height(a), height(wall_from) + wall_radius * cos(foot) - sqrt(wall_radius * wall_radius - out * out), k)


## O ponto da parede mais perto de `p`: (s, x, m até ela; negativo = atrás dela). INF = não há parede ali.
func wall_point(p: Vector3, near: float = -1.0) -> Vector3:
	if walls.is_empty():
		return Vector3(0.0, 0.0, INF)
	var t := project(p, near)
	var foot := _foot_angle()
	var c := Vector2(wall_from - wall_radius * sin(foot), height(wall_from) + wall_radius * cos(foot))
	var k := lift_at(t.x)
	if t.y <= c.x or k < 0.1:
		return Vector3(t.x, t.y, INF)
	var limit := limit_at(t.x)
	if k < 0.999:
		return _part_wall_point(Vector2(t.y, p.y), t.x, limit)
	if p.y >= c.y:
		return Vector3(t.x, minf(limit, wall_from + (PI * 0.5 - foot) * wall_radius + p.y - c.y), c.x + wall_radius - t.y)
	var a := atan2(t.y - c.x, c.y - p.y)
	if a <= foot:
		return Vector3(t.x, t.y, INF)
	return Vector3(t.x, minf(limit, wall_from + (a - foot) * wall_radius), wall_radius - Vector2(t.y - c.x, c.y - p.y).length())


## O mesmo onde a parede ainda está crescendo: a curva não é um arco, e o ponto sai por aproximação.
func _part_wall_point(p: Vector2, s: float, limit: float) -> Vector3:
	var x := clampf(p.x, wall_from, limit)
	var at := Vector2.ZERO
	var way := Vector2.RIGHT
	for i in 6:
		at = _profile(s, x)
		way = (_profile(s, x + 0.05) - at) / 0.05
		x = clampf(x + (p - at).dot(way) / maxf(0.05, way.length_squared()), wall_from, limit)
	at = _profile(s, x)
	return Vector3(s, x, (p - at).dot(Vector2(-way.y, way.x).normalized()) if x > wall_from else INF)


## [para fora, para cima] do piso em (s, x), na subida.
func _profile(s: float, x: float) -> Vector2:
	var side := minf(x, half_width)
	return Vector2(side, height(side)).lerp(_curve(x), lift_at(s))


## Posição do mundo → (s, x), com `x` parede acima para quem está junto dela.
func locate(p: Vector3, near: float = -1.0) -> Vector2:
	var w := wall_point(p, near)
	return Vector2(w.x, w.y) if w.z < 2.2 else project(p, near)


## O lado de fora para quem anda em (s, x): na parede, aponta para cima dela.
func side_at(s: float, x: float) -> Vector3:
	var out := outward(s)
	if x <= wall_from or lift_at(s) <= 0.0:
		return out
	var a := wall_angle(s, x) * smoothstep(0.0, 1.5, x - wall_from)
	return out * cos(a) + Vector3.UP * sin(a)


## Onde nasce um item em `s`: às vezes, no alto da parede.
func item_x(s: float, rng: RandomNumberGenerator, spread: float) -> float:
	var x := rng.randf_range(-spread, spread) * half_width
	return limit_at(s) - 1.4 if lift_at(s) > 0.95 and rng.randf() < 0.6 else x
