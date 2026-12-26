class_name MetroField
extends SerraField
## Os dois túneis em cruz da LINHA ZERO (ADR-164) e a estação abandonada onde eles se encontram. Aqui a moto
## anda solta, como no platô da Serra, mas o chão é liso, não há fenda e as paredes seguram.
## Os túneis ficam a 45° dos eixos: as largadas caem sempre entre duas bocas.

const HALF := 4.0  ## m: meia largura do túnel
const FLARE := 7.5  ## m a mais de cada lado na boca: é a curva de quem entra
const FLARE_RUN := 15.0  ## m que a boca leva para afunilar
const STATION := 17.0  ## m: raio da estação
const PILLAR_R := 0.8
const PILLAR_AT := 10.5  ## m do centro
const TUNNELS := 4  ## bocas

var _rim: float  ## raio da borda de dentro do corredor


func _init(p_track: RingTrack) -> void:
	super(p_track)
	_rim = p_track.radius - p_track.half_width


## Direção da boca `k`, saindo do centro.
static func way(k: int) -> Vector3:
	var a := PI * 0.25 + PI * 0.5 * k
	return Vector3(cos(a), 0.0, sin(a))


static func pillar(k: int) -> Vector2:
	var a := PI * 0.5 * k
	return Vector2(cos(a), sin(a)) * PILLAR_AT


## A boca mais perto do ponto.
static func arm_of(x: float, z: float) -> int:
	return posmod(floori(atan2(z, x) / (PI * 0.5)), TUNNELS)


## Meia largura do túnel a `r` m do centro.
func half_at(r: float) -> float:
	var k := clampf(1.0 - (_rim - r) / FLARE_RUN, 0.0, 1.0)
	return HALF + FLARE * k * k


## `s` do meio da boca `k`.
func mouth_s(k: int) -> float:
	var w := way(k)
	return track.project(w * _rim).x


func is_open(x: float, z: float, margin: float) -> bool:
	var r := Vector2(x, z).length()
	if r < STATION - margin:
		for k in 4:
			if Vector2(x, z).distance_to(pillar(k)) < PILLAR_R + margin:
				return false
		return true
	var w := way(arm_of(x, z))
	return absf(x * -w.z + z * w.x) <= half_at(r) - margin


## O ponto livre mais perto de `p`, a `margin` m das paredes e das colunas.
func confine(p: Vector3, margin: float) -> Vector3:
	var flat := Vector2(p.x, p.z)
	if is_open(p.x, p.z, margin):
		return p
	var r := flat.length()
	if r < STATION - margin:
		for k in 4:
			var from := flat - pillar(k)
			if from.length() < PILLAR_R + margin:
				flat = pillar(k) + (from.normalized() if from.length() > 0.01 else Vector2.RIGHT) * (PILLAR_R + margin)
		return Vector3(flat.x, p.y, flat.y)
	var w := way(arm_of(p.x, p.z))
	var side := Vector2(-w.z, w.x)
	var off := flat.dot(side)
	var room := half_at(r) - margin
	var in_tunnel := flat + side * (clampf(off, -room, room) - off)
	var in_station := flat.normalized() * (STATION - margin)
	var best := in_tunnel if in_tunnel.distance_to(flat) <= in_station.distance_to(flat) else in_station
	return Vector3(best.x, p.y, best.y)


func guarded(s: float) -> bool:
	var p := track.to_world(s, inner)
	return not is_open(p.x, p.z, 0.8)


func top_speed() -> float:
	return INF


# --- Nada de neve, crista ou fenda ---------------------------------------------------------------

func solid(_x: float, _z: float) -> bool:
	return true


func height(_x: float, _z: float) -> float:
	return 0.0


func normal(_x: float, _z: float) -> Vector3:
	return Vector3.UP


func gap_distance(_x: float, _z: float) -> float:
	return INF


func kick(_x: float, _z: float) -> float:
	return 0.0
