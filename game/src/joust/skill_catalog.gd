class_name SkillCatalog
extends RefCounted
## As três skills (ADR-97): uma por partida, escolhida antes de começar, com a mesma recarga no
## roguelike e no online. Enche com o tempo, acertando e aparando; cheia, um botão gasta tudo.
## Cada uma é uma classe, com as armas que combinam com ela (ADR-139). Todos os números moram aqui. As melhorias de cada uma estão no UpgradeCatalog (`skill`).

const TEMPO := &"tempo"  ## parada de tempo: o mundo quase para
const FANTASMA := &"fantasma"  ## você mais rápido, intocável e batendo mais forte (ADR-138)
const PULSO := &"pulso"  ## onda que quase para as motos de quem está perto e derruba a guarda (ADR-138)
const IDS: Array[StringName] = [TEMPO, FANTASMA, PULSO]

const KIT_SLOTS: Array[StringName] = [WeaponCatalog.PHYSICAL, WeaponCatalog.LIGHT]  ## escolhidas antes de começar
const START_CHARGE := 0.5  ## carga no começo de cada luta
const SETTINGS_PATH := "user://settings.cfg"

## `recharge`: s (de verdade) do zero ao cheio, sem acertar ninguém.
const DATA := {
	TEMPO: {"name": "PARADA DE TEMPO", "short": "TEMPO", "recharge": 28.0, "color": Color(1.0, 0.82, 0.32),
		"kit": [WeaponCatalog.LANCE, WeaponCatalog.GUN], "heavy": WeaponCatalog.MACHINE_GUN, "why": "com o mundo parado, todo tiro tem tempo de mira.",
		"desc": "O mundo quase para. Você mira com calma e acerta de longe.",
		"lines": [["Duração", "3 s"], ["Para todos", "sim"], ["Melhor com", "tiros"]]},
	FANTASMA: {"name": "FANTASMA", "short": "FANTASMA", "recharge": 22.0, "color": Color(0.62, 0.8, 1.0),
		"kit": [WeaponCatalog.SHIELD, WeaponCatalog.FIRE], "heavy": WeaponCatalog.NUKE, "why": "no Fantasma, fogo e escudo ganham +40% de dano.",
		"desc": "Nada te fere e você atravessa motos. Com o escudo aberto, bate nelas.",
		"lines": [["Duração", "3 s"], ["Sua velocidade", "+30%"], ["Fogo e escudo", "+40%"], ["Outras armas", "+20%"]]},
	PULSO: {"name": "PULSO", "short": "PULSO", "recharge": 18.0, "color": Color(1.0, 0.36, 0.56),
		"kit": [WeaponCatalog.SWORD, WeaponCatalog.SHOTGUN], "heavy": WeaponCatalog.BAZOOKA, "why": "o Pulso prende o rival perto de você.",
		"desc": "Uma onda quase para as motos em volta. Freie e cole nelas: ainda podem atacar.",
		"lines": [["Raio", "20 m"], ["Motos deles", "-80%"], ["Lentos e sem guarda", "3 s"], ["Seu freio", "×2"]]},
}

const GHOST_TIME := 3.0
const GHOST_SPEED := 1.3  ## × a velocidade máxima
const GHOST_ACCEL := 45.0
const GHOST_TOUCH := 18.0  ## dano (piloto e moto) de quem é atravessado, com ASSOMBRAÇÃO
const GHOST_EDGE := 0.4  ## dano a mais de fogo e escudo no Fantasma e logo depois dele
const GHOST_EDGE_REST := 0.2  ## o das outras armas (ADR-139)
const GHOST_LINGER := 2.0  ## s depois dele em que o dano a mais ainda vale
const PULSE_DRAG := 0.2  ## ritmo da moto de quem o Pulso pega; os ataques seguem normais
const PULSE_DRAG_BOSS := 0.6  ## chefe resiste
const PULSE_BRAKE := 2.0  ## × o freio de quem usou, para encostar em quem ficou lento (ADR-139)
const PULSE_RADIUS := 20.0
const PULSE_TIME := 3.0  ## s lentos e sem guarda
const PULSE_SHOCK := 15.0  ## dano da onda com DESCARGA
const PULL_MAX := 14.0  ## m/s do puxão do BURACO NEGRO, que cresce com a distância
const GHOST_BURST := 9.0  ## m da VOLTA EXPLOSIVA; o dano é 0,6 do de um foguete

static var chosen := _load()
static var kits := _load_kits()  ## classe → [primária, secundária]


static func choose(id: StringName) -> void:
	if not DATA.has(id):
		return
	chosen = id
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("skill", "chosen", str(id))
	config.save(SETTINGS_PATH)


static func clean(id: Variant) -> StringName:
	var name := StringName(str(id).left(20))
	return name if DATA.has(name) else TEMPO


static func name_of(id: StringName) -> String:
	return DATA[clean(id)].name


## Primária e secundária de `raw` (o que o jogador escolheu ou o que veio pela rede), sempre válidas: o que
## faltar ou as regras da sala barrarem vira a recomendada da classe, ou outra do mesmo tipo.
static func clean_kit(id: StringName, raw: Variant = [], banned: Array[StringName] = []) -> Array[StringName]:
	var out: Array[StringName] = []
	var asked: Array = raw if raw is Array else []
	for k in KIT_SLOTS.size():
		var options: Array[StringName] = []
		if k < asked.size():
			options.append(StringName(str(asked[k]).left(20)))
		options.append(DATA[clean(id)].kit[k])
		options.append_array(WeaponCatalog.DATA.keys())
		for w in options:
			if WeaponCatalog.DATA.has(w) and WeaponCatalog.slot_of(w) == KIT_SLOTS[k] and not banned.has(w):
				out.append(w)
				break
	return out


## O kit que o jogador escolheu por último para esta classe; sem escolha, o recomendado.
static func kit_of(id: StringName) -> Array[StringName]:
	return clean_kit(id, kits.get(clean(id), []))


static func choose_kit(id: StringName, kit: Array) -> void:
	kits[clean(id)] = clean_kit(id, kit)
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("kit", str(clean(id)), kits[clean(id)].map(func(w: StringName) -> String: return str(w)))
	config.save(SETTINGS_PATH)


## A classe, as armas e a moto escolhidas, como vão para o servidor.
static func wish() -> Dictionary:
	return {"skill": str(chosen), "kit": kit_of(chosen).map(func(w: StringName) -> String: return str(w)), "bike": str(BikeCatalog.chosen)}


## As armas de uma escolha, com a recomendada da classe na frente.
static func best_first(id: StringName, list: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = list.filter(func(w: StringName) -> bool: return recommends(id, w))
	for level in range(1, WeaponCatalog.LEVELS.size() + 1):  # as outras, da mais fácil para a mais difícil (ADR-174)
		for w in list:
			if WeaponCatalog.level_of(w) == level and not out.has(w):
				out.append(w)
	return out


static func recommends(id: StringName, weapon: StringName) -> bool:
	var data: Dictionary = DATA[clean(id)]
	return data.kit.has(weapon) or data.heavy == weapon


static func color_of(id: StringName) -> Color:
	return DATA[clean(id)].color


static func recharge(id: StringName, scale: float = 1.0) -> float:
	return DATA[clean(id)].recharge * scale


static func start_charge(perks: Array) -> float:
	return 1.0 if perks.has(&"bateria") else START_CHARGE


static func slow_stretch(perks: Array) -> float:
	return (1.35 if perks.has(&"ampulheta") else 1.0) * (0.5 if perks.has(&"tempo_picado") else 1.0)


static func ghost_time(perks: Array) -> float:
	return GHOST_TIME + (1.0 if perks.has(&"vulto") else 0.0) - (1.0 if perks.has(&"estouro") else 0.0)


## Dano a mais do Fantasma. EMBOSCADA guarda o id antigo, `mundo_pesado`: está em corridas salvas.
static func ghost_edge(perks: Array, own_style: bool) -> float:
	return (GHOST_EDGE if own_style else GHOST_EDGE_REST) + (0.2 if perks.has(&"mundo_pesado") else 0.0)


static func ghost_linger(perks: Array) -> float:
	return 4.0 if perks.has(&"mundo_pesado") else GHOST_LINGER


static func pulse_radius(perks: Array) -> float:
	return PULSE_RADIUS * (1.4 if perks.has(&"onda_larga") else 1.0)


## s sem guarda. A moto fica lenta sempre só por PULSE_TIME.
static func pulse_time(perks: Array) -> float:
	return PULSE_TIME + (2.0 if perks.has(&"ponto_fraco") else 0.0)


static func pulse_mult(perks: Array) -> float:
	return 1.5 if perks.has(&"ponto_fraco") else 1.0


static func _load() -> StringName:
	var config := ConfigFile.new()
	return clean(config.get_value("skill", "chosen", TEMPO)) if config.load(SETTINGS_PATH) == OK else TEMPO


static func _load_kits() -> Dictionary:
	var out := {}
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		for id in IDS:
			if config.has_section_key("kit", str(id)):
				out[id] = clean_kit(id, config.get_value("kit", str(id)))
	return out
