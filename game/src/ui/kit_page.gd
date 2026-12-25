class_name KitPage
extends Control
## Primária e depois secundária, antes da partida (ADR-140), nas mesmas cartas grandes da pesada: a arma em
## 3D e os números. Clicar escolhe e segue. Cabem três cartas; as cinco primárias correm para os lados com as
## setas, a roda, as pontas da tela ou os ícones do rodapé. A recomendada da classe
## é sempre a primeira, em destaque e já com o foco; a última escolha leva uma etiqueta.

signal picked(kit: Array[StringName])

const GAP := 8.0
const EDGE := 18.0  ## respiro nas pontas: a próxima carta aparece um pouco
const TITLES: Array[String] = ["ESCOLHA SUA ARMA PRIMÁRIA", "ESCOLHA SUA ARMA SECUNDÁRIA"]

var skill: StringName
var kit: Array[StringName]
var step := 0
var at := 0  ## carta apontada
var cards: Array[ChoiceCard] = []
var _run: CampaignRun  ## só para as contas das cartas
var _on_back: Callable
var _page: MenuPage
var _arrows: Array[Arrow] = []
var _tabs: Array[Tab] = []
var _scroll := 0.0
var _last_usec := 0


## `sample`: a corrida do modo que vem aí (no online o corpo a corpo fere menos).
func _init(p_skill: StringName, on_back: Callable, sample: CampaignRun = null) -> void:
	skill = p_skill
	kit = SkillCatalog.kit_of(skill)
	_run = sample if sample != null else CampaignRun.new()
	_run.skill = skill
	_on_back = on_back
	_open(0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_go(at, true)


func _open(p_step: int) -> void:
	step = p_step
	if _page != null:
		_page.queue_free()
	cards.clear()
	_tabs.clear()
	_arrows.clear()
	_run.weapons.assign(kit.slice(0, step))
	var under := "%s   •   dica: %s" % [SkillCatalog.name_of(skill), str(SkillCatalog.DATA[skill].why)]
	if step == 1:
		under = "PRIMÁRIA: %s   •   %s" % [WeaponCatalog.name_of(kit[0]), under]
	_page = MenuPage.new(TITLES[step], under, back).with_gear()
	add_child(_page)
	var ids: Array[StringName] = []
	for id: StringName in WeaponCatalog.DATA:
		if WeaponCatalog.slot_of(id) == SkillCatalog.KIT_SLOTS[step]:
			ids.append(id)
	ids = SkillCatalog.best_first(skill, ids)
	at = 0
	for i in ids.size():
		var card := ChoiceCard.make(i, {"weapon_id": ids[i]}, _run)
		card.pressed.connect(func() -> void:
			if not card.was_drag():
				choose(ids[i]))
		if ids[i] == kit[step] and not card.best:
			card.tag("SUA ÚLTIMA ESCOLHA", TitleFrame.PANEL, TitleLogo.CREAM)
		cards.append(card)
		_page.add_child(card)
		card.enter(0.05 * i)
	if ids.size() > 3:
		for way: int in [-1, 1]:
			var arrow := Arrow.new()
			arrow.way = way
			arrow.pressed.connect(func() -> void: _go(at + way))
			_arrows.append(arrow)
			_page.add_child(arrow)
		for i in ids.size():
			var tab := Tab.new()
			tab.weapon = ids[i]
			tab.pressed.connect(_go.bind(i))
			_tabs.append(tab)
			_page.foot.add_child(tab)
	if is_inside_tree():
		_go(at, true)


func choose(id: StringName) -> void:
	kit[step] = id
	if step == 0:
		_open(1)
	else:
		picked.emit(kit)


func back() -> void:
	if step == 1:
		_open(0)
	else:
		_on_back.call()


func _go(i: int, now: bool = false) -> void:
	at = clampi(i, 0, cards.size() - 1)
	if now:
		_scroll = _want()
	_place()
	cards[at].show()
	cards[at].grab_focus()
	for k in _tabs.size():
		_tabs[k].on = k == at
		_tabs[k].queue_redraw()


func _span() -> float:
	return cards.size() * (ChoiceCard.SIZE.x + GAP) - GAP


## Quanto a fileira anda para a carta apontada ficar no meio, sem sobrar vazio nas pontas.
func _want() -> float:
	var over := _span() + EDGE * 2.0 - size.x
	if over <= EDGE * 2.0:
		return 0.0
	return clampf(EDGE + at * (ChoiceCard.SIZE.x + GAP) + ChoiceCard.SIZE.x * 0.5 - size.x * 0.5, 0.0, over)


func _place() -> void:
	var from := (size.x - _span()) * 0.5 if _span() <= size.x else EDGE - _scroll
	for i in cards.size():
		cards[i].rest = Vector2(from + i * (ChoiceCard.SIZE.x + GAP), MenuPage.TOP + 4.0)
		cards[i].visible = cards[i].rest.x < size.x and cards[i].rest.x + ChoiceCard.SIZE.x > 0.0  # fora da tela não desenha o 3D
	for arrow in _arrows:
		arrow.position = Vector2(0.0 if arrow.way < 0 else size.x - Arrow.SIZE.x, MenuPage.TOP + 4.0 + (ChoiceCard.SIZE.y - Arrow.SIZE.y) * 0.5)
		arrow.visible = _span() > size.x and (at > 0 if arrow.way < 0 else at < cards.size() - 1)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()  # depois de uma luta o tempo pode estar devagar
	var dt := clampf((now - _last_usec) / 1e6, 0.0, 0.05)
	_last_usec = now
	_scroll = lerpf(_scroll, _want(), 1.0 - exp(-14.0 * dt))
	_place()


func _input(event: InputEvent) -> void:
	if SettingsPanel.is_open(get_tree()):
		return
	var on_card := cards.has(get_viewport().gui_get_focus_owner())
	var wheel := event as InputEventMouseButton
	var key := event as InputEventKey
	if on_card and event.is_action_pressed(&"ui_left", true):
		_take(at - 1)
	elif on_card and event.is_action_pressed(&"ui_right", true):
		_take(at + 1)
	elif wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_take(at + (1 if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
	elif key != null and key.pressed and not key.echo:
		var i := key.physical_keycode - KEY_1
		if i >= 0 and i < cards.size():
			get_viewport().set_input_as_handled()
			choose(cards[i].weapon)


func _take(i: int) -> void:
	get_viewport().set_input_as_handled()
	_go(i)


## Seta na ponta da tela: há mais cartas para aquele lado.
class Arrow extends Button:
	const SIZE := Vector2(24, 64)
	var way := 1

	func _init() -> void:
		size = SIZE
		focus_mode = Control.FOCUS_NONE
		z_index = 1
		MenuPage.paint(self, false)

	func _draw() -> void:
		var c := SIZE * 0.5
		draw_colored_polygon(PackedVector2Array([c + Vector2(5.0 * way, 0), c + Vector2(-4.0 * way, -8), c + Vector2(-4.0 * way, 8)]), TitleLogo.CREAM)


## Ícone no rodapé: leva até a carta daquela arma.
class Tab extends Button:
	var weapon: StringName
	var on := false

	func _init() -> void:
		custom_minimum_size = Vector2(70, 26)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		MenuPage.paint(self, false)

	func _draw() -> void:
		var ink := WeaponCatalog.color_of(weapon)
		WeaponIcon.paint(self, weapon, size * 0.5, 34.0, ink if on else Color(ink, 0.5))
		if on:
			draw_rect(Rect2(0, size.y - 2.0, size.x, 2.0), ink)
