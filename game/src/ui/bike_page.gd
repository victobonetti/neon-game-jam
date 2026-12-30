class_name BikePage
extends Control
## A moto da partida (ADR-189), entre a classe e as armas. A recomendada da classe vem primeiro, em destaque; o foco
## começa na última escolhida. Clique, toque, 1/2/3, setas e Enter ou controle; Esc volta.

signal picked(id: StringName)

const GAP := 8.0

var cards: Array[BikeCard] = []
var _on_back: Callable


## `sample`: a corrida do modo que vem aí, para a vida.
func _init(skill: StringName, on_back: Callable, sample: CampaignRun = null) -> void:
	_on_back = on_back
	var run := sample if sample != null else CampaignRun.new()
	run.skill = SkillCatalog.clean(skill)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var page := MenuPage.new("ESCOLHA SUA MOTO", "Vale a partida inteira. O risco creme de cada barra é a LEÃO, a moto de sempre.", back).with_gear()
	add_child(page)
	var ids := BikeCatalog.best_first(skill)
	for i in ids.size():
		var card := BikeCard.of(i, ids[i], run)
		card.pressed.connect(func() -> void:
			if not card.was_drag():
				choose(card.bike))
		cards.append(card)
		page.add_child(card)
		card.enter(0.05 * i)


## Sozinha, por cima de `on`: a troca antes da revanche.
static func open(on: Node, skill: StringName, sample: CampaignRun, done: Callable) -> BikePage:
	var page: BikePage
	page = BikePage.new(skill, func() -> void: page.queue_free(), sample)
	page.z_index = 50
	page.process_mode = Node.PROCESS_MODE_ALWAYS
	page.picked.connect(func(_id: StringName) -> void:
		page.queue_free()
		done.call())
	on.add_child(page)
	return page


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place()
	resized.connect(_place)
	refocus()


func refocus() -> void:
	for card in cards:
		if card.bike == BikeCatalog.chosen:
			card.grab_focus()


func choose(id: StringName) -> void:
	BikeCatalog.choose(id)
	Sfx.play(get_parent(), &"button", -6.0)
	picked.emit(id)


func back() -> void:
	_on_back.call()


func _place() -> void:
	var from := (size.x - cards.size() * (ChoiceCard.SIZE.x + GAP) + GAP) * 0.5
	for i in cards.size():
		cards[i].rest = Vector2(from + i * (ChoiceCard.SIZE.x + GAP), MenuPage.TOP + 4.0)


func _input(event: InputEvent) -> void:
	if not visible or SettingsPanel.is_open(get_tree()):
		return
	var key := event as InputEventKey
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
	elif key != null and key.pressed and not key.echo:
		var i := key.physical_keycode - KEY_1
		if i >= 0 and i < cards.size():
			get_viewport().set_input_as_handled()
			choose(cards[i].bike)
