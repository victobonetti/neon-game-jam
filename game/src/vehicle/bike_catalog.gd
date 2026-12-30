class_name BikeCatalog
extends RefCounted
## As motos do jogador (ADR-189): uma por partida, escolhida depois da classe. A LEÃO é a moto de sempre, sem mudar
## nada; as outras ganham num ponto e pagam em outro. Todos os números moram aqui.
## `bike`: números da moto (BikeStats); `stats`: do piloto (CampaignRun.stats); os dois como nas melhorias, sempre
## multiplicando, porque a vida de partida muda com o modo.

const LEAO := &"leao"
const ESTRELA := &"estrela"
const JAVALI := &"javali"
const IDS: Array[StringName] = [LEAO, ESTRELA, JAVALI]
const SETTINGS_PATH := SkillCatalog.SETTINGS_PATH

const DATA := {
	LEAO: {"name": "LEÃO", "kind": "EQUILIBRADA", "frame": MechBike.Frame.LEAO, "color": Color(1.0, 0.45, 0.36),
		"desc": "Quatro turbinas e nenhum ponto fraco. Boa para tudo.", "bike": [], "stats": []},
	ESTRELA: {"name": "ESTRELA", "kind": "VELOZ", "frame": MechBike.Frame.ESTRELA, "color": Color(0.5, 0.78, 1.0),
		"desc": "Corre mais e o turbo dura mais. Demora a embalar e aguenta menos.",
		"bike": [["max_speed", "*", 1.07], ["burst_time", "*", 1.25], ["acceleration", "*", 0.93]],
		"stats": [["max_machine", "*", 0.9], ["max_rider", "*", 0.95]]},
	JAVALI: {"name": "JAVALI", "kind": "BLINDADA", "frame": MechBike.Frame.JAVALI, "color": Color(1.0, 0.7, 0.28),
		"desc": "Arranca forte e aguenta mais. Corre menos e a esquiva demora.",
		"bike": [["acceleration", "*", 1.12], ["max_speed", "*", 0.94], ["dash_wait", "*", 1.2]],
		"stats": [["max_machine", "*", 1.2], ["max_rider", "*", 1.05]]},
}
## A que combina com cada classe: quem para o tempo atira, o Fantasma atravessa, o Pulso briga de perto.
const FOR_CLASS := {SkillCatalog.TEMPO: LEAO, SkillCatalog.FANTASMA: ESTRELA, SkillCatalog.PULSO: JAVALI}

static var chosen := _load()


static func clean(id: Variant) -> StringName:
	var name := StringName(str(id).left(20))
	return name if DATA.has(name) else LEAO


static func name_of(id: StringName) -> String:
	return DATA[clean(id)].name


static func choose(id: StringName) -> void:
	chosen = clean(id)
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("bike", "chosen", str(chosen))
	config.save(SETTINGS_PATH)


static func _load() -> StringName:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	return clean(config.get_value("bike", "chosen", str(LEAO)))


## A recomendada da classe na frente.
static func best_first(skill: StringName) -> Array[StringName]:
	var out: Array[StringName] = [FOR_CLASS[SkillCatalog.clean(skill)]]
	for id in IDS:
		if not out.has(id):
			out.append(id)
	return out


## As cores de `palette` no chassi desta moto.
static func dress(palette: Dictionary, id: StringName) -> Dictionary:
	var out := palette.duplicate()
	out["frame"] = DATA[clean(id)].frame
	return out


static func tune(target: BikeStats, id: StringName) -> void:
	for m: Array in DATA[clean(id)].bike:
		target.set(m[0], WeaponStats.apply_op(target.get(m[0]), m[1], m[2]))


static func toughen(stats: Dictionary, id: StringName) -> void:
	for m: Array in DATA[clean(id)].stats:
		stats[m[0]] = WeaponStats.apply_op(stats[m[0]], m[1], m[2])


## As fichas: rótulo, texto, `part` (0 a 1, barra) e `mark`, onde está a LEÃO. `run`: o modo que vem aí, pela vida.
static func lines(id: StringName, run: CampaignRun) -> Array[Dictionary]:
	var base := BikeStats.new()
	var own := BikeStats.new()
	tune(own, id)
	var life := run.fresh_stats()
	var tough := life.duplicate()
	toughen(tough, id)
	var out: Array[Dictionary] = []
	for row: Array in [
		["Velocidade", own.max_speed / base.max_speed, "%d km/h" % roundi(own.max_speed * 3.6)],
		["Aceleração", own.acceleration / base.acceleration, "%d%%" % roundi(100.0 * own.acceleration / base.acceleration)],
		["Turbo", own.burst_time / base.burst_time, "%s s" % _comma(own.burst_time)],
		["Esquiva", base.dash_wait / own.dash_wait, "a cada %s s" % _comma(own.dash_wait)],
		["Vida moto", tough.max_machine / life.max_machine, str(roundi(tough.max_machine))],
		["Vida piloto", tough.max_rider / life.max_rider, str(roundi(tough.max_rider))],
	]:
		out.append({"label": row[0], "ratio": row[1], "text": row[2], "part": _part(row[1]), "mark": _part(1.0)})
	return out


## As diferenças são pequenas: a barra vai de 70% a 130%.
static func _part(ratio: float) -> float:
	return clampf((ratio - 0.7) / 0.6, 0.0, 1.0)


static func _comma(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")
