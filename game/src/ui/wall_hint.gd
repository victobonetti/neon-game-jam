class_name WallHint
extends Control
## O que o piloto precisa saber da parede de subir (ADR-172), em uma linha acima da mira: que ela vem aí,
## que falta velocidade, e como saltar. As dicas somem depois de aprendidas; o aviso de escorregar, não.

const CYAN := Color(0.35, 0.95, 1.0)
const AMBER := Color(1.0, 0.72, 0.2)
const AHEAD := 70.0  ## m
const TIMES := 3  ## quantas vezes cada dica aparece

static var _seen := {&"up": 0, &"jump": 0}

var sim: BikeSim
var _text := ""
var _color := CYAN
var _alpha := 0.0
var _tip := &""
var _up := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## [dica, texto, cor] de agora; dica vazia = é aviso, aparece sempre.
static func line(p_sim: BikeSim) -> Array:
	var track := p_sim.track
	if track.walls.is_empty() or p_sim.mode != BikeSim.Mode.TRACK:
		return []
	if p_sim.wall_slip > 0.15:
		return [&"", "ESCORREGANDO  ·  ACELERE", AMBER]
	if p_sim.on_wall() > 0.6:
		return [&"jump", "FREIO  ·  SALTA DA PAREDE", CYAN]
	var ahead := track.wrap_s(p_sim.s + p_sim.direction * AHEAD)
	if p_sim.on_wall() <= 0.0 and track.wall_index(ahead) >= 0 and track.wall_index(p_sim.s) < 0:
		return [&"up", "PAREDE À FRENTE  ·  SUBA ACIMA DE %d KM/H" % (roundi(BikeSim.WALL_SPEED * 0.36) * 10), CYAN]
	return []


func _process(delta: float) -> void:
	if sim == null:
		return
	if (sim.on_wall() > 0.6) != _up:
		_up = not _up
		Sfx.play(self, &"whoosh", -12.0, 0.85 if _up else 0.65)
	var now := line(sim)
	var tip: StringName = now[0] if not now.is_empty() else &""
	if tip != _tip and _tip != &"":
		_seen[_tip] += 1
	_tip = tip
	var show := not now.is_empty() and (tip == &"" or int(_seen[tip]) < TIMES)
	if show:
		_text = now[1]
		_color = now[2]
	var before := _alpha
	_alpha = move_toward(_alpha, 1.0 if show else 0.0, delta * 5.0)
	if _alpha > 0.0 or before > 0.0:
		queue_redraw()


func _draw() -> void:
	if _alpha <= 0.0:
		return
	var ui := MobileMode.ui_scale()
	var font := ThemeDB.fallback_font
	var px := roundi(13.0 * ui)
	var wide := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2((size.x - wide) * 0.5, size.y * 0.3)
	draw_string_outline(font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.75 * _alpha))
	draw_string(font, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(_color, _alpha))
