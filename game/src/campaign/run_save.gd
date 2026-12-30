class_name RunSave
extends RefCounted
## A corrida do roguelike guardada no aparelho (ADR-134). Grava no começo de cada luta e com as cartas na
## mesa; cair ou vencer apaga. Sair no meio de uma luta volta ao começo dela.

const FORMAT := 1
const FIELDS := ["skill", "level", "seed_value", "rider", "machine", "taken", "weapons", "cards", "rerolled", "dealt"]

static var path := "user://corrida.cfg"


static func store(run: CampaignRun) -> void:
	var file := ConfigFile.new()
	file.set_value("run", "format", FORMAT)
	file.set_value("run", "fights", CampaignRun.LEVEL_COUNT)
	for key: String in FIELDS:
		file.set_value("run", key, run.get(key))
	# Só o nome da carta: o que ela faz é o da versão do jogo que está rodando.
	file.set_value("run", "cards", run.cards.map(func(c: Dictionary) -> Dictionary:
		return {"weapon_id": c.weapon_id} if c.has("weapon_id") else {"id": c.id}))
	file.set_value("run", "bike", run.bike)
	file.set_value("run", "shown", run.shown)
	file.set_value("run", "hands", run.hands)
	file.set_value("run", "hands_total", run.hands_total)
	file.set_value("run", "stats", run.stats)
	file.set_value("run", "rng", [run.rng.seed, run.rng.state])
	var rare := []
	for i in run.levels.size():
		if str(run.levels[i].code).begins_with("SAHUR"):  # pedido por código; o sorteado a semente refaz
			rare.append(i)
	file.set_value("run", "sahur", rare)
	file.save(path)


static func clear() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## A corrida guardada, ou null se não há ou não dá para ler.
static func read() -> CampaignRun:
	var file := ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load(path) != OK or file.get_value("run", "format", 0) != FORMAT:
		return null
	for key: String in FIELDS + ["stats", "rng", "sahur"]:
		if not file.has_section_key("run", key):
			return null
	var run := CampaignRun.new()
	run.skill = StringName(str(file.get_value("run", "skill")))
	if not SkillCatalog.DATA.has(run.skill):
		run.skill = SkillCatalog.TEMPO
	run.bike = BikeCatalog.clean(file.get_value("run", "bike", ""))  # sem ela, corrida de antes da ADR-189
	run.level = clampi(int(file.get_value("run", "level")), 0, CampaignRun.LEVEL_COUNT - 1)
	if run.level >= 12 and not file.has_section_key("run", "fights"):  # de quando eram 16 lutas: a LINHA ZERO entrou antes
		run.level += CampaignRun.PER_MAP
	run.seed_value = int(file.get_value("run", "seed_value"))
	run.levels = CampaignRun.generate(run.seed_value)
	for i: int in file.get_value("run", "sahur"):
		run.make_sahur(clampi(i, 0, run.levels.size() - 1))
	# O que não existe mais nesta versão fica de fora.
	for id in file.get_value("run", "taken"):
		if not UpgradeCatalog.find(id).is_empty():
			run.taken.append(StringName(id))
	run.weapons.clear()
	for id in file.get_value("run", "weapons"):
		if WeaponCatalog.DATA.has(StringName(id)):
			run.weapons.append(StringName(id))
	if run.weapons.is_empty():
		run.weapons.append(WeaponCatalog.LANCE)
	if run.weapon_in(WeaponCatalog.LIGHT) == &"":  # corrida de antes do ADR-140: as cartas não dão mais secundária
		run.weapons.append(SkillCatalog.kit_of(run.skill)[1])
	var stats: Dictionary = file.get_value("run", "stats")
	for key: String in run.stats:
		if stats.has(key):
			run.stats[key] = stats[key]
	run.rider = clampf(float(file.get_value("run", "rider")), 1.0, run.stats.max_rider)
	run.machine = clampf(float(file.get_value("run", "machine")), 1.0, run.stats.max_machine)
	run.dealt = float(file.get_value("run", "dealt"))
	var dice: Array = file.get_value("run", "rng")
	run.rng.seed = dice[0]
	run.rng.state = dice[1]
	run.hands.assign(file.get_value("run", "hands", []))
	run.hands_total = int(file.get_value("run", "hands_total", run.hands.size()))
	_read_cards(run, file.get_value("run", "cards"), file.get_value("run", "rerolled"))
	run.shown.assign(file.get_value("run", "shown", []))
	return run


static func _read_cards(run: CampaignRun, saved: Array, rerolled: Array) -> void:
	for i in saved.size():
		var card: Dictionary = saved[i]
		if card.has("weapon_id"):
			if not WeaponCatalog.DATA.has(card.weapon_id):
				continue
		else:
			card = UpgradeCatalog.find(card.get("id", &""))
			if card.is_empty():
				continue
		run.cards.append(card)
		run.rerolled.append(i < rerolled.size() and bool(rerolled[i]))
	if run.cards.is_empty() and not saved.is_empty():
		run.deal()  # todas as cartas sumiram do jogo: outra mão, para não perder a rodada
