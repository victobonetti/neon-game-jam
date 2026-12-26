class_name AvessoBrain
extends RivalBrain
## O jeito de lutar d'O AVESSO (ADR-168). Ele nunca dá meia-volta nem para por conta própria: quem o tira do lugar
## é o mergulho (`avesso_boss.gd`). Aqui, o que ele faz na pista entre um mergulho e outro.

enum Act { CHARGE, COMBO, GUNS, FALLEN }

const SIDE := 2.4  ## m ao seu lado: a lâmina, à esquerda dele, pega
const PASSED := -7.0  ## m depois de cruzar: a investida acabou
const COMBO_TIME := 4.2  ## s tentando emparelhar
const GUNS_TIME := 3.4
const EXTRA := 30.0  ## m/s a mais que você na perseguição

var act := Act.CHARGE
var act_time := 0.0
var done := false  ## o ataque acabou: hora de mergulhar
var cuts_left := 0
var line := NAN  ## lateral travada na investida
var fall_time := 2.0  ## s caído depois de aparado


func begin(next: int, cuts: int = 3) -> void:
	act = next as Act
	act_time = 0.0
	done = false
	cuts_left = cuts
	line = NAN
	lance_down = false


func think(dt: float) -> BikeIntent:
	_intent.throttle = 0.0
	_intent.brake = 0.0
	_intent.steer = 0.0
	shield_up = false
	if hold or target == null:
		return _intent
	act_time += dt
	var ahead := along_distance(me, target)
	match act:
		Act.CHARGE:
			# Segue a sua linha até perto; daí em diante, reto: sair de lado no fim escapa.
			if ahead > 16.0 or is_nan(line):
				line = target.x + me.direction * SIDE
			_cruise(line)
			_intent.throttle = 1.0
			lance_down = ahead > -2.0 and ahead < 60.0
			done = ahead < PASSED or act_time > 6.0
		Act.COMBO:
			_cruise(target.x + me.direction * SIDE)
			_pace(target.speed + clampf((ahead - 0.6) * 1.8, -14.0, EXTRA))
			done = (cuts_left <= 0 and act_time > 0.4) or act_time > COMBO_TIME
		Act.GUNS:
			_cruise(0.0)
			_pace(26.0)
			done = act_time > GUNS_TIME
		Act.FALLEN:
			_cruise(me.x)
			_pace(maxf(9.0, target.speed * 0.55))
			done = act_time > fall_time
	return _intent


func _pace(want: float) -> void:
	_intent.throttle = 1.0 if me.speed < want else 0.0
	_intent.brake = 0.7 if me.speed > want + 3.0 else 0.0
