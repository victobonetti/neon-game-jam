class_name ServerSim
extends BikeSim
## A moto de um jogador vista pelo servidor (ADR-76): o movimento vem das fotos do cliente, e os
## trancos que o árbitro dá aqui (golpe, choque, explosão) ficam anotados em `kicks` para o dono
## da moto aplicar na simulação dele.

var kicks: Array[Array] = []
var recording := false


func apply_impact(push_x: float, wobble_amount: float, stagger_time: float, speed_keep: float = 1.0) -> void:
	super(push_x, wobble_amount, stagger_time, speed_keep)
	if recording:
		kicks.append(["i", push_x, wobble_amount, stagger_time, speed_keep])


func blast(push: Vector3) -> void:
	super(push)
	if recording:
		kicks.append(["b", push.x, push.y, push.z])
