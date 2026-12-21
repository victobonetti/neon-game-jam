extends Control
## Aviso de tiro chegando (ADR-53). Quando um pistoleiro mira em VOCÊ:
## - uma mira vermelha enorme na tela se fecha sobre você até o tiro, girando e piscando cada
##   vez mais rápido, com bipes de radar;
## - nos últimos instantes ela TRAVA (fica cheia, bipe duplo): é a hora de cortar de lado;
## - a mira escorrega para o lado quando você sai da linha (a mira do rival tem atraso) e fica
##   cinza quando o tiro já vai errar;
## - um losango vermelho marca quem atira; se ele está fora da tela, uma seta grande na borda
##   aponta de onde vem.
## Só desenho: a lógica da mira (atraso e trava) fica no rival_bike.gd.

const RED := Color(1.0, 0.12, 0.1)
const HOT := Color(1.0, 0.85, 0.75)
const SAFE := Color(0.75, 0.72, 0.7)
const HIT_HALF_WIDTH := 0.45  ## m: até aqui de erro lateral a bala ainda pega o corpo

var camera_owner: Node3D  ## bike.gd (camera, sim)
var shooters: Array[Node3D] = []  ## rival_bike.gd com gun_aim, gun_locked, gun_miss, brain

var _time := 0.0
var _beep_in: Dictionary = {}  ## id do rival → s até o próximo bipe
var _was_locked: Dictionary = {}
var _last_usec := 0
var _ticked := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_last_usec = Time.get_ticks_usec()


## Pistoleiros mirando no jogador agora: [{node, aim, locked, miss}], o mais perto do tiro primeiro.
func threats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if camera_owner == null:
		return out
	var me: Object = camera_owner.get("sim")
	for s in shooters:
		if not is_instance_valid(s) or not s.visible or bool(s.get("eliminated")):
			continue
		var aim := float(s.get("gun_aim"))
		var brain: Object = s.get("brain")
		if aim <= 0.0 or brain == null or brain.get("target") != me:
			continue
		out.append({"node": s, "aim": aim, "locked": bool(s.get("gun_locked")), "miss": float(s.get("gun_miss"))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.aim > b.aim)
	return out


func _process(_delta: float) -> void:
	# Tempo real: o aviso não fica lento na câmera lenta (é justamente quando dá para reagir).
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_usec) / 1_000_000.0, 0.1)
	_last_usec = now
	_time += dt
	var list := threats()
	var seen := {}
	for t in list:
		var id: int = (t.node as Node).get_instance_id()
		seen[id] = true
		var on_target: bool = absf(t.miss) < HIT_HALF_WIDTH
		if t.locked and not _was_locked.get(id, false):
			Sfx.play(self, &"locked", -9.0 if on_target else -15.0)
		_was_locked[id] = t.locked
		if not t.locked:
			var left: float = _beep_in.get(id, 0.0) - dt
			if left <= 0.0:
				Sfx.play(self, &"lock", -14.0, lerpf(0.9, 1.25, t.aim))
				left = lerpf(0.2, 0.07, t.aim)
			_beep_in[id] = left
	for id in _beep_in.keys():
		if not seen.has(id):
			_beep_in.erase(id)
			_was_locked.erase(id)
	if not list.is_empty() or _ticked:
		queue_redraw()
	_ticked = not list.is_empty()


func _draw() -> void:
	var list := threats()
	if list.is_empty():
		return
	var view := size
	var k := view.y / 360.0  ## escala para a tela de 640×360
	var top: Dictionary = list[0]
	# Borda vermelha pulsando enquanto alguém mira em você.
	var edge := 0.12 + 0.25 * float(top.aim)
	if top.locked:
		edge = 0.35 + 0.3 * _blink(16.0)
	_draw_edge(view, Color(RED, edge), 10.0 * k)
	_draw_reticle(view, k, top)
	var camera: Camera3D = camera_owner.get("camera")
	if camera == null:
		return
	for t in list:
		_draw_source(view, k, camera, t)


## A mira grande: de quase a tela toda até um anel justo no meio, sobre você.
func _draw_reticle(view: Vector2, k: float, t: Dictionary) -> void:
	var aim: float = t.aim
	var locked: bool = t.locked
	var miss: float = t.miss
	var on_target := absf(miss) < HIT_HALF_WIDTH
	var close := 1.0 - pow(1.0 - aim, 2.0)
	var r := view.y * lerpf(0.62, 0.12, close)
	if locked:
		r = view.y * 0.1
	var shift := clampf(miss * view.y * 0.14, -view.x * 0.36, view.x * 0.36)
	var c := Vector2(view.x * 0.5 + shift, view.y * 0.52)
	var color := RED if on_target else SAFE
	var alpha := 0.55 + 0.45 * _blink(lerpf(5.0, 14.0, aim))
	if locked:
		alpha = 0.75 + 0.25 * _blink(12.0)
		if on_target:
			color = RED.lerp(HOT, 0.35 * _blink(12.0))
	if not on_target:
		alpha *= 0.5
	var col := Color(color, alpha)
	var w := (4.0 if locked else 2.5) * k
	# Quatro arcos girando, que se fecham conforme o tiro se aproxima.
	var spin := _time * lerpf(1.5, 6.0, aim) + aim * PI
	for i in 4:
		var a0 := spin + i * TAU / 4.0
		draw_arc(c, r, a0, a0 + TAU / 4.0 * lerpf(0.45, 0.8, aim), 18, col, w)
	# Ticks apontando para dentro, nas diagonais.
	for i in 4:
		var d := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
		var tip := c + d * (r * 0.72)
		var base := c + d * (r * 0.72 + 14.0 * k)
		var side := d.orthogonal() * 6.0 * k
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), col)
	# Cantos de um quadrado em volta: lembram "alvo travado".
	var q := r * 1.18
	var arm := r * 0.32
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var p := c + Vector2(sx * q, sy * q)
			draw_line(p, p - Vector2(sx * arm, 0.0), col, w)
			draw_line(p, p - Vector2(0.0, sy * arm), col, w)
	# Cruz no centro; travado, o miolo enche.
	var cross := 8.0 * k
	draw_line(c - Vector2(cross, 0.0), c + Vector2(cross, 0.0), col, w * 0.8)
	draw_line(c - Vector2(0.0, cross), c + Vector2(0.0, cross), col, w * 0.8)
	if locked:
		draw_circle(c, r * 0.82, Color(color, 0.16 + 0.14 * _blink(12.0)))


## Marca quem atira: losango sobre ele na tela, ou seta na borda se estiver fora dela.
func _draw_source(view: Vector2, k: float, camera: Camera3D, t: Dictionary) -> void:
	var node: Node3D = t.node
	var world: Vector3 = node.get("gun_aim_from")
	var col := Color(RED, 0.7 + 0.3 * _blink(lerpf(4.0, 14.0, float(t.aim))))
	var margin := 24.0 * k
	if not camera.is_position_behind(world):
		var p := camera.unproject_position(world)
		if Rect2(Vector2(margin, margin), view - Vector2(margin, margin) * 2.0).has_point(p):
			var s := lerpf(26.0, 14.0, float(t.aim)) * k
			var pts := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0), p + Vector2(0, -s)])
			draw_polyline(pts, col, 3.0 * k)
			draw_circle(p, 3.0 * k, col)
			return
	var local := camera.global_transform.affine_inverse() * world
	var dir := Vector2(local.x, -local.y)
	if local.z > 0.0:
		dir.y = absf(dir.y) + 0.5 * absf(local.z)  # atrás de você: a seta desce para a borda de baixo
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	var half := view * 0.5 - Vector2(margin, margin) * 1.6
	var scale := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var tip := view * 0.5 + dir * scale
	var size_px := 22.0 * k
	var back := tip - dir * size_px * 1.6
	var side := dir.orthogonal() * size_px
	draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), col)
	draw_line(back, back - dir * size_px * 0.8, col, 5.0 * k)


func _draw_edge(view: Vector2, color: Color, width: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(view.x, width)), color)
	draw_rect(Rect2(Vector2(0.0, view.y - width), Vector2(view.x, width)), color)
	draw_rect(Rect2(Vector2.ZERO, Vector2(width, view.y)), color)
	draw_rect(Rect2(Vector2(view.x - width, 0.0), Vector2(width, view.y)), color)


func _blink(hz: float) -> float:
	return 0.5 + 0.5 * sin(_time * TAU * hz)
