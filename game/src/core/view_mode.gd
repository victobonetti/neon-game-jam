class_name ViewMode
extends RefCounted
## Primeira ou terceira pessoa (ADR-95). Vale para todos os modos, troca a qualquer hora (V, clique no
## analógico direito ou o botão VISÃO) e fica guardada no aparelho.

const SETTINGS_PATH := "user://settings.cfg"

static var third := _load()


static func toggle() -> void:
	third = not third
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("view", "third", third)
	config.save(SETTINGS_PATH)


static func label() -> String:
	return "VISÃO: 3ª PESSOA" if third else "VISÃO: 1ª PESSOA"


static func _load() -> bool:
	var config := ConfigFile.new()
	return config.load(SETTINGS_PATH) == OK and bool(config.get_value("view", "third", false))
