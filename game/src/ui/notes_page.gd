class_name NotesPage
extends Control
## NOVIDADES (ADR-157): o que mudou em cada versão. Abre sozinha depois de uma atualização.

var page: MenuPage
var notes: Array[Dictionary] = []


static func open(on: Node, list: Array[Dictionary]) -> NotesPage:
	var screen := NotesPage.new()
	screen.notes = list
	on.add_child(screen)
	return screen


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 50
	page = MenuPage.new("NOVIDADES", "O que mudou no jogo.", queue_free)
	page.back.text = "FECHAR"
	add_child(page)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	for note in notes:
		var head := MenuPage.label("%s   %s" % [note.v, note.title], 14, Color(1.0, 0.82, 0.32))
		list.add_child(head)
		for line: String in note.lines:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 7)
			var dot := MenuPage.label("•", 11, TitleLogo.RED)
			dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(dot)
			var text := MenuPage.label(line, 11, TitleLogo.CREAM)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(text)
			list.add_child(row)
		var gap := Control.new()
		gap.custom_minimum_size.y = 6.0
		list.add_child(gap)
	if is_inside_tree():
		page.back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
