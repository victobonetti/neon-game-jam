class_name Spring3
extends RefCounted
## Mola amortecida de três eixos (ADR-86): é ela que dá peso às animações. `freq` em Hz diz a pressa;
## `damping` 1 chega sem passar do ponto, menos que isso balança antes de parar.

const STEP := 1.0 / 120.0  ## passo interno: estável em qualquer taxa de quadros

var value := Vector3.ZERO
var velocity := Vector3.ZERO
var freq: float
var damping: float


func _init(p_freq: float = 4.0, p_damping: float = 0.6, start: Vector3 = Vector3.ZERO) -> void:
	freq = p_freq
	damping = p_damping
	value = start


func step(target: Vector3, dt: float) -> Vector3:
	var w := TAU * freq
	var left := minf(dt, 0.1)
	while left > 0.00001:
		var h := minf(left, STEP)
		velocity += ((target - value) * w * w - velocity * 2.0 * damping * w) * h
		value += velocity * h
		left -= h
	return value


func kick(impulse: Vector3) -> void:
	velocity += impulse


func snap(to: Vector3) -> void:
	value = to
	velocity = Vector3.ZERO
