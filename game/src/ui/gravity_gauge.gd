class_name GravityGauge
extends Control
## Bússola da gravidade do Universo Torcido (ADR-103): o traço é o asfalto, a seta aponta para o chão do
## mundo, visto da moto. Ao lado, o trecho de agora e, chegando perto da virada, o próximo.

const RED := Color(1.0, 0.16, 0.24)
const INK := Color(1.0, 0.92, 0.88)
const WARN := 130.0  ## m antes da virada
const R := 15.0
const NOTES := {&"normal": "", &"parede": "puxa para baixo", &"teto": "de cabeça para baixo", &"mergulho": "embala", &"subida": "segura"}

var sim: BikeSim
var _zone := &""
var _pop := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## O próximo trecho no sentido da moto: [id, distância em m].
static func next_zone(track: TorcidoTrack, s: float, direction: int) -> Array:
	var length := track.length()
	var now := track.zone_at(s)
	var best := [now, INF]
	for i in track.zones.size():
		var gate := float(track.zones[i][0])
		var far := fposmod((gate - s) * direction, length)
		if far < float(best[1]):
			best = [track.zones[i][1] if direction > 0 else track.zones[posmod(i - 1, track.zones.size())][1], far]
	return best


func _process(delta: float) -> void:
	_pop = maxf(0.0, _pop - delta / maxf(Engine.time_scale, 0.01) * 1.4)
	if sim == null or not sim.track is TorcidoTrack:
		return
	var zone := (sim.track as TorcidoTrack).zone_at(sim.s)
	if zone != _zone:
		if _zone != &"":
			_pop = 1.0
			Sfx.play(self, &"whoosh", -14.0, 0.6)
		_zone = zone
	queue_redraw()


func _draw() -> void:
	if sim == null or _zone == &"":
		return
	var track := sim.track as TorcidoTrack
	var ui := MobileMode.ui_scale()
	draw_set_transform(Vector2(14.0, 12.0) * ui, 0.0, Vector2.ONE * ui)
	var font := ThemeDB.fallback_font
	var c := Vector2(R, R)
	draw_circle(c, R + 2.0, Color(0.03, 0.0, 0.02, 0.6))
	draw_arc(c, R + 2.0, 0.0, TAU, 28, Color(RED, 0.9), 1.0 + 1.5 * _pop)
	# O chão do mundo visto de trás da moto: x = direita dela, y = para baixo na tela.
	var right := track.outward(sim.s) * sim.direction
	var up := sim.world_up()
	var down := Vector2(-right.y, up.y)
	var steep := 1.0 - down.length()
	draw_line(c + Vector2(-9, 8), c + Vector2(9, 8), INK, 2.0)
	draw_line(c + Vector2(0, 8), c + Vector2(0, 2), Color(INK, 0.6), 2.0)
	if down.length() > 0.25:
		var d := down.normalized()
		var tip := c + d * 12.0
		var side := Vector2(-d.y, d.x)
		draw_line(c - d * 5.0, tip - d * 4.0, RED, 2.5)
		draw_colored_polygon(PackedVector2Array([tip, tip - d * 6.0 + side * 4.5, tip - d * 6.0 - side * 4.5]), RED)
	else:
		draw_arc(c, 5.0 + 3.0 * steep, 0.0, TAU, 16, RED, 2.5)  # mergulho ou subida a pino
	var x := R * 2.0 + 9.0
	draw_string_outline(font, Vector2(x, 13.0), TorcidoTrack.ZONES[_zone], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(x, 13.0), TorcidoTrack.ZONES[_zone], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK.lerp(RED, _pop))
	var next := next_zone(track, sim.s, sim.direction)
	var text: String = NOTES[_zone]
	var color := Color(INK, 0.65)
	if float(next[1]) < WARN:
		text = "› %s  %d m" % [TorcidoTrack.ZONES[next[0]], roundi(float(next[1]) / 10.0) * 10]
		color = RED
	draw_string_outline(font, Vector2(x, 27.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(x, 27.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, color)
