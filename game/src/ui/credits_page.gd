class_name CreditsPage
extends Control
## CRÉDITOS (ADR-162): quem fez o jogo, nesta ordem. Abre pelo texto pequeno no rodapé do menu e fica no
## próprio painel dele, com o piloto ao lado: a lista sai, os nomes entram nas letras do nome do jogo.

const NAMES: Array[String] = ["MARCO AD", "M CORALLI", "V BONETTI"]

var words := TitleLogo.new()
var back := Button.new()
var _frame: TitleFrame
var _away: Array[Control] = []


## `frame`: a moldura do menu. `away`: o que some enquanto a tela está aberta.
static func open(on: Node, frame: TitleFrame, away: Array[Control]) -> CreditsPage:
	var screen := CreditsPage.new()
	screen._frame = frame
	screen._away = away
	on.add_child(screen)
	return screen


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.lines = [["CRÉDITOS", Vector2(24, 34), 6.2, TitleLogo.RED]]
	for i in NAMES.size():
		words.lines.append([NAMES[i], Vector2(24, 100 + i * 44), 4.9, TitleLogo.CREAM])
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(words, 44.0, -152.0, Vector2(290, 230))
	back.text = "VOLTAR"
	back.pressed.connect(queue_free)
	_place(back, 64.0, 100.0, Vector2.ZERO)


## Na coluna do menu, a partir do meio da tela, como a lista dele.
func _place(c: Control, x: float, y: float, area: Vector2) -> void:
	add_child(c)
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = x
	c.offset_top = y
	c.offset_right = x + area.x
	c.offset_bottom = y + area.y


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for c in _away:
		c.visible = false
	_frame.dress(back)
	back.grab_focus()


func _exit_tree() -> void:
	for c in _away:
		c.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		queue_free()
