extends "res://tests/test_case.gd"
## ADR-117: um painel só para tudo, a legenda que se desliga e as armas em ícones.

const ControlHints := preload("res://src/ui/control_hints.gd")
const RideHud := preload("res://src/ui/ride_hud.gd")


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _texts(n: Node, out: Array[String] = []) -> Array[String]:
	if n is Button:
		out.append((n as Button).text)
	for c in n.get_children():
		_texts(c, out)
	return out


func test_help_text_can_be_turned_off() -> void:
	var before := ViewMode.hints
	ViewMode.hints = true
	var hints: Control = ControlHints.new()
	_root().add_child(hints)
	hints._process(0.016)
	assert_true(hints.visible, "por padrão, aparece")
	ViewMode.hints = false
	hints._process(0.016)
	assert_false(hints.visible, "desligada, some")
	ViewMode.hints = before
	hints.free()


func test_panel_holds_view_help_video_and_exit() -> void:
	var left := [false]
	var panel := SettingsPanel.open(_root(), false, func() -> void: left[0] = true)
	if panel.get_child_count() == 0:
		panel._ready()
	var texts := " | ".join(_texts(panel))
	for word: String in ["VISÃO", "AJUDA DOS COMANDOS", "MOSTRAR FPS", "VOLTAR AO JOGO", "SAIR DA PARTIDA"]:
		assert_true(texts.contains(word), "tem %s (%s)" % [word, texts])
	panel.free()
	var plain := SettingsPanel.open(_root())
	if plain.get_child_count() == 0:
		plain._ready()
	assert_false(" | ".join(_texts(plain)).contains("SAIR"), "no menu não há de onde sair")
	plain.free()


func test_match_shows_a_single_button() -> void:
	var hud: Control = RideHud.new()
	_root().add_child(hud)
	if hud.get_child_count() == 0:
		hud._ready()
	assert_eq(_texts(hud).size(), 1, "só a engrenagem")
	hud.free()


## Toda arma tem silhueta própria: sem ela cairia no ponto genérico.
func test_every_weapon_has_an_icon() -> void:
	var source := FileAccess.get_file_as_string("res://src/ui/weapon_icon.gd")
	var names := {WeaponCatalog.LANCE: "LANCE", WeaponCatalog.BAT: "BAT", WeaponCatalog.SWORD: "SWORD", WeaponCatalog.AXE: "AXE", WeaponCatalog.GUN: "GUN",
			WeaponCatalog.SHOTGUN: "SHOTGUN", WeaponCatalog.FIRE: "FIRE", WeaponCatalog.MACHINE_GUN: "MACHINE_GUN", WeaponCatalog.BAZOOKA: "BAZOOKA", WeaponCatalog.NUKE: "NUKE", WeaponCatalog.SHIELD: "SHIELD",
			WeaponCatalog.FLASH: "FLASH", WeaponCatalog.CROSSBOW: "CROSSBOW", WeaponCatalog.DRONE: "DRONE"}
	for id: StringName in WeaponCatalog.DATA:
		assert_true(names.has(id) and source.contains("WeaponCatalog.%s:" % names.get(id, "?")), "ícone de %s" % id)
