class_name MobilityTrials
extends RefCounted
## Os testes da página 11 do guia da Véspera, rodados na conta (ADR-179): a moto parte sozinha, sem tela, e cada
## ajuste ganha os números dele na hora.

const DT := 1.0 / 120.0


## [{name, how, guide, got}], na ordem do guia.
static func run(tune: MobilityTune) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sim := _launched(tune, 0.5)
	out.append({"name": "ARRANCADA 0,5 s", "guide": "133 km/h", "got": _kmh(sim)})
	sim = _launched(tune, 1.0)
	out.append({"name": "ARRANCADA 1 s", "guide": "234 km/h", "got": _kmh(sim)})
	_run(sim, Vector2.ZERO, 0.5)
	out.append({"name": "SOLTAR POR 0,5 s", "guide": "193 km/h", "got": _kmh(sim)})
	var turn := time_to_turn(tune)
	out.append({"name": "VIRAR 85° DEPOIS DE 1 s", "guide": "0,71 s", "got": "não chega" if turn.x < 0.0 else _sec(turn.x)})
	out.append({"name": "TRAJETÓRIA ATRÁS DO NARIZ", "guide": "abre", "got": "%d°" % roundi(rad_to_deg(turn.y))})
	for hold: bool in [false, true]:
		sim = _launched(tune, 1.0)
		var before := sim.speed()
		var t := maneuver(sim, hold)
		out.append({"name": "SEGURAR ESPAÇO" if hold else "TOCAR ESPAÇO", "guide": "0,48 s, sobra 78%" if hold else "0,32 s, sobra 94%",
				"got": "%s, sobra %d%%" % [_sec(t), roundi(sim.speed() / before * 100.0)]})
	sim = MobilitySim.new(tune)
	sim.step(Vector2.RIGHT, 0.0, false, true, DT)
	var t := DT
	while sim.move == MobilitySim.Move.DASH and t < 2.0:
		sim.step(Vector2.ZERO, 0.0, false, false, DT)
		t += DT
	out.append({"name": "IMPULSO", "guide": "0,205 s, 20 EN", "got": "desligado" if tune.num(&"dash") <= 0.0 else ("%s s, %.1f m" % [String.num(tune.num(&"dash_time"), 3), absf(sim.pos.x)]).replace(".", ",")})
	return out


## Segundos até o nariz girar 85° na moto lançada por 1 s (−1: não chega em 5 s) e o maior atraso da trajetória (rad).
static func time_to_turn(tune: MobilityTune) -> Vector2:
	var sim := _launched(tune, 1.0)
	var stick := Vector2.RIGHT if tune.scheme == MobilityTune.CAMERA else Vector2(1.0, 1.0)
	var turned := 0.0
	var slip := 0.0
	for i in int(5.0 / DT):
		var was := sim.yaw
		sim.step(stick, 0.0, false, false, DT)
		turned += wrapf(sim.yaw - was, -PI, PI)
		slip = maxf(slip, absf(sim.slip()))
		if turned >= deg_to_rad(85.0):
			return Vector2((i + 1) * DT, slip)
	return Vector2(-1.0, slip)


## Um toque ou o Espaço seguro, com D apertado. Devolve quanto durou (s).
static func maneuver(sim: MobilitySim, hold: bool) -> float:
	var t := 0.0
	while t < 3.0:
		sim.step(Vector2.RIGHT, 0.0, hold or t < 0.05, false, DT)
		t += DT
		if sim.move == MobilitySim.Move.NONE:
			break
	return t


static func _launched(tune: MobilityTune, seconds: float) -> MobilitySim:
	var sim := MobilitySim.new(tune)
	_run(sim, Vector2(0.0, 1.0), seconds)
	return sim


static func _run(sim: MobilitySim, stick: Vector2, seconds: float) -> void:
	for i in roundi(seconds / DT):
		sim.step(stick, 0.0, false, false, DT)


static func _kmh(sim: MobilitySim) -> String:
	return "%d km/h" % roundi(sim.speed() * 3.6)


static func _sec(t: float) -> String:
	return ("%.2f s" % t).replace(".", ",")
