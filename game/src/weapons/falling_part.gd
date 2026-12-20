extends Node3D
## Peça solta caindo com gravidade e girando, que some depois de um tempo (pente vazio, ADR-48).

var velocity := Vector3(0.4, -1.0, 0.6)
var spin := Vector3(6.0, 2.0, 4.0)
var life := 1.2


func _process(delta: float) -> void:
	velocity.y -= 9.8 * delta
	position += velocity * delta
	rotation += spin * delta
	life -= delta
	if life <= 0.0:
		queue_free()
