extends Control
## Controles na tela (ADR-28), para os dois polegares, sem texto:
## - polegar esquerdo, metade esquerda: direção. O "volante" nasce onde o dedo toca; arrastar
##   para os lados vira (posição do dedo = quanto vira). Soltar endireita. O mesmo dedo
##   arrastado para cima mira a lança no capacete (losango dourado) e para baixo, na moto;
##   no meio, peito (ADR-31).
## - polegar direito: acelerar (círculo vermelho grande, ▲) e frear/aura (círculo ciano, anel).
##   Dá para deslizar de um para o outro sem levantar o dedo. Acima deles, o botão dourado da
##   câmera lenta (ADR-29): o anel em volta mostra a energia; tocar liga/desliga.
## Toques no terço de cima ficam para os botões da interface. Aparece em tela de toque
## (ou no primeiro toque, se a detecção falhar).

const RED := Color(1.0, 0.34, 0.24)
const CYAN := Color(0.31, 1.0, 0.88)
const IDLE := Color(0.08, 0.09, 0.18, 0.35)
const ZONE_TOP := 0.3  ## fração da altura: acima disso o toque é da interface
const STEER_RANGE := 56.0  ## px de arrasto para virar tudo
const STEER_DEAD := 5.0  ## px sem efeito no centro
const STEER_EXPONENT := 1.4  ## fino perto do centro, cheio no fim do curso
const AIM_RANGE := 40.0  ## px de arrasto vertical para mirar no capacete (ou na moto)
const AIM_DEAD := 10.0  ## px sem efeito: virar sem querer não muda a mira
const EDGE := 24.0  ## px de margem das bordas (entalhe do iPhone deitado)
const GAS_RADIUS := 46.0
const BRAKE_RADIUS := 36.0
const SLOW_RADIUS := 24.0
const GOLD := Color(1.0, 0.82, 0.3)

enum Pedal { NONE, BRAKE, GAS }

var gas := 0.0
var brake := 0.0
var steer := 0.0
var aim := 0.0  ## −1 moto, 0 peito, +1 capacete
var steer_enabled := true  ## desligado quando a direção vem da inclinação
var slow_available := false  ## a justa tem câmera lenta (mostra o botão)
var energy := 0.0  ## 0 a 1, só para desenhar
var slow_active := false
var _slow_requested := false

var _steer_touch := -1
var _steer_origin := Vector2.ZERO
var _steer_finger := Vector2.ZERO
var _pedals := {}  ## índice do toque → Pedal


## Direção a partir do deslocamento horizontal do dedo (px), de −1 a 1.
static func steer_from_drag(dx: float) -> float:
	var past := maxf(0.0, absf(dx) - STEER_DEAD) / (STEER_RANGE - STEER_DEAD)
	return signf(dx) * pow(minf(past, 1.0), STEER_EXPONENT)


## Altura da mira a partir do deslocamento vertical do dedo para cima (px), de −1 a 1.
static func aim_from_drag(dy_up: float) -> float:
	var past := maxf(0.0, absf(dy_up) - AIM_DEAD) / (AIM_RANGE - AIM_DEAD)
	return signf(dy_up) * minf(past, 1.0)


static func gas_center(view: Vector2) -> Vector2:
	return Vector2(view.x - EDGE - GAS_RADIUS - 8.0, view.y - GAS_RADIUS - 22.0)


static func slow_center(view: Vector2) -> Vector2:
	return gas_center(view) + Vector2(-6.0, -GAS_RADIUS - SLOW_RADIUS - 18.0)


## Pedido de ligar/desligar a câmera lenta desde a última leitura.
func take_slow_request() -> bool:
	var asked := _slow_requested
	_slow_requested = false
	return asked


static func brake_center(view: Vector2) -> Vector2:
	return gas_center(view) + Vector2(-GAS_RADIUS - BRAKE_RADIUS - 18.0, 14.0)


## Qual pedal fica sob o dedo: o mais perto, com o acelerador um pouco maior.
static func pedal_at(pos: Vector2, view: Vector2) -> int:
	var to_gas := pos.distance_to(gas_center(view)) / GAS_RADIUS
	var to_brake := pos.distance_to(brake_center(view)) / BRAKE_RADIUS
	return Pedal.GAS if to_gas <= to_brake else Pedal.BRAKE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = DisplayServer.is_touchscreen_available()


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	visible = true
	_handle(event, get_viewport_rect().size)


## Trata um toque ou arrasto numa tela de tamanho `view` (separado para os testes).
func _handle(event: InputEvent, view: Vector2) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.y < view.y * ZONE_TOP:
				return
			if touch.position.x < view.x * 0.5:
				if steer_enabled and _steer_touch == -1:
					_steer_touch = touch.index
					_steer_origin = touch.position
					_steer_finger = touch.position
			elif slow_available and touch.position.distance_to(slow_center(view)) < SLOW_RADIUS * 1.4:
				_slow_requested = true
			else:
				_pedals[touch.index] = pedal_at(touch.position, view)
		else:
			if touch.index == _steer_touch:
				_steer_touch = -1
			_pedals.erase(touch.index)
	else:
		var drag := event as InputEventScreenDrag
		if drag.index == _steer_touch:
			_steer_finger = drag.position
			# Passou do fim do curso: o centro acompanha, para voltar a virar sem atraso.
			var dx := _steer_finger.x - _steer_origin.x
			if absf(dx) > STEER_RANGE:
				_steer_origin.x = _steer_finger.x - signf(dx) * STEER_RANGE
			var dy := _steer_finger.y - _steer_origin.y
			if absf(dy) > AIM_RANGE:
				_steer_origin.y = _steer_finger.y - signf(dy) * AIM_RANGE
		elif _pedals.has(drag.index):
			_pedals[drag.index] = pedal_at(drag.position, view)
	_update()


func _process(_delta: float) -> void:
	if not steer_enabled and _steer_touch != -1:
		_steer_touch = -1
		_update()
	if slow_available and visible:
		queue_redraw()


func _update() -> void:
	steer = steer_from_drag(_steer_finger.x - _steer_origin.x) if _steer_touch != -1 else 0.0
	aim = aim_from_drag(_steer_origin.y - _steer_finger.y) if _steer_touch != -1 else 0.0
	gas = 1.0 if _pedals.values().has(Pedal.GAS) else 0.0
	brake = 1.0 if _pedals.values().has(Pedal.BRAKE) else 0.0
	if is_inside_tree():
		queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	_draw_pedals(view)
	if slow_available:
		_draw_slow(view)
	if steer_enabled:
		_draw_wheel(view)


func _draw_pedals(view: Vector2) -> void:
	var g := gas_center(view)
	var b := brake_center(view)
	draw_circle(g, GAS_RADIUS, Color(RED, 0.55) if gas > 0.0 else IDLE)
	draw_arc(g, GAS_RADIUS, 0.0, TAU, 32, Color(RED, 0.9), 2.0)
	# ▲: acelerar (e baixar a lança).
	draw_colored_polygon(PackedVector2Array([g + Vector2(0, -16), g + Vector2(15, 10), g + Vector2(-15, 10)]),
			Color.WHITE if gas > 0.0 else Color(RED, 0.95))
	draw_circle(b, BRAKE_RADIUS, Color(CYAN, 0.45) if brake > 0.0 else IDLE)
	draw_arc(b, BRAKE_RADIUS, 0.0, TAU, 32, Color(CYAN, 0.9), 2.0)
	# Anel: frear (e acender a aura).
	draw_arc(b, 14.0, 0.0, TAU, 20, Color.WHITE if brake > 0.0 else Color(CYAN, 0.95), 4.0)


## Ampulheta dourada; o anel em volta enche com a energia.
func _draw_slow(view: Vector2) -> void:
	var c := slow_center(view)
	var ready := energy >= 0.15
	draw_circle(c, SLOW_RADIUS, Color(GOLD, 0.5) if slow_active else IDLE)
	draw_arc(c, SLOW_RADIUS + 4.0, -PI / 2.0, -PI / 2.0 + TAU * energy, 32, Color(GOLD, 0.95 if ready else 0.4), 4.0)
	var icon := Color.WHITE if slow_active else Color(GOLD, 0.95 if ready else 0.4)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -10), c + Vector2(8, -10), c]), icon)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 10), c, c + Vector2(8, 10)]), icon)


func _draw_wheel(view: Vector2) -> void:
	var white := Color(1, 1, 1, 0.8)
	if _steer_touch == -1:
		# Dica parada no canto: onde o polegar esquerdo vai.
		var hint := Vector2(EDGE + 70.0, view.y - 64.0)
		draw_arc(hint, 30.0, 0.0, TAU, 24, Color(1, 1, 1, 0.25), 2.0)
		_arrow(hint + Vector2(-44, 0), -1.0, Color(1, 1, 1, 0.3))
		_arrow(hint + Vector2(44, 0), 1.0, Color(1, 1, 1, 0.3))
		_diamond(hint + Vector2(0, -42), 6.0, Color(GOLD, 0.35))
		return
	var origin := _steer_origin
	var dx := clampf(_steer_finger.x - origin.x, -STEER_RANGE, STEER_RANGE)
	draw_line(origin + Vector2(-STEER_RANGE, 0), origin + Vector2(STEER_RANGE, 0), Color(1, 1, 1, 0.3), 3.0)
	draw_arc(origin, 30.0, 0.0, TAU, 24, Color(1, 1, 1, 0.35), 2.0)
	_arrow(origin + Vector2(-STEER_RANGE - 12, 0), -1.0, white if steer < -0.05 else Color(1, 1, 1, 0.3))
	_arrow(origin + Vector2(STEER_RANGE + 12, 0), 1.0, white if steer > 0.05 else Color(1, 1, 1, 0.3))
	# Mira: losango dourado em cima (capacete), traço embaixo (moto).
	_diamond(origin + Vector2(0, -AIM_RANGE - 12), 7.0, GOLD if aim > 0.4 else Color(GOLD, 0.35))
	draw_line(origin + Vector2(-7, AIM_RANGE + 12), origin + Vector2(7, AIM_RANGE + 12),
			white if aim < -0.4 else Color(1, 1, 1, 0.3), 3.0)
	draw_circle(origin + Vector2(dx, -aim * AIM_RANGE), 20.0, Color(1, 1, 1, 0.55))


func _diamond(c: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), color)


func _arrow(tip_base: Vector2, side: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([tip_base + Vector2(side * 8, 0), tip_base + Vector2(-side * 4, -8),
			tip_base + Vector2(-side * 4, 8)]), color)
