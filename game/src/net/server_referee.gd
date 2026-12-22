extends "res://src/joust/joust_referee.gd"
## O árbitro do PvP, no servidor (ADR-76): as mesmas regras de toda luta. Não fica na árvore: a
## sala chama `step` no relógio da partida. Sem câmera lenta, sem hit-stop, sem previsão para a HUD.


func _predict_player() -> void:
	pass


func toggle_slow() -> void:
	pass
