class_name WallHint
extends Control
## A parede de subir na tela (ADR-173): um marcador com a distância em cima da próxima, sempre, com a dica
## embaixo nas primeiras vezes; e um aviso quando a moto está descendo por falta de embalo.

const CYAN := Color(0.35, 0.95, 1.0)
const AMBER := Color(1.0, 0.72, 0.2)
const AHEAD := 140.0  ## m: a partir daqui o marcador aparece
const TEACH := 60.0  ## m: a partir daqui, a dica
const TIMES := 3  ## quantas vezes a dica aparece
const MOVING := 8.0  ## m/s: parado na largada, nada

static var _seen := 0

var sim: BikeSim
var mark_height := 6.0  ## m do marcador acima do pé da parede
var _alpha := 0.0
var _teaching := false
var _up := false
var _far := INF


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## m até a próxima parede no sentido da moto; INF = longe, ou já está nela.
static func distance(p_sim: BikeSim) -> float:
	var track := p_sim.track
	if track.walls.is_empty() or p_sim.mode != BikeSim.Mode.TRACK or track.wall_index(p_sim.s) >= 0:
		return INF
	var best := INF
	for w in track.walls:
		var d := fposmod((w.x - p_sim.s) if p_sim.direction > 0 else (p_sim.s - w.y), track.length())
		best = minf(best, d)
	return best if best < AHEAD else INF


func _process(delta: float) -> void:
	if sim == null:
		return
	ClimbWall.show_reach(sim)
	if (sim.on_wall() > 0.6) != _up:
		_up = not _up
		Sfx.play(self, &"whoosh", -12.0, 0.85 if _up else 0.65)
	_far = distance(sim) if sim.speed > MOVING else INF
	var teach := _far < TEACH and _seen < TIMES
	var sinking := sim.wall_slip > 0.4 and sim.on_wall() > 0.3
	if _teaching and _far == INF:
		_seen += 1
	_teaching = teach
	_alpha = move_toward(_alpha, 1.0 if sinking else 0.0, delta * 5.0)
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var ui := MobileMode.ui_scale()
	var font := ThemeDB.fallback_font
	if _alpha > 0.0:
		_write(font, Vector2(size.x * 0.5, size.y * 0.4), "SEM EMBALO  ·  ACELERE PARA FICAR", roundi(13.0 * ui), Color(AMBER, _alpha))
	var camera := get_viewport().get_camera_3d()
	if _far == INF or camera == null:
		return
	var track := sim.track
	var s := track.wrap_s(sim.s + sim.direction * _far)
	var at := track.flat_to_world(s, track.wall_from) + Vector3.UP * mark_height
	if camera.is_position_behind(at):
		return
	var p := camera.unproject_position(at).clamp(Vector2(40, 34) * ui, size - Vector2(40, 60) * ui)
	var c := Color(CYAN, smoothstep(AHEAD, AHEAD - 25.0, _far))
	# A mesma seta da placa: vem deitada e vira para cima, para o lado em que a parede está.
	var to := float(sim.direction) * ui
	var path := PackedVector2Array([Vector2(-9, 0), Vector2(-1, 0), Vector2(4, -2), Vector2(6, -7), Vector2(6, -12)])
	for i in path.size():
		path[i] = p + path[i] * Vector2(to, ui)
	draw_polyline(path, Color(0, 0, 0, 0.7 * c.a), 6.0 * ui)
	draw_polyline(path, c, 3.0 * ui)
	var tip := p + Vector2(6.0 * to, -20.0 * ui)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-6, 9) * ui, tip + Vector2(6, 9) * ui]), c)
	_write(font, p + Vector2(0, 14) * ui, "PAREDE %d m" % (ceili(_far / 5.0) * 5), roundi(10.0 * ui), c)
	if _teaching:
		_write(font, Vector2(clampf(p.x, 110.0 * ui, size.x - 110.0 * ui), p.y + 28.0 * ui), "VIRE PARA ELA  ·  MAIS RÁPIDO, MAIS ALTO", roundi(10.0 * ui), c)


func _write(font: Font, middle: Vector2, text: String, px: int, color: Color) -> void:
	var at := middle - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.75 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
