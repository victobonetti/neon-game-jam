class_name ArenaLight
extends RefCounted
## Luz pintada do coliseu (ADR-30). Calculada uma vez, na geração, e gravada nas cores dos vértices.
## Fontes: ambiente azulado da noite, a faixa de painéis laranja do teto (fonte em linha ao longo
## do anel), o brilho azul-petróleo da cidade vindo de fora e luzes pontuais (lâmpadas, neon).

const AMBIENT := Color(0.66, 0.65, 0.72)  ## ADR-83: fim de tarde nublado, não mais noite fechada
## Cenário pastel (ADR-35): menos saturado e um véu lilás claro, para as cores fortes dos pilotos
## (vermelho da Ren, azul da Aoi, verde, roxo) saltarem do fundo.
const PASTEL_TINT := Color(0.74, 0.7, 0.8)
const PASTEL_DESATURATE := 0.4
const PASTEL_LIFT := 0.2


## Cor do cenário em pastel: tira parte da saturação e clareia na direção de um lilás claro.
static func pastel(c: Color, amount: float = 1.0) -> Color:
	var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	var gray := Color(lum, lum, lum, c.a)
	var soft := c.lerp(gray, PASTEL_DESATURATE * amount)
	var out := soft.lerp(Color(PASTEL_TINT, c.a), PASTEL_LIFT * amount)
	out.a = c.a
	return out
const CEILING := Color(1.0, 0.56, 0.26)
const CITY := Color(0.06, 0.14, 0.17)
const BUCKETS := 72

var ring_radius: float
var ceiling_x: float
var ceiling_y: float
var ceiling_power := 1.15
var _pos := PackedVector3Array()
var _color := PackedColorArray()
var _radius := PackedFloat32Array()
var _buckets: Array[PackedInt32Array] = []


func _init(p_ring_radius: float, p_ceiling_x: float, p_ceiling_y: float) -> void:
	ring_radius = p_ring_radius
	ceiling_x = p_ceiling_x
	ceiling_y = p_ceiling_y
	for i in BUCKETS:
		_buckets.append(PackedInt32Array())


func add(pos: Vector3, color: Color, radius: float) -> void:
	var index := _pos.size()
	_pos.append(pos)
	_color.append(color)
	_radius.append(radius)
	_buckets[_bucket(pos)].append(index)


func count() -> int:
	return _pos.size()


## Luz que chega num ponto com essa normal (sem a cor-base).
func light_at(p: Vector3, n: Vector3) -> Color:
	var light := AMBIENT
	var flat := Vector2(p.x, p.z)
	var r := flat.length()
	var out := Vector3(p.x / r, 0.0, p.z / r) if r > 0.01 else Vector3.RIGHT
	# Teto: a faixa de painéis é uma fonte em linha; no plano radial vira um ponto.
	var to := out * (ring_radius + ceiling_x - r) + Vector3.UP * (ceiling_y - p.y)
	var d2 := to.length_squared()
	var lambert := clampf(n.dot(to / sqrt(d2)) * 0.6 + 0.4, 0.0, 1.0)
	light += CEILING * (ceiling_power * lambert * 300.0 / (d2 + 300.0))
	# Cidade: brilho frio de fora e de cima.
	light += CITY * maxf(0.0, n.dot(out)) + CITY * 0.5 * maxf(0.0, n.y)
	# Luzes pontuais dos baldes vizinhos.
	var b := _bucket(p)
	for k in [-1, 0, 1]:
		for index in _buckets[(b + k + BUCKETS) % BUCKETS]:
			var d := _pos[index] - p
			var rad := _radius[index]
			var dist2 := d.length_squared()
			if dist2 >= rad * rad:
				continue
			var dist := sqrt(dist2)
			var att := 1.0 - dist / rad
			var lam := 1.0 if dist < 0.01 else clampf(n.dot(d / dist) * 0.7 + 0.3, 0.0, 1.0)
			light += _color[index] * (att * att * lam)
	return light


## Cor final de uma face: cor-base × luz, limitada a 1.
func shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var l := light_at(p, n)
	return Color(minf(base.r * l.r, 1.0), minf(base.g * l.g, 1.0), minf(base.b * l.b, 1.0), base.a)


func _bucket(p: Vector3) -> int:
	var a := fposmod(atan2(p.z, p.x), TAU)
	return int(a / TAU * BUCKETS) % BUCKETS
