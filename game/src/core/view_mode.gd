class_name ViewMode
extends RefCounted
## Primeira ou terceira pessoa (ADR-95). Vale para todos os modos, troca a qualquer hora (V, clique no
## analógico direito ou o painel de configurações) e fica guardada no aparelho. Aqui também fica a escolha
## de mostrar ou não a legenda dos comandos (ADR-117).

const SETTINGS_PATH := "user://settings.cfg"

static var third: bool = _load("outside", true)  ## por cima do ombro, o padrão (ADR-123); falso = no olho do piloto
static var hints: bool = _load("hints", true)  ## legenda dos comandos durante a luta


static var dark_flash: bool = _load("dark_flash", false)  ## o clarão da granada escurece em vez de clarear (ADR-142)

const STEERS := ["SUAVE", "NORMAL", "ÁGIL"]
const AGILITY: Array[float] = [0.75, 1.0, 1.35]
static var steer: int = clampi(int(_value("steer", 1)), 0, 2)  ## sensibilidade da direção (ADR-125)


static func next_steer() -> void:
	steer = (steer + 1) % STEERS.size()
	_save("steer", steer)


static func agility() -> float:
	return AGILITY[steer]


const CURVES := ["LIVRE", "COM AJUDA", "AUTOMÁTICA"]
const FOLLOW: Array[float] = [0.0, 0.5, 1.0]
static var curve: int = clampi(int(_value("curve", 0)), 0, 2)  ## a moto acompanha a curva da pista sozinha? (ADR-175)


static func next_curve() -> void:
	curve = (curve + 1) % CURVES.size()
	_save("curve", curve)


static func follow() -> float:
	return FOLLOW[curve]


const LOOK_STEPS: Array[int] = [20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120, 135, 150, 175, 200, 250, 300]
static var look: int = clampi(int(_value("look", 100)), LOOK_STEPS[0], LOOK_STEPS[-1])  ## % da sensibilidade da mira (ADR-184)


static func step_look(by: int) -> void:
	var at := 0
	for i in LOOK_STEPS.size():
		if absi(LOOK_STEPS[i] - look) < absi(LOOK_STEPS[at] - look):
			at = i
	look = LOOK_STEPS[clampi(at + by, 0, LOOK_STEPS.size() - 1)]
	_save("look", look)


static func toggle() -> void:
	third = not third
	_save("outside", third)


static func toggle_hints() -> void:
	hints = not hints
	_save("hints", hints)


static func toggle_dark_flash() -> void:
	dark_flash = not dark_flash
	_save("dark_flash", dark_flash)


static func _save(key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("view", key, value)
	config.save(SETTINGS_PATH)


static func _load(key: String, or_else: bool) -> bool:
	return bool(_value(key, or_else))


static func _value(key: String, or_else: Variant) -> Variant:
	var config := ConfigFile.new()
	return config.get_value("view", key, or_else) if config.load(SETTINGS_PATH) == OK else or_else


static func label() -> String:
	return "VISÃO: 3ª PESSOA" if third else "VISÃO: 1ª PESSOA"
