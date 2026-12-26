class_name ClimbGlow
extends Node
## As setas da parede de subir acendem até a altura que a velocidade do jogador segura, e um sopro marca a
## subida e a descida. Nada na tela: a parede fala por si (ADR-173).

var sim: BikeSim
var _up := false


func _process(_delta: float) -> void:
	if sim == null:
		return
	ClimbWall.show_reach(sim)
	if (sim.on_wall() > 0.6) != _up:
		_up = not _up
		Sfx.play(self, &"whoosh", -12.0, 0.85 if _up else 0.65)
