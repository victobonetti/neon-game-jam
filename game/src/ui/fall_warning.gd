extends Control
## Aviso de queda do mapa (ADR-62). Quando o jogador cai:
## - a tela escurece pelas bordas e passa uma estática ciano e magenta;
## - "QUEDA!" pisca grande no meio, com o dano na moto embaixo;
## - uma barra mostra quanto falta para voltar ("VOLTANDO À PISTA");
## - na volta, um clarão ciano e "DE VOLTA" sobem e somem enquanto a moto pisca imune.
## Também avisa antes: perto da boca da fenda e devagar demais para cruzar, "FENDA!" em âmbar.

const PINK := Color(1.0, 0.3, 0.6)
const CYAN := Color(0.35, 0.95, 1.0)
const AMBER := Color(1.0, 0.72, 0.2)

var referee: Node
var _t := 0.0
var _fall_t := -1.0  ## s desde a queda (−1 = não caiu)
var _back_t := -1.0  ## s desde a volta
var _damage := 0.0
var _danger := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if referee != null:
		referee.connect("fell", _on_fell)
		referee.connect("respawned", _on_respawned)


func _on_fell(index: int, _point: Vector3) -> void:
	if index != 0:
		return
	_fall_t = 0.0
	_back_t = -1.0
	var f: Object = referee.call("player")
	var safe: bool = bool(f.call("boosted", float(referee.get("clock")))) or bool(f.get("down"))
	_damage = 0.0 if safe else float((referee.get("rules") as JoustRules).fall_machine)


func _on_respawned(index: int, _point: Vector3) -> void:
	if index != 0:
		return
	_fall_t = -1.0
	_back_t = 0.0


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_t += real
	if _fall_t >= 0.0:
		_fall_t += real
	if _back_t >= 0.0:
		_back_t += real
		if _back_t > 1.4:
			_back_t = -1.0
	_danger = move_toward(_danger, 1.0 if _near_gap() else 0.0, real * 4.0)
	queue_redraw()


## Na margem, indo para a boca e devagar demais para o salto.
func _near_gap() -> bool:
	if referee == null:
		return false
	var sim: BikeSim = (referee.call("player") as Object).get("sim")
	if sim.mode != BikeSim.Mode.FIELD or sim.track.field == null:
		return false
	var f := sim.track.field
	var p := sim.field_pos
	var d := f.gap_distance(p.x, p.z)
	if d > 14.0:
		return false
	var toward := (f.center_z(p.x) - p.z) * sim.forward_vector().z > 0.0
	return toward and sim.speed < SerraField.JUMP_SPEED + 2.0


func _draw() -> void:
	var size := get_viewport_rect().size
	var ui := MobileMode.ui_scale()
	var font := ThemeDB.fallback_font
	if _danger > 0.01 and _fall_t < 0.0:
		var blink := 0.6 + 0.4 * sin(_t * 14.0)
		_centered(font, "FENDA!", size * Vector2(0.5, 0.3), int(18.0 * ui), Color(AMBER, _danger * blink))
		_centered(font, "acelere ou desvie", size * Vector2(0.5, 0.3) + Vector2(0, 14.0 * ui), int(9.0 * ui), Color(1, 1, 1, _danger * 0.8))
	if _fall_t >= 0.0:
		var a := clampf(_fall_t / 0.2, 0.0, 1.0)
		# Bordas escuras puxadas para o rosa e a estática.
		var edge := 0.55 * a
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.0, 0.08, 0.35 * a))
		for k in 6:
			var w := size.x * (0.06 + 0.035 * k)
			var c := Color(PINK, edge * (0.22 - 0.03 * k))
			draw_rect(Rect2(0, 0, w, size.y), c)
			draw_rect(Rect2(size.x - w, 0, w, size.y), c)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(_t * 30.0)
		for k in 26:
			var y := rng.randf() * size.y
			draw_rect(Rect2(rng.randf() * size.x * 0.7, y, rng.randf_range(20.0, 160.0), 1.0 + rng.randf() * 2.0),
					Color(CYAN if k % 2 == 0 else PINK, 0.25 * a))
		var pop := 1.0 + 0.5 * maxf(0.0, 1.0 - _fall_t / 0.18)
		var blink := 0.75 + 0.25 * sin(_t * 18.0)
		var mid := size * Vector2(0.5, 0.42)
		_centered(font, "QUEDA!", mid, int(30.0 * ui * pop), Color(PINK.lightened(0.2), a * blink))
		if _damage > 0.0:
			_centered(font, "MOTO  −%d" % int(_damage), mid + Vector2(0, 22.0 * ui), int(12.0 * ui), Color(CYAN, a))
		var k2 := clampf(_fall_t / BikeSim.FALL_TIME, 0.0, 1.0)
		var bw := 120.0 * ui
		var bar := Rect2(mid + Vector2(-bw * 0.5, 34.0 * ui), Vector2(bw, 3.0 * ui))
		draw_rect(bar, Color(0, 0, 0, 0.6 * a))
		draw_rect(Rect2(bar.position, Vector2(bw * k2, bar.size.y)), Color(CYAN, a))
		_centered(font, "VOLTANDO À PISTA", mid + Vector2(0, 50.0 * ui), int(8.0 * ui), Color(1, 1, 1, 0.8 * a))
	if _back_t >= 0.0:
		var f := 1.0 - clampf(_back_t / 0.35, 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(CYAN.lightened(0.4), 0.55 * f * f))
		var b := clampf(1.0 - (_back_t - 0.6) / 0.8, 0.0, 1.0)
		_centered(font, "DE VOLTA", size * Vector2(0.5, 0.38) - Vector2(0, _back_t * 18.0 * ui), int(16.0 * ui), Color(CYAN, b))


func _centered(font: Font, text: String, at: Vector2, size: int, color: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var origin := at - Vector2(w * 0.5, 0.0)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(3, size / 5), Color(0, 0, 0, 0.85 * color.a))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
