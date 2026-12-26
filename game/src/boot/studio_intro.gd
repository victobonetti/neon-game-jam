class_name StudioIntro
extends Control
## A logo do estúdio antes do menu (ADR-162). É a cena inicial do projeto e aparece só ao abrir o jogo: das
## partidas se volta direto ao menu. A mesma imagem é a tela de carregamento do motor, então não há emenda.
## O menu é carregado com a logo já na tela. Qualquer tecla, clique ou toque pula a espera.

const LOGO := preload("res://assets/art/studio/corno_games.png")
const MENU := "res://src/boot/boot.tscn"
const HOLD := 1.8  ## s com a logo na tela, já contando o carregamento do menu
const FADE := 0.35

var skipped := false
var _shade: ColorRect


func _ready() -> void:
	if Updater.apply_waiting(get_tree()):  # ADR-126: troca antes da logo, para ela não passar duas vezes
		return
	_build()
	_run()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover(Color.WHITE)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade = _cover(Color(TitleFrame.PANEL, 0.0))


func _cover(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect


func _run() -> void:
	var tree := get_tree()
	var since := Time.get_ticks_msec()
	for i in 2:  # a logo precisa estar na tela antes de o carregamento prender o quadro
		await tree.process_frame
	var menu: PackedScene = load(MENU)
	while not skipped and Time.get_ticks_msec() - since < HOLD * 1000.0:
		await tree.process_frame
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", 1.0, FADE)
	await fade.finished
	tree.change_scene_to_packed(menu)


func _input(event: InputEvent) -> void:
	if skips(event):
		skipped = true
		get_viewport().set_input_as_handled()


static func skips(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton):
		return false
	return event.is_pressed() and not event.is_echo()
