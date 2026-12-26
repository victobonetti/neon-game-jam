class_name MapPage
extends Control
## Escolha do mapa do sandbox (ADR-165): os mesmos quadros da sala online, com o mapa do treino a mais. O aceso é
## o de agora. Escolher chama `on_pick`; VOLTAR ou Esc só fecha.

const TILE := Vector2(162, 96)

var tiles: Array[MapTile] = []
var _here := &""


func _init(maps: Array, here: StringName, on_pick: Callable) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 5
	_here = here
	var page := MenuPage.new("MAPA", "Os aprimoramentos ligados continuam valendo no mapa novo.", queue_free)
	add_child(page)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 13)
	grid.add_theme_constant_override("v_separation", 13)
	page.body.add_child(grid)
	for id: StringName in maps:
		var tile := MapTile.new(String(id))
		tile.custom_minimum_size = TILE
		tile.offered = true
		tile.focus_mode = Control.FOCUS_ALL
		tile.set_pressed_no_signal(id == here)
		tile.mouse_entered.connect(tile.grab_focus)
		tile.focus_entered.connect(tile.queue_redraw)
		tile.focus_exited.connect(tile.queue_redraw)
		tile.pressed.connect(func() -> void:
			queue_free()
			on_pick.call(id))
		tiles.append(tile)
		grid.add_child(tile)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for tile in tiles:
		if tile.id == String(_here):
			tile.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		queue_free()
