extends Control
## SPIKE DESCARTÁVEL (M1): o navegador do celular entrega a inclinação ao jogo?
## Compara a leitura nativa do Godot com a leitura direta do navegador (JavaScript)
## e simula o esquema do ADR-18: frear à esquerda, acelerar à direita, inclinar para virar.

const TiltSteering := preload("res://src/controls/tilt_steering.gd")
const MAX_TILT_DEG := 30.0
const DEAD_ZONE_DEG := 2.0
const COLOR_IDLE := Color(0.15, 0.17, 0.3, 0.6)
const COLOR_GAS := Color(1.0, 0.34, 0.24, 0.85)
const COLOR_BRAKE := Color(0.31, 1.0, 0.88, 0.85)

## Pede permissão de sensor no iOS. Precisa rodar dentro de um gesto do usuário,
## por isso o pedido é preso ao primeiro toque na página, fora do loop do Godot.
const PERMISSION_JS := """
(function () {
	window.__tilt = { permission: 'não exigida' };
	var DM = window.DeviceMotionEvent;
	if (DM && typeof DM.requestPermission === 'function') {
		window.__tilt.permission = 'toque na tela para permitir';
		var ask = function () {
			DM.requestPermission()
				.then(function (s) { window.__tilt.permission = s; })
				.catch(function (e) { window.__tilt.permission = 'erro: ' + e; });
			var DO = window.DeviceOrientationEvent;
			if (DO && typeof DO.requestPermission === 'function') { DO.requestPermission().catch(function () {}); }
		};
		document.addEventListener('touchend', ask, { once: true });
		document.addEventListener('click', ask, { once: true });
	}
})();
"""

var _info: Label
var _bike: ColorRect
var _steer_fill: ColorRect
var _brake_pad: ColorRect
var _gas_pad: ColorRect
var _track: ColorRect
var _buttons: HBoxContainer
var _touches: Dictionary = {}  # índice do toque -> -1 (frear) ou 1 (acelerar)

var _center_deg := 0.0
var _invert := false
var _roll_deg := 0.0
var _steer := 0.0
var _source := "nenhuma"

var _js_motion_callback: JavaScriptObject
var _js_gravity := Vector3.ZERO
var _js_motion_events := 0
var _js_orientation := Vector3.ZERO
var _js_orientation_events := 0


func _ready() -> void:
	_build_ui()
	if OS.has_feature("web"):
		var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
		_js_motion_callback = JavaScriptBridge.create_callback(_on_js_motion)
		window.call("addEventListener", "devicemotion", _js_motion_callback)
		JavaScriptBridge.eval(PERMISSION_JS, true)
		JavaScriptBridge.eval("window.addEventListener('deviceorientation', function (e) { window.__tilt.o = [e.alpha, e.beta, e.gamma]; window.__tilt.on = (window.__tilt.on || 0) + 1; });", true)


func _process(_delta: float) -> void:
	var screen_angle := _screen_angle()
	var godot_gravity := Input.get_gravity()
	var godot_accel := Input.get_accelerometer()
	var gravity := Vector3.ZERO
	if not godot_gravity.is_zero_approx():
		gravity = godot_gravity
		_source = "Godot (get_gravity)"
	elif not godot_accel.is_zero_approx():
		gravity = godot_accel
		_source = "Godot (get_accelerometer)"
	elif _js_motion_events > 0:
		gravity = _js_gravity
		_source = "navegador (devicemotion)"
	else:
		_source = "nenhuma"
	if _source != "nenhuma":
		_roll_deg = TiltSteering.roll_degrees(gravity, screen_angle)
		_steer = TiltSteering.steer(_roll_deg, _center_deg, MAX_TILT_DEG, DEAD_ZONE_DEG, _invert)
	else:
		_steer = Input.get_axis(&"steer_left", &"steer_right")
	_read_js_orientation()
	_update_visuals()
	_info.text = "\n".join(PackedStringArray([
		"SPIKE M1 · INCLINAÇÃO    fps %d" % Engine.get_frames_per_second(),
		"fonte usada: %s" % _source,
		"Godot get_gravity: %s" % _vec(godot_gravity),
		"Godot get_accelerometer: %s" % _vec(godot_accel),
		"navegador devicemotion: %s  (eventos %d)" % [_vec(_js_gravity), _js_motion_events],
		"navegador orientation: %s  (eventos %d)" % [_vec(_js_orientation), _js_orientation_events],
		"permissão iOS: %s    tela: %d°" % [_permission(), int(screen_angle)],
		"rolagem %.1f°  centro %.1f°  direção %+.2f%s" % [_roll_deg, _center_deg, _steer, "  (invertido)" if _invert else ""],
		"toques ativos: %d" % _touches.size(),
	]))


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.y > get_viewport_rect().size.y * 0.45:
				_touches[touch.index] = -1 if touch.position.x < get_viewport_rect().size.x * 0.5 else 1
		else:
			_touches.erase(touch.index)


func _on_js_motion(args: Array) -> void:
	var event: JavaScriptObject = args[0]
	var g: Variant = event.get("accelerationIncludingGravity")
	if g is JavaScriptObject:
		var gravity := g as JavaScriptObject
		_js_gravity = Vector3(_num(gravity.get("x")), _num(gravity.get("y")), _num(gravity.get("z")))
		_js_motion_events += 1


func _read_js_orientation() -> void:
	if not OS.has_feature("web"):
		return
	var values: Variant = JavaScriptBridge.eval("window.__tilt && window.__tilt.o ? window.__tilt.o.join(',') : ''")
	if values is String and not (values as String).is_empty():
		var parts := (values as String).split(",")
		if parts.size() == 3:
			_js_orientation = Vector3(parts[0].to_float(), parts[1].to_float(), parts[2].to_float())
			_js_orientation_events = int(JavaScriptBridge.eval("window.__tilt.on || 0"))


func _screen_angle() -> float:
	if not OS.has_feature("web"):
		return 0.0
	var angle: Variant = JavaScriptBridge.eval("(screen.orientation && screen.orientation.angle) || window.orientation || 0")
	return float(angle) if angle is float or angle is int else 0.0


func _permission() -> String:
	if not OS.has_feature("web"):
		return "n/a (fora da web)"
	var value: Variant = JavaScriptBridge.eval("window.__tilt ? window.__tilt.permission : '?'")
	return str(value)


func _update_visuals() -> void:
	var braking := _touches.values().has(-1) or Input.is_action_pressed(&"brake")
	var accelerating := _touches.values().has(1) or Input.is_action_pressed(&"accelerate")
	_brake_pad.color = COLOR_BRAKE if braking else COLOR_IDLE
	_gas_pad.color = COLOR_GAS if accelerating else COLOR_IDLE
	_layout()
	_bike.rotation = _steer * deg_to_rad(35.0)
	var center_x := get_viewport_rect().size.x * 0.5
	_steer_fill.size.x = absf(_steer) * _track.size.x * 0.5
	_steer_fill.position.x = center_x if _steer >= 0.0 else center_x - _steer_fill.size.x


## Acompanha o tamanho real da tela (o aspecto "expand" alarga a área em celulares).
func _layout() -> void:
	var view := get_viewport_rect().size
	var pad_top := view.y * 0.47
	_brake_pad.position = Vector2(0, pad_top)
	_brake_pad.size = Vector2(view.x * 0.48, view.y - pad_top)
	_gas_pad.position = Vector2(view.x * 0.52, pad_top)
	_gas_pad.size = _brake_pad.size
	_track.position = Vector2(view.x * 0.5 - 120.0, pad_top - 20.0)
	_steer_fill.position.y = _track.position.y
	_bike.position = Vector2(view.x * 0.5 - 7.0, pad_top - 90.0)
	_buttons.position = Vector2(view.x - _buttons.size.x - 6.0, 6.0)
	for pad: ColorRect in [_brake_pad, _gas_pad]:
		(pad.get_child(0) as Label).position = Vector2(12, pad.size.y - 30.0)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color(0.039, 0.047, 0.106)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	_brake_pad = _pad("FREAR", Vector2(0, 170), COLOR_BRAKE)
	_gas_pad = _pad("ACELERAR", Vector2(330, 170), COLOR_GAS)
	var track := ColorRect.new()
	_track = track
	track.color = Color(0.2, 0.2, 0.3)
	track.position = Vector2(200, 150)
	track.size = Vector2(240, 6)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(track)
	_steer_fill = ColorRect.new()
	_steer_fill.color = Color(1.0, 0.76, 0.34)
	_steer_fill.position = Vector2(320, 150)
	_steer_fill.size = Vector2(0, 6)
	_steer_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_steer_fill)
	_bike = ColorRect.new()
	_bike.color = Color(0.69, 0.13, 0.15)
	_bike.size = Vector2(14, 60)
	_bike.pivot_offset = Vector2(7, 60)
	_bike.position = Vector2(313, 80)
	_bike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bike)
	_info = Label.new()
	_info.position = Vector2(8, 4)
	_info.add_theme_font_size_override("font_size", 10)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)
	var buttons := HBoxContainer.new()
	_buttons = buttons
	buttons.add_theme_constant_override("separation", 4)
	add_child(buttons)
	buttons.add_child(_button("CALIBRAR", func() -> void: _center_deg = _roll_deg))
	buttons.add_child(_button("INVERTER", func() -> void: _invert = not _invert))
	buttons.add_child(_button("VOLTAR", func() -> void: get_tree().change_scene_to_file("res://src/boot/boot.tscn")))


func _pad(text: String, at: Vector2, tint: Color) -> ColorRect:
	var pad := ColorRect.new()
	pad.color = COLOR_IDLE
	pad.position = at
	pad.size = Vector2(310, 185)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pad)
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", 16)
	label.position = Vector2(12, 150)
	pad.add_child(label)
	return pad


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(action)
	return button


static func _num(value: Variant) -> float:
	return float(value) if value is float or value is int else 0.0


static func _vec(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]
