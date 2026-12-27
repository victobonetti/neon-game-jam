class_name MobilityTrials
extends RefCounted
## Os testes da página 11 do guia da Véspera, rodados na conta (ADR-179): a moto parte sozinha, sem tela, e cada
## ajuste ganha os números dele na hora.

const DT := 1.0 / 120.0


## [{name, how, guide, got}], na ordem do guia.
static func run(tune: MobilityTune) -> Array[Dictionary]:
	if tune.scheme == MobilityTune.HOVER:
		return _hover(tune)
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


## No PLANADOR a pergunta é outra: com que rapidez ele sai para o lado. Ao lado, a moto de hoje no mesmo teste.
static func _hover(tune: MobilityTune) -> Array[Dictionary]:
	var now := MobilityTune.profile(MobilityTune.NOW)
	var out: Array[Dictionary] = []
	for t: float in [0.5, 1.0]:
		out.append({"name": "ARRANCADA %s s" % String.num(t).trim_suffix(".0").replace(".", ","), "guide": _kmh(_launched(now, t)), "got": _kmh(_launched(tune, t))})
	for t: float in [0.2, 0.4, 0.8]:
		out.append({"name": "SAIR PARA O LADO EM %s s" % String.num(t).replace(".", ","), "guide": _metres(sidestep(now, t)), "got": _metres(sidestep(tune, t))})
	out.append({"name": "TROCAR DE LADO", "guide": _sec(time_to_swap(now)), "got": _sec(time_to_swap(tune))})
	var sim := _launched(tune, 1.0)
	_run(sim, Vector2.ZERO, 0.5)
	var old := _launched(now, 1.0)
	_run(old, Vector2.ZERO, 0.5)
	out.append({"name": "SOLTAR POR 0,5 s", "guide": _kmh(old), "got": _kmh(sim)})
	out.append({"name": "IMPULSO", "guide": "não tem", "got": ("%s s, %.1f m" % [String.num(tune.num(&"dash_time"), 3), tune.num(&"dash")]).replace(".", ",")})
	return out


## m para a direita, `seconds` depois de apertar D na moto lançada por 1 s.
static func sidestep(tune: MobilityTune, seconds: float) -> float:
	var sim := _launched(tune, 1.0)
	_run(sim, Vector2.ONE, seconds)
	return sim.pos.x


## s entre trocar A por D e ela começar a andar para a direita.
static func time_to_swap(tune: MobilityTune) -> float:
	var sim := _launched(tune, 1.0)
	_run(sim, Vector2(-1.0, 1.0), 0.5)
	var t := 0.0
	while sim.vel.x < 0.0 and t < 5.0:
		sim.step(Vector2.ONE, 0.0, false, false, DT)
		t += DT
	return t


static func _metres(d: float) -> String:
	return ("%.1f m" % d).replace(".", ",")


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
