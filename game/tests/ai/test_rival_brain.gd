extends "res://tests/test_case.gd"
## Bot do M2: encontra o jogador de frente, alinha pela esquerda e volta para outro encontro.

const DT := 1.0 / 120.0


func _setup() -> Array:
	var track := RingTrack.new()
	var stats := BikeStats.new()
	var player := BikeSim.new(stats, track)
	player.x = -2.0
	var rival := BikeSim.new(stats, track)
	rival.s = track.length() * 0.5
	rival.direction = -1
	rival.speed = 30.0
	var brain := RivalBrain.new(rival, player, JoustRules.new(), 3)
	return [player, rival, brain]


func test_lines_up_to_pass_player_on_its_left_within_reach() -> void:
	var setup := _setup()
	var player: BikeSim = setup[0]
	var rival: BikeSim = setup[1]
	var brain: RivalBrain = setup[2]
	var rules := JoustRules.new()
	var crossed := false
	var lateral := 0.0
	var last := RivalBrain.along_distance(rival, player)
	for i in 120 * 20:
		player.speed = 30.0
		player.step(BikeIntent.new(), DT)
		rival.step(brain.think(DT), DT)
		var now := RivalBrain.along_distance(rival, player)
		if last > 0.0 and now <= 0.0 and absf(now) < 10.0:
			# Esquerda do rival = −x no sentido dele.
			lateral = (player.x - rival.x) * -rival.direction
			crossed = true
			break
		last = now
	assert_true(crossed, "os dois se cruzam de frente")
	assert_true(absf(lateral - rules.ideal_distance) < brain.line_error + 0.25,
			"jogador passa à esquerda do rival, perto da linha ideal (%.2f m)" % lateral)
	assert_true(brain.decided, "escolheu o plano antes do contato")


func test_turns_around_after_crossing_for_another_encounter() -> void:
	var setup := _setup()
	var player: BikeSim = setup[0]
	var rival: BikeSim = setup[1]
	var brain: RivalBrain = setup[2]
	var turned := false
	for i in 120 * 30:
		player.speed = 30.0
		player.step(BikeIntent.new(), DT)
		rival.step(brain.think(DT), DT)
		if rival.direction == player.direction:
			turned = true
		if turned and rival.direction != player.direction:
			break
	assert_true(turned, "fez meia-volta depois do cruzamento")
	assert_true(rival.direction != player.direction, "voltou a ficar de frente para o jogador")
