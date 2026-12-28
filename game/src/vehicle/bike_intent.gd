class_name BikeIntent
extends RefCounted
## O que o controlador (jogador, bot ou teste) quer fazer neste tick (ADR-12, ADR-18).

var throttle: float = 0.0  ## 0 a 1
var brake: float = 0.0  ## 0 a 1
var steer: float = 0.0  ## −1 (esquerda) a 1 (direita), relativo ao piloto
var dash: bool = false  ## esquiva (só neste tick, ADR-182): para o lado do WASD, ou para a frente
var burst: bool = false  ## segurando a esquiva: turbo, que gasta a carga aos poucos (ADR-185)
var lock: bool = false  ## travar ou soltar a mira num rival (só neste tick, ADR-182)
var aim_side: float = 0.0  ## lança para os lados à mão: −1 esquerda, +1 direita (ADR-33)
## Modo mouse (ADR-34): o mouse gira a câmera e a lança aponta para onde se olha.
var free_aim: bool = false
var look: Vector2 = Vector2.ZERO  ## rad acumulados neste tick: x = guinada (positivo = esquerda), y = arfagem (positivo = cima)
var attack: bool = false  ## clique esquerdo seguro: lança baixada
var thrust: bool = false  ## clique esquerdo rápido: estocada (só neste tick)
var shield: bool = false  ## clique direito: aura
var swap: bool = false  ## troca para a próxima arma (só neste tick, ADR-46/54)
var swap_dir: int = 1  ## +1 próxima, −1 anterior (roda do mouse para baixo)
var select: int = -1  ## escolhe pela tecla: 0 primária, 1 secundária, 2 pesada (só neste tick, ADR-73)
var select_pos: int = -1  ## escolhe pela posição na barra (botões do celular), só neste tick
var aim: float = 0.0  ## altura da lança: −1 moto, 0 peito, +1 capacete (ADR-31)


func _init(p_throttle: float = 0.0, p_brake: float = 0.0, p_steer: float = 0.0) -> void:
	throttle = p_throttle
	brake = p_brake
	steer = p_steer


## O WASD como um direcional: x = direita, y = frente.
func stick() -> Vector2:
	return Vector2(clampf(steer, -1.0, 1.0), clampf(throttle - brake, -1.0, 1.0))
