extends "res://src/joust/joust_referee.gd"
## O árbitro do jogo online, no servidor (ADR-76): as mesmas regras de toda luta. Não fica na
## árvore: a sala chama `step` no relógio da partida. A câmera lenta é da sala (ADR-81). Sem hit-stop, sem previsão
## para a HUD. Vale para qualquer número de jogadores e equipes (ADR-78), e conta o dano de cada um.

signal charged(index: int, amount: float)  ## carga de skill ganha num acerto ou aparada (ADR-97)

var slow_by := -1  ## de quem é a câmera lenta de agora
var dealt := {}  ## lutador → dano que causou em adversários


func _init() -> void:
	_online = true


func _predict_player() -> void:
	pass


func use_skill() -> void:
	pass


func _gain(index: int, amount: float) -> void:
	if amount > 0.0:
		charged.emit(index, amount)


func _slowed_by(owner: int) -> bool:
	return owner == slow_by


func _hurt(index: int, owner: int, rider_damage: float, machine_damage: float, kind: StringName, by: StringName = &"", from: Vector3 = Vector3.INF) -> void:
	var f := fighters[index]
	var before := maxf(0.0, f.rider) + maxf(0.0, f.machine)
	super(index, owner, rider_damage, machine_damage, kind, by, from)
	if owner >= 0 and not allied(owner, index):
		dealt[owner] = float(dealt.get(owner, 0.0)) + maxf(0.0, before - maxf(0.0, f.rider) - maxf(0.0, f.machine))


## Acaba quando só há um lado de pé (ou nenhum).
func _is_over() -> bool:
	var first := -1
	for i in fighters.size():
		if fighters[i].down:
			continue
		if first < 0:
			first = i
		elif not allied(first, i):
			return false
	return true
