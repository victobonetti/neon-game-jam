class_name BikeIntent
extends RefCounted
## O que o controlador (jogador, bot ou teste) quer fazer neste tick (ADR-12, ADR-18).

var throttle: float = 0.0  ## 0 a 1
var brake: float = 0.0  ## 0 a 1
var steer: float = 0.0  ## −1 (esquerda) a 1 (direita), relativo ao piloto


func _init(p_throttle: float = 0.0, p_brake: float = 0.0, p_steer: float = 0.0) -> void:
	throttle = p_throttle
	brake = p_brake
	steer = p_steer
