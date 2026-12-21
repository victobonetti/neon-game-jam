class_name HitZones
extends RefCounted
## Zonas de acerto do conjunto piloto + moto, no espaço da moto (ADR-27).
## Origem no chão, −Z à frente, +X à direita. Valem para o jogador e para o rival.

enum Zone { NONE, HELMET, CHEST, ARM, BIKE, WHEEL }

const HELMET_CENTER := Vector3(0.0, 1.55, -0.08)
const HELMET_RADIUS := 0.17
## Caixas: [zona, centro, meia-extensão]. A ordem desempata acertos no mesmo instante.
const BOXES := [
	[Zone.CHEST, Vector3(0.0, 1.22, 0.0), Vector3(0.21, 0.2, 0.15)],
	[Zone.ARM, Vector3(-0.3, 1.15, -0.15), Vector3(0.1, 0.2, 0.25)],
	[Zone.ARM, Vector3(0.3, 1.15, -0.15), Vector3(0.1, 0.2, 0.25)],
	[Zone.WHEEL, Vector3(0.0, 0.32, -0.72), Vector3(0.1, 0.32, 0.32)],
	[Zone.WHEEL, Vector3(0.0, 0.32, 0.72), Vector3(0.1, 0.32, 0.32)],
	[Zone.BIKE, Vector3(0.0, 0.72, 0.0), Vector3(0.27, 0.3, 0.95)],
]


## Primeira zona atravessada pelo segmento a→b (espaço da moto). Devolve [zona, t] com t em 0..1.
## `grow` (m) engorda todas as zonas: a ajuda do celular para os golpes do jogador (ADR-58).
static func first_hit(a: Vector3, b: Vector3, grow: float = 0.0) -> Array:
	var best_zone := Zone.NONE
	var best_t := INF
	var t_helmet := _segment_sphere(a, b, HELMET_CENTER, HELMET_RADIUS + grow)
	if t_helmet < best_t:
		best_t = t_helmet
		best_zone = Zone.HELMET
	for entry: Array in BOXES:
		var t := _segment_box(a, b, entry[1], (entry[2] as Vector3) + Vector3.ONE * grow)
		if t < best_t - 0.0001:
			best_t = t
			best_zone = entry[0]
	return [best_zone, best_t if best_zone != Zone.NONE else -1.0]


## Zona sob um ponto (ou NONE).
static func zone_at(p: Vector3) -> int:
	if p.distance_to(HELMET_CENTER) <= HELMET_RADIUS:
		return Zone.HELMET
	for entry: Array in BOXES:
		var d: Vector3 = (p - entry[1]).abs()
		var h: Vector3 = entry[2]
		if d.x <= h.x and d.y <= h.y and d.z <= h.z:
			return entry[0]
	return Zone.NONE


static func _segment_sphere(a: Vector3, b: Vector3, c: Vector3, r: float) -> float:
	var d := b - a
	var f := a - c
	var qa := d.dot(d)
	if qa < 1e-9:
		return 0.0 if f.length() <= r else INF
	var qb := 2.0 * f.dot(d)
	var qc := f.dot(f) - r * r
	if qc <= 0.0:
		return 0.0
	var disc := qb * qb - 4.0 * qa * qc
	if disc < 0.0:
		return INF
	var t := (-qb - sqrt(disc)) / (2.0 * qa)
	return t if t >= 0.0 and t <= 1.0 else INF


## Método das placas: menor t em 0..1 em que o segmento entra na caixa.
static func _segment_box(a: Vector3, b: Vector3, center: Vector3, half: Vector3) -> float:
	var lo := center - half
	var hi := center + half
	var d := b - a
	var t_min := 0.0
	var t_max := 1.0
	for axis in 3:
		if absf(d[axis]) < 1e-9:
			if a[axis] < lo[axis] or a[axis] > hi[axis]:
				return INF
		else:
			var t1 := (lo[axis] - a[axis]) / d[axis]
			var t2 := (hi[axis] - a[axis]) / d[axis]
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return INF
	return t_min
