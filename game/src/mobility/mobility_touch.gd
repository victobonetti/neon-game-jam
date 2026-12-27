class_name MobilityTouch
extends Control
## O campo de provas no celular (ADR-179): o polegar esquerdo é o WASD, arrastar à direita olha, e três botões.

const RANGE := 46.0
const LOOK := 0.0052
const BUTTONS := {&"slide": [Vector2(-52, -52), 34.0, "SLIDE"], &"dash": [Vector2(-128, -34), 25.0, "IMPULSO"], &"fire": [Vector2(-44, -128), 25.0, "TIRO"]}

var hover := false  ## no PLANADOR só há um botão de manobra
var stick := Vector2.ZERO
var look := Vector2.ZERO
var held := {}  ## dedo → &"stick", &"look" ou um botão
var _from := Vector2.ZERO
var _tapped := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func holds(what: StringName) -> bool:
	return held.values().has(what)


func take_tap(what: StringName) -> bool:
	return _tapped.erase(what)


func take_look() -> Vector2:
	var out := look
	look = Vector2.ZERO
	return out


func clear() -> void:
	held.clear()
	_tapped.clear()
	stick = Vector2.ZERO
	look = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		MobileMode.note_touch(true)
		if touch.pressed:
			_press(touch.index, touch.position)
		else:
			if held.get(touch.index) == &"stick":
				stick = Vector2.ZERO
			held.erase(touch.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		match held.get(drag.index):
			&"stick":
				stick = ((drag.position - _from) * Vector2(1, -1) / RANGE).limit_length(1.0)
				queue_redraw()
			&"look", &"fire":
				look -= drag.relative * LOOK


func _press(finger: int, at: Vector2) -> void:
	if at.y < 60.0:
		return  # os botões do alto
	for id: StringName in BUTTONS:
		if hover and id == &"dash":
			continue
		if at.distance_to(size + BUTTONS[id][0]) < float(BUTTONS[id][1]) + 6.0:
			held[finger] = id
			_tapped[id] = true
			return
	if at.x < size.x * 0.5 and not holds(&"stick"):
		held[finger] = &"stick"
		_from = at
	else:
		held[finger] = &"look"


func _process(_delta: float) -> void:
	visible = MobileMode.active()


func _draw() -> void:
	var font := get_theme_default_font()
	var base := _from if holds(&"stick") else Vector2(92, size.y - 82.0)
	draw_circle(base, RANGE, Color(MenuPage.FIELD, 0.4))
	draw_arc(base, RANGE, 0.0, TAU, 32, Color(TitleLogo.CREAM, 0.4), 1.5)
	draw_circle(base + stick * Vector2(1, -1) * RANGE, 15.0, Color(TitleLogo.CREAM, 0.6))
	for id: StringName in BUTTONS:
		if hover and id == &"dash":
			continue
		var c: Vector2 = size + BUTTONS[id][0]
		var r: float = BUTTONS[id][1]
		draw_circle(c, r, Color(TitleLogo.RED if holds(id) else MenuPage.FIELD, 0.65))
		draw_arc(c, r, 0.0, TAU, 32, Color(TitleLogo.CREAM, 0.6), 1.5)
		draw_string(font, c + Vector2(-r, 3.0), "IMPULSO" if hover and id == &"slide" else BUTTONS[id][2], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 8, TitleLogo.CREAM)
