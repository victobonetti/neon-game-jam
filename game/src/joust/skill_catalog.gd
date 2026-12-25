class_name SkillCatalog
extends RefCounted
## As três skills (ADR-97): uma por partida, escolhida antes de começar, com a mesma recarga no
## roguelike e no online. Enche com o tempo, acertando e aparando; cheia, um botão gasta tudo.
## Cada uma é uma classe, com o kit com que se começa (ADR-139). Todos os números moram aqui. As melhorias de cada uma estão no UpgradeCatalog (`skill`).

const TEMPO := &"tempo"  ## parada de tempo: o mundo quase para
const FANTASMA := &"fantasma"  ## você mais rápido, intocável e batendo mais forte (ADR-138)
const PULSO := &"pulso"  ## onda que quase para as motos de quem está perto e derruba a guarda (ADR-138)
const IDS: Array[StringName] = [TEMPO, FANTASMA, PULSO]

const START_CHARGE := 0.5  ## carga no começo de cada luta
const SETTINGS_PATH := "user://settings.cfg"

## `recharge`: s (de verdade) do zero ao cheio, sem acertar ninguém.
const DATA := {
	TEMPO: {"name": "PARADA DE TEMPO", "short": "TEMPO", "recharge": 28.0, "color": Color(1.0, 0.82, 0.32),
		"kit": [WeaponCatalog.LANCE, WeaponCatalog.GUN],
		"desc": "O mundo quase para. Você mira com calma e acerta de longe.",
		"lines": [["Duração", "3 s"], ["Para todos", "sim"], ["Melhor com", "tiros"]]},
	FANTASMA: {"name": "FANTASMA", "short": "FANTASMA", "recharge": 22.0, "color": Color(0.62, 0.8, 1.0),
		"kit": [WeaponCatalog.SHIELD, WeaponCatalog.FIRE],
		"desc": "Nada te fere e você atravessa motos. Com o escudo aberto, bate nelas.",
		"lines": [["Duração", "3 s"], ["Sua velocidade", "+30%"], ["Fogo e escudo", "+40%"], ["Outras armas", "+20%"]]},
	PULSO: {"name": "PULSO", "short": "PULSO", "recharge": 18.0, "color": Color(1.0, 0.36, 0.56),
		"kit": [WeaponCatalog.SWORD, WeaponCatalog.SHOTGUN],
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

static var chosen := _load()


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


## O kit com que a classe começa: primária e secundária. O que as regras da sala barram fica de fora.
static func start_weapons(id: StringName, banned: Array[StringName] = []) -> Array[StringName]:
	var out: Array[StringName] = []
	for w: StringName in DATA[clean(id)].kit:
		if not banned.has(w):
			out.append(w)
	return out


static func color_of(id: StringName) -> Color:
	return DATA[clean(id)].color


static func recharge(id: StringName, scale: float = 1.0) -> float:
	return DATA[clean(id)].recharge * scale


static func start_charge(perks: Array) -> float:
	return 1.0 if perks.has(&"bateria") else START_CHARGE


static func slow_stretch(perks: Array) -> float:
	return 1.35 if perks.has(&"ampulheta") else 1.0


static func ghost_time(perks: Array) -> float:
	return GHOST_TIME + (1.0 if perks.has(&"vulto") else 0.0)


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
