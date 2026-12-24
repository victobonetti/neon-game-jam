extends Control
## Controles na tela (ADR-28, ADR-56, ADR-130): "polegar esquerdo pilota, polegar direito luta".
## - polegar esquerdo, metade esquerda: um direcional que nasce onde o dedo toca. Para cima acelera, para
##   baixo freia, para os lados vira. O gás fica preso até o dedo descer do centro: curvando com a mão
##   torta a moto não perde força. Freio e lado = cavalo de pau; dali, jogar o dedo para cima completa a volta.
## - polegar direito, metade direita: gestos em qualquer lugar. Toque = estocada ou um tiro da
##   arma na mão; segurar = lança baixada ou fogo contínuo, e aí subir mira no capacete (losango dourado) e
##   descer, na moto (ADR-31); deslizar para cima sem segurar = aparar. Com o escudo de choque, o dedo que
##   deslizou e ficou na tela o mantém aberto (ADR-137).
## - coluna da direita: botões das armas (desenhados pela WeaponBar) e, no canto, o botão dourado da
##   skill (ADR-29; o anel mostra a energia).
## Toques no terço de cima ficam para os botões da interface. Aparece em tela de toque
## (ou no primeiro toque, se a detecção falhar).

const RED := Color(1.0, 0.34, 0.24)
const CYAN := Color(0.31, 1.0, 0.88)
const IDLE := Color(0.08, 0.09, 0.18, 0.35)
const ZONE_TOP := 0.3  ## fração da altura: acima disso o toque é da interface
const STEER_RANGE := 56.0  ## px de arrasto para virar tudo
const STEER_DEAD := 7.0  ## px sem efeito no centro
const STEER_EXPONENT := 1.4  ## fino perto do centro, cheio no fim do curso
const PEDAL_RANGE := 30.0  ## px de curso para cima e para baixo; depois o centro acompanha o dedo
const GAS_ON := 8.0  ## px acima do centro: acelera
const GAS_KEEP := 4.0  ## acelerando, só solta quando o dedo desce isso do centro
const BRAKE_ON := 18.0  ## px abaixo do centro: freia (longe, para não frear virando)
const BRAKE_KEEP := 8.0  ## freando, só solta acima disso
const FLICK_TIME := 0.35  ## s: do freio ao gás mais rápido que isso é um toque no acelerador
const FLICK_HOLD := 0.1  ## s que o freio ainda vale nesse toque: é ele que completa a meia-volta (ADR-122)
const AIM_RANGE := 40.0  ## px de arrasto vertical para mirar no capacete (ou na moto)
const AIM_DEAD := 10.0  ## px sem efeito: virar sem querer não muda a mira
const EDGE := 24.0  ## px de margem das bordas (entalhe do iPhone deitado)
const SLOW_RADIUS := 24.0
const GREEN := Color(0.45, 1.0, 0.5)
const GOLD := Color(1.0, 0.82, 0.3)
const HOLD_TIME := 0.2  ## s: dedo parado mais que isso = segurar (lança baixada, fogo)
const SWIPE_UP := 34.0  ## px para cima, rápido, = aparar
const SWIPE_TIME := 0.4  ## s: o deslize precisa ser rápido
const PARRY_TIME := 0.35  ## s de aparada por deslize
const MARK_TIME := 4.0  ## s (relógio real) que a marca de capacete/peito vale
const WEAPON_W := 104.0
const WEAPON_H := 24.0
const WEAPON_GAP := 4.0

var gas := 0.0  ## 1 com o polegar esquerdo para cima (ADR-130)
var brake := 0.0
var steer := 0.0
var aim := 0.0  ## −1 moto, 0 peito, +1 capacete
var slow_available := false  ## a justa tem câmera lenta (mostra o botão)
var slow_min := 1.0  ## carga mínima para o botão acender
var skill := SkillCatalog.TEMPO  ## desenho e cor do botão (ADR-97)
var energy := 0.0  ## 0 a 1, só para desenhar
var slow_active := false
var flipping := false:  ## a moto está completando a meia-volta (a sessão avisa)
	set(on):
		if on and not flipping:
			_steer_origin.x = _steer_finger.x  # o dedo ficou de lado: o centro vem até ele, e a moto sai reta
		flipping = on
var weapon_count := 0  ## botões de arma na coluna da direita (a sessão atualiza)
var guard_in_hand := false  ## escudo de choque na mão (a sessão atualiza)
var clock := -1.0  ## relógio forçado (testes); −1 usa o relógio real
var tap_pending := false  ## toque rápido do polegar direito ainda não lido
var tap_position := Vector2.ZERO
var _slow_requested := false
var _select := -1

var _steer_touch := -1
var _steer_origin := Vector2.ZERO
var _steer_finger := Vector2.ZERO
var _pedal := 0  ## 1 gás, 0 solto, −1 freio
var _brake_left := -10.0  ## quando soltou o freio pela última vez
var _flick_until := -1.0
var _gesture := -1  ## índice do dedo do gesto (polegar direito)
var _gesture_start := Vector2.ZERO
var _gesture_pos := Vector2.ZERO
var _gesture_time := 0.0
var _swiped := false
var _moved_at := INF  ## quando o dedo do gesto saiu do lugar
var _parry_until := -1.0
var _mark: Variant = null  ## altura marcada (1 capacete, 0 peito) na câmera lenta
var _mark_until := -1.0


## Direção a partir do deslocamento horizontal do dedo (px), de −1 a 1.
static func steer_from_drag(dx: float) -> float:
	var past := maxf(0.0, absf(dx) - STEER_DEAD) / (STEER_RANGE - STEER_DEAD)
	return signf(dx) * pow(minf(past, 1.0), STEER_EXPONENT)


## Altura da mira a partir do deslocamento vertical do dedo para cima (px), de −1 a 1.
static func aim_from_drag(dy_up: float) -> float:
	var past := maxf(0.0, absf(dy_up) - AIM_DEAD) / (AIM_RANGE - AIM_DEAD)
	return signf(dy_up) * minf(past, 1.0)


## Gás (1), solto (0) ou freio (−1) com o dedo `up` px acima do centro, vindo de `was`.
static func pedal(was: int, up: float) -> int:
	if up > GAS_ON or (was == 1 and up > -GAS_KEEP):
		return 1
	if up < -BRAKE_ON or (was == -1 and up < -BRAKE_KEEP):
		return -1
	return 0


## Botão da skill, no canto de baixo à direita.
static func slow_center(view: Vector2) -> Vector2:
	return Vector2(view.x - EDGE - SLOW_RADIUS - 4.0, view.y - SLOW_RADIUS - 14.0)


## Botão da arma `i` de `count`, empilhados acima da câmera lenta (a WeaponBar desenha).
static func weapon_rect(i: int, count: int, view: Vector2) -> Rect2:
	var bottom := slow_center(view).y - SLOW_RADIUS - 12.0
	# Com 5 armas (ADR-63) os botões encolhem para não subir no terço de cima.
	# Na arena livre, com o arsenal inteiro (10, ADR-92), encolhem mais: MENU fica em cima.
	var gap := WEAPON_GAP if count <= 4 else 3.0
	var h := WEAPON_H if count <= 4 else minf(20.0, (bottom - 30.0) / count - gap)
	var y := bottom - (count - i) * (h + gap) + gap
	return Rect2(view.x - EDGE - WEAPON_W, y, WEAPON_W, h)


static func weapon_at(pos: Vector2, count: int, view: Vector2) -> int:
	for i in count:
		if weapon_rect(i, count, view).grow(3.0).has_point(pos):
			return i
	return -1


## Pedido de ligar/desligar a câmera lenta desde a última leitura.
func take_slow_request() -> bool:
	var asked := _slow_requested
	_slow_requested = false
	return asked


## Arma escolhida num botão desde a última leitura (−1: nenhuma).
func take_select() -> int:
	var i := _select
	_select = -1
	return i


## Toque rápido do polegar direito desde a última leitura: estocada ou um tiro.
func take_tap() -> bool:
	var t := tap_pending
	tap_pending = false
	return t


## Dedo do gesto parado na tela: lança baixada ou fogo contínuo.
func attack_held() -> bool:
	return _gesture != -1 and not _swiped and _now() - _gesture_time >= HOLD_TIME


## Aparada do deslize para cima, por um instante; com o escudo de choque, até o dedo sair.
func shield_held() -> bool:
	return _now() < _parry_until or (guard_in_hand and _gesture != -1 and _swiped)


## Marca capacete (1) ou peito (0) tocando no rival na câmera lenta (ADR-56).
func mark_aim(height: float) -> void:
	_mark = height
	_mark_until = Time.get_ticks_msec() / 1000.0 + MARK_TIME


## Altura marcada, enquanto vale; null sem marca.
func marked_aim() -> Variant:
	if _mark != null and Time.get_ticks_msec() / 1000.0 > _mark_until:
		_mark = null
	return _mark


func _now() -> float:
	return clock if clock >= 0.0 else Time.get_ticks_msec() / 1000.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = MobileMode.active()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton:
		if visible and event.is_pressed() and not event.is_echo():
			MobileMode.note_touch(false)
			visible = false
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if event is InputEventScreenTouch and event.is_pressed() and SettingsPanel.is_open(get_tree()):
		return  # no online o painel abre com a luta correndo: tocar nele não é golpe (ADR-123)
	visible = true
	MobileMode.note_touch(true)
	_handle(event, get_viewport_rect().size)


## Trata um toque ou arrasto numa tela de tamanho `view` (separado para os testes).
func _handle(event: InputEvent, view: Vector2) -> void:
	var now := _now()
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch.position.y < view.y * ZONE_TOP:
				return
			if touch.position.x < view.x * 0.5:
				if _steer_touch == -1:
					_steer_touch = touch.index
					_steer_origin = touch.position
					_steer_finger = touch.position
			elif slow_available and touch.position.distance_to(slow_center(view)) < SLOW_RADIUS * 1.4:
				_slow_requested = true
			elif weapon_at(touch.position, weapon_count, view) >= 0:
				_select = weapon_at(touch.position, weapon_count, view)
			elif _gesture == -1:
				_gesture = touch.index
				_gesture_start = touch.position
				_gesture_pos = touch.position
				_gesture_time = now
				_swiped = false
				_moved_at = INF
		else:
			if touch.index == _steer_touch:
				_steer_touch = -1
			if touch.index == _gesture:
				if not _swiped and now - _gesture_time < HOLD_TIME:
					tap_pending = true
					tap_position = _gesture_start
				_gesture = -1
	else:
		var drag := event as InputEventScreenDrag
		if drag.index == _steer_touch:
			_steer_finger = drag.position
			# Passou do fim do curso: o centro acompanha, para voltar a virar sem atraso.
			var dx := _steer_finger.x - _steer_origin.x
			if absf(dx) > STEER_RANGE:
				_steer_origin.x = _steer_finger.x - signf(dx) * STEER_RANGE
			var dy := _steer_finger.y - _steer_origin.y
			if absf(dy) > PEDAL_RANGE:
				_steer_origin.y = _steer_finger.y - signf(dy) * PEDAL_RANGE
		elif drag.index == _gesture:
			_gesture_pos = drag.position
			var up := _gesture_start.y - drag.position.y
			if _moved_at == INF and drag.position.distance_to(_gesture_start) > AIM_DEAD:
				_moved_at = now
			# Dedo que já parou para segurar está mirando: subir dali não é aparar.
			if not _swiped and _moved_at - _gesture_time < HOLD_TIME and up > SWIPE_UP and up > absf(drag.position.x - _gesture_start.x) and now - _gesture_time < SWIPE_TIME:
				_swiped = true
				_parry_until = now + PARRY_TIME
	_update()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _update() -> void:
	steer = steer_from_drag(_steer_finger.x - _steer_origin.x) if _steer_touch != -1 else 0.0
	aim = aim_from_drag(_gesture_start.y - _gesture_pos.y) if attack_held() else 0.0
	var now := _now()
	var was := _pedal
	_pedal = pedal(was, _steer_origin.y - _steer_finger.y) if _steer_touch != -1 else 0
	if was == -1 and _pedal != -1:
		_brake_left = now
	if was != 1 and _pedal == 1 and now - _brake_left < FLICK_TIME:
		_flick_until = now + FLICK_HOLD
	gas = 1.0 if _pedal == 1 else 0.0
	brake = 1.0 if _pedal == -1 or (_pedal == 1 and now < _flick_until) else 0.0
	if is_inside_tree():
		queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	_draw_gesture(view)
	if slow_available:
		_draw_slow(view)
	_draw_wheel(view)


## Polegar direito: anel onde o dedo está (vermelho segurando), seta ciano ao aparar.
## Parado, uma dica discreta no lugar do polegar: ponto (toque) e seta para cima (aparar).
func _draw_gesture(view: Vector2) -> void:
	var now := _now()
	if shield_held():
		var k := maxf((_parry_until - now) / PARRY_TIME, 0.5 if guard_in_hand else 0.0)
		var c := _gesture_pos if _gesture != -1 else Vector2(view.x * 0.72, view.y * 0.6)
		_chevron(c + Vector2(0, -18.0 - 20.0 * (1.0 - k)), 16.0, Color(CYAN, 0.9 * k))
	if _gesture != -1:
		var holding := attack_held()
		draw_arc(_gesture_pos, 26.0, 0.0, TAU, 28, Color(RED, 0.9) if holding else Color(1, 1, 1, 0.6), 3.0)
		if holding:
			draw_circle(_gesture_pos, 22.0, Color(RED, 0.3))
			# Altura da lança: losango em cima (capacete), traço embaixo (moto).
			_diamond(_gesture_start + Vector2(0, -AIM_RANGE - 34), 7.0, GOLD if aim > 0.4 else Color(GOLD, 0.4))
			var low := _gesture_start + Vector2(0, AIM_RANGE + 34)
			draw_line(low + Vector2(-7, 0), low + Vector2(7, 0), Color(1, 1, 1, 0.8 if aim < -0.4 else 0.35), 3.0)
		return
	var hint := Vector2(view.x * 0.72, view.y * 0.72)
	draw_arc(hint, 22.0, 0.0, TAU, 24, Color(1, 1, 1, 0.18), 2.0)
	draw_circle(hint, 4.0, Color(RED, 0.4))
	_chevron(hint + Vector2(0, -34), 9.0, Color(CYAN, 0.3))


func _chevron(c: Vector2, r: float, color: Color) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.6), c, c + Vector2(r, r * 0.6)]), color, 4.0)


## Botão da skill, com o desenho dela; o anel em volta enche com a carga.
func _draw_slow(view: Vector2) -> void:
	var c := slow_center(view)
	var ready := energy >= slow_min
	var tint := SkillCatalog.color_of(skill)
	draw_circle(c, SLOW_RADIUS, Color(tint, 0.5) if slow_active else IDLE)
	draw_arc(c, SLOW_RADIUS + 4.0, -PI / 2.0, -PI / 2.0 + TAU * energy, 32, Color(tint, 0.95 if ready else 0.4), 4.0)
	SkillIcon.paint(self, skill, c, 15.0, Color.WHITE if slow_active else Color(tint, 0.95 if ready else 0.4))


func _draw_wheel(view: Vector2) -> void:
	var white := Color(1, 1, 1, 0.8)
	var dim := Color(1, 1, 1, 0.3)
	if _steer_touch == -1:
		# Dica parada no canto: onde o polegar esquerdo vai. O gás pulsa: sem ele a moto não anda.
		var hint := Vector2(EDGE + 70.0, view.y - 76.0)
		var beat := 0.55 + 0.35 * sin(Time.get_ticks_msec() / 220.0)
		draw_arc(hint, 26.0, 0.0, TAU, 24, Color(1, 1, 1, 0.25), 2.0)
		_arrow(hint + Vector2(-42, 0), -1.0, dim)
		_arrow(hint + Vector2(42, 0), 1.0, dim)
		_chevron(hint + Vector2(0, -44), 10.0, Color(GREEN, beat))
		_word("ACELERAR", hint + Vector2(0, -50), Color(GREEN, beat))
		_bars(hint + Vector2(0, 38), Color(CYAN, 0.5))
		_word("FREAR", hint + Vector2(0, 60), Color(CYAN, 0.6))
		return
	var origin := _steer_origin
	var off := _steer_finger - origin
	draw_line(origin + Vector2(-STEER_RANGE, 0), origin + Vector2(STEER_RANGE, 0), dim, 3.0)
	draw_arc(origin, 30.0, 0.0, TAU, 24, Color(1, 1, 1, 0.35), 2.0)
	_arrow(origin + Vector2(-STEER_RANGE - 12, 0), -1.0, white if steer < -0.05 else dim)
	_arrow(origin + Vector2(STEER_RANGE + 12, 0), 1.0, white if steer > 0.05 else dim)
	_chevron(origin + Vector2(0, -PEDAL_RANGE - 20), 12.0, Color(GREEN, 0.95) if _pedal > 0 else Color(GREEN, 0.35))
	_bars(origin + Vector2(0, PEDAL_RANGE + 18), Color.WHITE if _pedal < 0 else Color(CYAN, 0.4))
	var knob := GREEN if _pedal > 0 else (CYAN if _pedal < 0 else Color.WHITE)
	draw_circle(origin + Vector2(clampf(off.x, -STEER_RANGE, STEER_RANGE), clampf(off.y, -PEDAL_RANGE, PEDAL_RANGE)), 20.0, Color(knob, 0.55))


## Duas barras: frear.
func _bars(c: Vector2, color: Color) -> void:
	draw_rect(Rect2(c + Vector2(-6, -7), Vector2(4, 14)), color)
	draw_rect(Rect2(c + Vector2(2, -7), Vector2(4, 14)), color)


func _word(text: String, at: Vector2, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, at + Vector2(-50, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 100.0, 9, color)


func _diamond(c: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), color)


func _arrow(tip_base: Vector2, side: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([tip_base + Vector2(side * 8, 0), tip_base + Vector2(-side * 4, -8),
			tip_base + Vector2(-side * 4, 8)]), color)
