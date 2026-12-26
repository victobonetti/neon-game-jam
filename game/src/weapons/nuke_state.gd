class_name NukeState
extends RefCounted
## O botão da NUKE (ADR-92): quantas bombas restam e onde o círculo da mira cai.

const REACH_MIN := 20.0  ## m à frente: olhando para baixo
const REACH := 48.0  ## olhando reto
const REACH_MAX := 100.0  ## olhando para cima

var charges := 1
var cooldown := 0.0


func refill(rules: JoustRules) -> void:
	charges = rules.nuke_start
	cooldown = 0.0


func can_fire() -> bool:
	return charges > 0 and cooldown <= 0.0


func fire(rules: JoustRules) -> bool:
	if not can_fire():
		return false
	charges -= 1
	cooldown = rules.nuke_cooldown
	return true


func step(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)


func add_bomb(rules: JoustRules) -> bool:
	if charges >= rules.nuke_max:
		return false
	charges += 1
	return true


## Distância do círculo pelo olhar: subir afasta, descer aproxima.
static func reach_for(pitch: float) -> float:
	return clampf(REACH * exp(pitch * 2.8), REACH_MIN, REACH_MAX)


## O ponto do chão embaixo de `p`, sempre dentro da arena (pista ou platô).
static func ground(track: RingTrack, p: Vector3) -> Vector3:
	var t := track.project(p)
	if track.walled and t.y < -track.half_width:
		var in_tunnel := track.field.confine(p, 1.0)  # a bomba fura o teto, mas só há chão nos túneis (ADR-164)
		return Vector3(in_tunnel.x, 0.0, in_tunnel.z)
	if track.field != null and t.y < -track.half_width and (not track.closed_middle() or track.field.solid(p.x, p.z)):
		return Vector3(p.x, track.field.height(p.x, p.z), p.z)
	return track.to_world(t.x, clampf(t.y, -track.half_width, track.half_width))


## Ponto do chão a `r` m de `center`, no rumo `a` (rad). Na fita torcida (ADR-103) o círculo se deita no asfalto.
static func around(track: RingTrack, center: Vector3, a: float, r: float) -> Vector3:
	if track.twisted:
		var t := track.project(center)
		return track.to_world(t.x + cos(a) * r, clampf(t.y + sin(a) * r, -track.half_width, track.half_width))
	return ground(track, center + Vector3(cos(a), 0.0, sin(a)) * r)


## "Para cima" do chão em `p`.
static func up(track: RingTrack, p: Vector3) -> Vector3:
	return track.up_at(track.project(p).x) if track.twisted else Vector3.UP
