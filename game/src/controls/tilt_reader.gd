extends Node
## Lê a inclinação do aparelho e entrega a direção de −1 a 1 (ADR-18).
## Fonte: Godot (get_gravity/get_accelerometer) se disponível; senão, `devicemotion` do navegador.
## No iOS, a permissão é pedida no primeiro toque (precisa de gesto do usuário).

const TiltSteering := preload("res://src/controls/tilt_steering.gd")

const PERMISSION_JS := """
(function () {
	window.__tilt = window.__tilt || { permission: 'não exigida' };
	var DM = window.DeviceMotionEvent;
	if (DM && typeof DM.requestPermission === 'function') {
		window.__tilt.permission = 'toque na tela para permitir';
		var ask = function () {
			DM.requestPermission()
				.then(function (s) { window.__tilt.permission = s; })
				.catch(function (e) { window.__tilt.permission = 'erro: ' + e; });
		};
		document.addEventListener('touchend', ask, { once: true });
	}
})();
"""

@export var max_tilt_degrees: float = 30.0
@export var dead_zone_degrees: float = 2.0

var invert: bool = false
var center_degrees: float = 0.0
var roll_degrees: float = 0.0
var steer: float = 0.0
var source: String = "nenhuma"

var _js_callback: JavaScriptObject
var _js_gravity := Vector3.ZERO
var _js_events := 0


## Verdadeiro quando há leitura de sensor de verdade.
func is_active() -> bool:
	return source != "nenhuma"


func calibrate() -> void:
	center_degrees = roll_degrees


func _ready() -> void:
	if OS.has_feature("web"):
		var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
		_js_callback = JavaScriptBridge.create_callback(_on_js_motion)
		window.call("addEventListener", "devicemotion", _js_callback)
		JavaScriptBridge.eval(PERMISSION_JS, true)


func _process(_delta: float) -> void:
	var gravity := Input.get_gravity()
	source = "Godot"
	if gravity.is_zero_approx():
		gravity = Input.get_accelerometer()
	if gravity.is_zero_approx():
		gravity = _js_gravity
		source = "navegador" if _js_events > 0 else "nenhuma"
	if not is_active():
		steer = 0.0
		return
	roll_degrees = TiltSteering.roll_degrees(gravity, _screen_angle())
	steer = TiltSteering.steer(roll_degrees, center_degrees, max_tilt_degrees, dead_zone_degrees, invert)


func _on_js_motion(args: Array) -> void:
	var event: JavaScriptObject = args[0]
	var g: Variant = event.get("accelerationIncludingGravity")
	if g is JavaScriptObject:
		var gravity := g as JavaScriptObject
		var reading := Vector3(_num(gravity.get("x")), _num(gravity.get("y")), _num(gravity.get("z")))
		# Navegadores de desktop disparam o evento com valores nulos: só conta leitura real.
		if not reading.is_zero_approx():
			_js_gravity = reading
			_js_events += 1


func _screen_angle() -> float:
	if not OS.has_feature("web"):
		return 0.0
	var angle: Variant = JavaScriptBridge.eval("(screen.orientation && screen.orientation.angle) || window.orientation || 0")
	return float(angle) if angle is float or angle is int else 0.0


static func _num(value: Variant) -> float:
	return float(value) if value is float or value is int else 0.0
