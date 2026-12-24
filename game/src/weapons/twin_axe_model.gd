extends "res://src/weapons/void_axe_model.gd"
## Machado do Antípoda (ADR-115): o Machado do Vazio de duas lâminas, azul e do tamanho de um poste.

const BLUE := Color(0.12, 0.48, 1.0)
const SIZE := 1.7  ## vezes o do jogador


func _init() -> void:
	tint = BLUE
	twin = true


## `reach`: m da mão à ponta, já no tamanho do robô.
func set_reach(reach: float) -> void:
	length = reach / SIZE


func pose(hand: Vector3, dir: Vector3) -> void:
	transform = Transform3D(grip_basis(dir).scaled_local(Vector3.ONE * SIZE), hand)
