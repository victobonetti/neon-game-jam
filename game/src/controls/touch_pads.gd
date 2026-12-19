extends Control
## Botões de toque do ADR-18: frear à esquerda, acelerar à direita (metade inferior da tela).
## Só aparecem em telas sensíveis ao toque. Suporta os dois polegares ao mesmo tempo.

const COLOR_IDLE := Color(0.15, 0.17, 0.3, 0.35)
const COLOR_GAS := Color(1.0, 0.34, 0.24, 0.55)
const COLOR_BRAKE := Color(0.31, 1.0, 0.88, 0.55)

var gas: float = 0.0
var brake: float = 0.0

var _touches: Dictionary = {}  # índice do toque -> -1 (frear) ou 1 (acelerar)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = DisplayServer.is_touchscreen_available()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventScreenTouch:
		return
	var touch := event as InputEventScreenTouch
	var view := get_viewport_rect().size
	if touch.pressed and touch.position.y > view.y * 0.4:
		_touches[touch.index] = -1 if touch.position.x < view.x * 0.5 else 1
	elif not touch.pressed:
		_touches.erase(touch.index)
	brake = 1.0 if _touches.values().has(-1) else 0.0
	gas = 1.0 if _touches.values().has(1) else 0.0
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	var top := view.y * 0.62
	var pad := Vector2(view.x * 0.22, view.y - top - 8.0)
	draw_rect(Rect2(Vector2(8.0, top), pad), COLOR_BRAKE if brake > 0.0 else COLOR_IDLE)
	draw_rect(Rect2(Vector2(view.x - pad.x - 8.0, top), pad), COLOR_GAS if gas > 0.0 else COLOR_IDLE)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(16.0, view.y - 16.0), "FREAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.31, 1.0, 0.88))
	draw_string(font, Vector2(view.x - pad.x, view.y - 16.0), "ACELERAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.34, 0.24))
