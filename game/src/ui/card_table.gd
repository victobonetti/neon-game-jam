class_name CardTable
extends Control
## A fileira de cartas da mesa quando são mais de três (ADR-142): mostra três e corre para os lados com as
## setas da borda, a roda do mouse ou o foco do teclado. Com três ou menos fica parada.

const GAP := 8.0
const ARROW := KitPage.Arrow.SIZE

var row := Control.new()
var cards: Array[ChoiceCard] = []
var _first := 0  ## carta mais à esquerda
var _arrows: Array[KitPage.Arrow] = []
var _last_usec := 0


func _init(high: float) -> void:
	custom_minimum_size = Vector2(ChoiceCard.SIZE.x * 3.0 + GAP * 2.0, high)
	add_child(row)


func put(card: ChoiceCard) -> void:
	card.rest = Vector2((ChoiceCard.SIZE.x + GAP) * cards.size(), 2.0)
	card.position = card.rest
	cards.append(card)
	row.add_child(card)
	card.focus_entered.connect(_reveal.bind(cards.size() - 1))


func _ready() -> void:
	_last_usec = Time.get_ticks_usec()
	if _extra() <= 0:
		row.position.x = (custom_minimum_size.x - ((ChoiceCard.SIZE.x + GAP) * cards.size() - GAP)) * 0.5
		set_process(false)
		set_process_input(false)
		return
	clip_contents = true
	for way: int in [-1, 1]:
		var arrow := KitPage.Arrow.new()
		arrow.way = way
		arrow.z_index = 2
		arrow.position = Vector2(0.0 if way < 0 else custom_minimum_size.x - ARROW.x, (ChoiceCard.SIZE.y - ARROW.y) * 0.5)
		arrow.pressed.connect(func() -> void: slide(way))
		_arrows.append(arrow)
		add_child(arrow)
	slide(0)


func _extra() -> int:
	return cards.size() - 3


func slide(way: int) -> void:
	_first = clampi(_first + way, 0, _extra())
	_arrows[0].visible = _first > 0
	_arrows[1].visible = _first < _extra()


func _reveal(i: int) -> void:
	if _extra() > 0 and is_node_ready():
		slide(clampi(_first, i - 2, i) - _first)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()  # depois de uma luta o tempo pode estar devagar
	var dt := clampf((now - _last_usec) / 1e6, 0.0, 0.05)
	_last_usec = now
	row.position.x = lerpf(row.position.x, -_first * (ChoiceCard.SIZE.x + GAP), 1.0 - exp(-14.0 * dt))


func _input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not SettingsPanel.is_open(get_tree()):
		get_viewport().set_input_as_handled()
		slide(1 if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
