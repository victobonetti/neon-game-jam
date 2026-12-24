class_name ViewMode
extends RefCounted
## Primeira ou terceira pessoa (ADR-95). Vale para todos os modos, troca a qualquer hora (V, clique no
## analógico direito ou o painel de configurações) e fica guardada no aparelho. Aqui também fica a escolha
## de mostrar ou não a legenda dos comandos (ADR-117).

const SETTINGS_PATH := "user://settings.cfg"

static var third: bool = _load("third", false)
static var centered: bool = _load("centered", false)  ## a terceira pessoa de antes, por trás e no centro; falso = por cima do ombro (ADR-122)
static var nimble: bool = _load("nimble", true)  ## pilotagem nova: guidão ágil no contraesterço e derrapagem que ataca (ADR-120)
static var steady: bool = _load("steady", true)  ## câmera firme: o horizonte quase não inclina com a moto (ADR-120)
static var hints: bool = _load("hints", true)  ## legenda dos comandos durante a luta


static func toggle() -> void:
	if not third:
		third = true
		centered = false
	elif not centered:
		centered = true
	else:
		third = false
	_save("third", third)
	_save("centered", centered)


static func toggle_nimble() -> void:
	nimble = not nimble
	_save("nimble", nimble)


static func toggle_steady() -> void:
	steady = not steady
	_save("steady", steady)


static func toggle_hints() -> void:
	hints = not hints
	_save("hints", hints)


static func _save(key: String, value: bool) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("view", key, value)
	config.save(SETTINGS_PATH)


static func _load(key: String, or_else: bool) -> bool:
	var config := ConfigFile.new()
	return bool(config.get_value("view", key, or_else)) if config.load(SETTINGS_PATH) == OK else or_else


static func label() -> String:
	if not third:
		return "VISÃO: 1ª PESSOA"
	return "VISÃO: 3ª PESSOA, CENTRO" if centered else "VISÃO: 3ª PESSOA, OMBRO"
