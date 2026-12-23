class_name SkillCatalog
extends RefCounted
## As três skills (ADR-97): uma por partida, escolhida antes de começar, com a mesma recarga no
## roguelike e no online. Enche com o tempo, acertando e aparando; cheia, um botão gasta tudo.
## Todos os números moram aqui. As melhorias de cada uma estão no UpgradeCatalog (`skill`).

const TEMPO := &"tempo"  ## parada de tempo: o mundo quase para
const FANTASMA := &"fantasma"  ## os outros lentos; você mais rápido e intocável
const PULSO := &"pulso"  ## onda que derruba a guarda e abre a defesa de quem está perto
const IDS: Array[StringName] = [TEMPO, FANTASMA, PULSO]

const START_CHARGE := 0.5  ## carga no começo de cada luta
const SETTINGS_PATH := "user://settings.cfg"

## `recharge`: s (de verdade) do zero ao cheio, sem acertar ninguém.
const DATA := {
	TEMPO: {"name": "PARADA DE TEMPO", "short": "TEMPO", "recharge": 28.0, "color": Color(1.0, 0.82, 0.32),
		"desc": "O mundo quase para. Você mira com calma e escolhe onde bater.",
		"lines": [["Duração", "3 s"], ["Para todos", "sim"], ["Seu golpe", "em tempo normal"]]},
	FANTASMA: {"name": "FANTASMA", "short": "FANTASMA", "recharge": 22.0, "color": Color(0.62, 0.8, 1.0),
		"desc": "Os outros andam pela metade. Você acelera, atravessa motos e nada te fere.",
		"lines": [["Duração", "3 s"], ["Sua velocidade", "+30%"], ["Rivais", "-50%"]]},
	PULSO: {"name": "PULSO", "short": "PULSO", "recharge": 18.0, "color": Color(1.0, 0.36, 0.56),
		"desc": "Uma onda em volta da moto derruba a guarda e abre a defesa de quem ela pega.",
		"lines": [["Raio", "30 m"], ["Sem guarda", "5 s"], ["Dano neles", "+40%"]]},
}

const GHOST_TIME := 3.0
const GHOST_SPEED := 1.3  ## × a velocidade máxima
const GHOST_ACCEL := 45.0
const GHOST_TOUCH := 18.0  ## dano (piloto e moto) de quem é atravessado, com ASSOMBRAÇÃO
const DRAG := 0.5  ## ritmo dos outros durante o Fantasma
const DRAG_BOSS := 0.7  ## chefe resiste
const PULSE_RADIUS := 30.0
const PULSE_TIME := 5.0  ## s sem guarda
const PULSE_MULT := 1.4  ## dano que recebem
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


static func drag(perks: Array, boss: bool) -> float:
	return (DRAG_BOSS if boss else DRAG) - (0.15 if perks.has(&"mundo_pesado") else 0.0)


static func pulse_radius(perks: Array) -> float:
	return PULSE_RADIUS * (1.4 if perks.has(&"onda_larga") else 1.0)


static func pulse_time(perks: Array) -> float:
	return PULSE_TIME + (2.0 if perks.has(&"ponto_fraco") else 0.0)


static func pulse_mult(perks: Array) -> float:
	return 1.8 if perks.has(&"ponto_fraco") else PULSE_MULT


static func _load() -> StringName:
	var config := ConfigFile.new()
	return clean(config.get_value("skill", "chosen", TEMPO)) if config.load(SETTINGS_PATH) == OK else TEMPO
