extends Node
## Lê a inclinação do aparelho e entrega a direção de −1 a 1 (ADR-18).
## Opcional desde o ADR-28: desligada por padrão (direção na tela); `enabled` fica salvo.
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

## Trava a tela em paisagem para o navegador não girar junto ao inclinar (ADR-18 R-06).
## Android (Chrome): só funciona em tela cheia, pedida no primeiro toque. iOS não oferece a trava.
const ORIENTATION_LOCK_JS := """
(function () {
	if (!('ontouchstart' in window) || window.__orientationLock) return;
	window.__orientationLock = 'tentando';
	var lock = function () {
		var o = screen.orientation;
		var el = document.documentElement;
		var full = document.fullscreenElement ? Promise.resolve()
			: (el.requestFullscreen ? el.requestFullscreen({ navigationUI: 'hide' }) : Promise.reject('sem tela cheia'));
		full.then(function () { return o && o.lock ? o.lock('landscape') : Promise.reject('sem trava'); })
			.then(function () { window.__orientationLock = 'travada'; })
			.catch(function (e) { window.__orientationLock = 'indisponível'; });
	};
	document.addEventListener('touchend', lock, { once: true });
	document.addEventListener('fullscreenchange', function () {
		if (!document.fullscreenElement) {
			window.__orientationLock = 'solta';
			document.addEventListener('touchend', lock, { once: true });
		}
	});
})();
"""

## Playtest 2026-12-19: 30° e resposta linear ficaram sensíveis demais no celular (ADR-18 §8).
@export var max_tilt_degrees: float = 40.0
@export var dead_zone_degrees: float = 3.0
@export var response_exponent: float = 1.7  ## curva: fina no centro, cheia no fim do curso
@export var smoothing_rate: float = 10.0  ## 1/s: filtro do tremor do sensor

var enabled: bool = false  ## direção pela inclinação (ADR-28: opção, não padrão)
var invert: bool = false
var center_degrees: float = 0.0
var roll_degrees: float = 0.0
var steer: float = 0.0
var source: String = "nenhuma"

var _js_callback: JavaScriptObject
var _js_gravity := Vector3.ZERO
var _js_events := 0


## Estado da trava de paisagem no navegador ("travada", "indisponível", ...); vazio fora da web.
func orientation_lock_state() -> String:
	if not OS.has_feature("web"):
		return ""
	var state: Variant = JavaScriptBridge.eval("window.__orientationLock || ''")
	return state if state is String else ""


## Verdadeiro quando há leitura de sensor de verdade.
func is_active() -> bool:
	return source != "nenhuma"


func calibrate() -> void:
	center_degrees = roll_degrees
	_save()


## Liga/desliga a direção pela inclinação. No iOS a permissão do sensor é pedida no próximo toque.
func toggle_enabled() -> void:
	enabled = not enabled
	if enabled and OS.has_feature("web"):
		JavaScriptBridge.eval(PERMISSION_JS, true)
	_save()


func toggle_invert() -> void:
	invert = not invert
	_save()


## iPhone e iPad (Safari) entregam o eixo do sensor com sinal oposto ao do Android
## (playtest 2026-12-19: giro invertido no iOS). O padrão segue a plataforma; o INVERTER
## do jogador vale por cima e fica salvo no aparelho.
static func default_invert(is_ios: bool) -> bool:
	return is_ios


func _ready() -> void:
	invert = default_invert(_is_ios())
	_load()
	if OS.has_feature("web"):
		var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
		_js_callback = JavaScriptBridge.create_callback(_on_js_motion)
		window.call("addEventListener", "devicemotion", _js_callback)
		if enabled:
			JavaScriptBridge.eval(PERMISSION_JS, true)
		JavaScriptBridge.eval(ORIENTATION_LOCK_JS, true)


func _process(delta: float) -> void:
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
	var raw_roll := TiltSteering.roll_degrees(gravity, _screen_angle())
	roll_degrees = TiltSteering.smooth(roll_degrees, raw_roll, smoothing_rate, delta)
	var linear := TiltSteering.steer(roll_degrees, center_degrees, max_tilt_degrees, dead_zone_degrees, invert)
	steer = TiltSteering.response_curve(linear, response_exponent)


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


func _is_ios() -> bool:
	if OS.get_name() == "iOS":
		return true
	if not OS.has_feature("web"):
		return false
	var ios: Variant = JavaScriptBridge.eval("/iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)")
	return ios == true


const SETTINGS_PATH := "user://settings.cfg"


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	invert = bool(config.get_value("tilt", "invert", invert))
	enabled = bool(config.get_value("tilt", "enabled", enabled))
	center_degrees = float(config.get_value("tilt", "center_degrees", center_degrees))


func _save() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("tilt", "invert", invert)
	config.set_value("tilt", "enabled", enabled)
	config.set_value("tilt", "center_degrees", center_degrees)
	config.save(SETTINGS_PATH)


static func _num(value: Variant) -> float:
	return float(value) if value is float or value is int else 0.0
