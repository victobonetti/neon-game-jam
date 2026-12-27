class_name DroneAlert
extends Control
## O drone que persegue VOCÊ (ADR-178): quatro cantos vermelhos em volta dele, do tamanho em que uma bala o
## pega, ou uma seta na borda quando ele está fora da tela. Os cantos piscam em branco quando você acerta.

const RED := Color(1.0, 0.16, 0.12)
const MIN_SIZE := 9.0  ## px de meio lado, na tela de 640×360
const HIT_FLASH := 0.16

var referee: Node
var camera_owner: Node3D
var _time := 0.0
var _struck := 0.0
var _busy := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if referee != null:
		referee.connect("drone_struck", func(by: int, _point: Vector3) -> void:
			if by == 0:
				_struck = HIT_FLASH)


## Os drones atrás do jogador agora.
func hunters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if referee == null or bool(referee.get("over")):
		return out
	for d: Dictionary in (referee.call("gadgets") as Gadgets).drones:
		if int(d.target) == 0:
			out.append(d)
	return out


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_time += real
	_struck = maxf(0.0, _struck - real)
	var now := not hunters().is_empty()
	if now or _busy:
		queue_redraw()
	_busy = now


func _draw() -> void:
	var camera: Camera3D = camera_owner.get("camera") if camera_owner != null else null
	if camera == null:
		return
	var k := size.y / 360.0
	for d in hunters():
		var at: Vector3 = d.pos
		var local := camera.global_transform.affine_inverse() * at
		if local.z < -0.1:
			var p := camera.unproject_position(at)
			if Rect2(Vector2.ZERO, size).grow(-6.0 * k).has_point(p):
				var edge := camera.unproject_position(at + camera.global_basis.x * Gadgets.HIT_SIZE)
				_corners(p, maxf(MIN_SIZE * k, p.distance_to(edge)), k)
				continue
		_arrow(edge_dir(local), k)


## Para que lado da tela fica um ponto fora dela (`local`: no espaço da câmera). Atrás, a seta desce para a borda de baixo.
static func edge_dir(local: Vector3) -> Vector2:
	var dir := Vector2(local.x, -local.y)
	if local.z > 0.0:
		dir.y = absf(dir.y) + 0.5 * local.z
	return dir.normalized() if dir.length() > 0.001 else Vector2.DOWN


func _corners(at: Vector2, half: float, k: float) -> void:
	var color := Color.WHITE if _struck > 0.0 else RED
	var arm := half * 0.42
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var c := at + Vector2(x, y) * half
			var line := PackedVector2Array([c - Vector2(x * arm, 0.0), c, c - Vector2(0.0, y * arm)])
			draw_polyline(line, Color(0, 0, 0, 0.55), 4.0 * k)
			draw_polyline(line, color, 2.0 * k)


func _arrow(dir: Vector2, k: float) -> void:
	var half := size * 0.5 - Vector2(30.0, 30.0) * k
	var tip := size * 0.5 + dir * minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var push := (0.5 + 0.5 * sin(_time * 9.0)) * 4.0 * k
	tip += dir * push
	var back := tip - dir * 20.0 * k
	var side := dir.orthogonal() * 13.0 * k
	var shape := PackedVector2Array([tip, back + side, back + dir * 5.0 * k, back - side])
	var outline := shape + PackedVector2Array([tip, back + side])
	draw_polyline(outline, Color(0, 0, 0, 0.6), 5.0 * k)
	draw_polyline(outline, Color.WHITE, 2.5 * k)
	draw_colored_polygon(shape, RED)
