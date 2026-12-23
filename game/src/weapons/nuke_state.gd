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
	if track.field != null and t.y < -track.half_width:
		return Vector3(p.x, track.field.height(p.x, p.z), p.z)
	return track.to_world(t.x, clampf(t.y, -track.half_width, track.half_width))
