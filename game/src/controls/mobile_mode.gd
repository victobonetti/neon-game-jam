class_name MobileMode
extends RefCounted
## Modo celular (ADR-56): ligado num aparelho de toque (ou no primeiro toque na tela) e desligado
## quando o jogador usa teclado ou prende o mouse. Muda os controles (direcional do polegar esquerdo,
## gestos do polegar direito), a mira (automática e forte), a câmera (vira sozinha para o rival),
## o tamanho da interface e o peso da cena.

static var _forced := -1  ## −1 detecta; 0/1 forçado (testes)
static var _touched := false
static var _detected := false
static var _detect_done := false


static func active() -> bool:
	if _forced >= 0:
		return _forced == 1
	if _touched:
		return true
	if not _detect_done:
		_detect_done = true
		_detected = DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile")
				or OS.has_feature("web_android") or OS.has_feature("web_ios"))
	return _detected


## Um toque na tela liga; teclado, gamepad ou mouse preso desligam.
static func note_touch(on: bool) -> void:
	_touched = on
	if not on:
		_detected = false
		_detect_done = true


## Para os testes: força ligado (1), desligado (0) ou volta a detectar (−1).
static func force(value: int) -> void:
	_forced = value


## Escala de textos e barras na tela pequena.
static func ui_scale() -> float:
	return 1.5 if active() else 1.0
