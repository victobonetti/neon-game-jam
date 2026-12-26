class_name MapTile
extends Button
## Um mapa para escolher (ADR-104): o traçado da pista de verdade, visto de cima e um pouco de lado, e
## o nome. Aceso = entra no sorteio da partida.

const SIZE := Vector2(116, 58)
const COLORS := {"treino": Color(0.93, 0.89, 0.8), "anel": Color(0.31, 1.0, 0.88), "serra": Color(1.0, 0.72, 0.36), "brejo": Color(0.45, 0.62, 1.0), "torcido": Color(1.0, 0.2, 0.28), "metro": Color(0.72, 0.42, 1.0)}

static var _plans := {}  ## id → pontos de 0 a 1

var id := ""
var offered := false  ## numa escolha de um só (ADR-165): apagado não quer dizer desligado, então tudo fica legível
var note := ""  ## rounds em que ele cai, na ordem escolhida (ADR-105)


## O nome na tela. O do treino não está entre os mapas da corrida.
static func title_of(map: StringName) -> String:
	return CampaignRun.MAPS.get(map, "TREINO")


static func plan(map: String) -> PackedVector2Array:
	if _plans.has(map):
		return _plans[map]
	var track: RingTrack = {"serra": SerraTrack, "brejo": BrejoTrack, "torcido": TorcidoTrack, "metro": MetroTrack}.get(map, RingTrack).new()
	var out := PackedVector2Array()
	var box := Rect2()
	var points: Array = range(97).map(func(i: int) -> Vector3: return track.to_world(track.length() * i / 96.0, 0.0))
	if track is MetroTrack:
		points = _metro_plan(track)
	for i in points.size():
		var p: Vector3 = points[i]
		var q := Vector2(p.x - p.z * 0.35, p.z * 0.6 - p.y)
		box = Rect2(q, Vector2.ZERO) if i == 0 else box.expand(q)
		out.append(q)
	for i in out.size():
		out[i] = (out[i] - box.get_center()) / maxf(box.size.x / 1.9, box.size.y)
	_plans[map] = out
	return out


## O círculo e a cruz da LINHA ZERO num traço só: a volta inteira a partir de uma boca, um túnel, um quarto
## de volta por cima do que já está riscado e o outro túnel.
static func _metro_plan(track: RingTrack) -> Array:
	var quarter := track.length() / 4.0
	var out := range(97).map(func(i: int) -> Vector3: return track.to_world(quarter * (0.5 + i / 24.0), 0.0))
	out.append(track.to_world(quarter * 2.5, 0.0))
	out.append_array(range(25).map(func(i: int) -> Vector3: return track.to_world(quarter * (2.5 + i / 24.0), 0.0)))
	out.append(track.to_world(quarter * 1.5, 0.0))
	return out


func _init(map: String = "anel") -> void:
	id = map
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var color: Color = COLORS[id]
	var over := (is_hovered() or has_focus()) and not disabled
	draw_rect(Rect2(Vector2.ZERO, size), TitleFrame.PANEL.lerp(color, 0.2 if button_pressed else (0.08 if over else 0.02)))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-0.75), color if button_pressed else Color(TitleLogo.CREAM, 0.5 if over else 0.18), false, 1.5)
	var center := Vector2(size.x * 0.5, size.y * 0.5 - 7.0)
	var line := PackedVector2Array()
	for p in plan(id):
		line.append(center + p * (size.y - 20.0))
	draw_polyline(line, Color(color, 0.3) if button_pressed else Color(TitleLogo.CREAM, 0.08), 5.0, true)
	draw_polyline(line, color.lightened(0.25) if button_pressed else Color(TitleLogo.CREAM, 0.7 if offered else 0.35), 1.5, true)
	if note != "":
		draw_string(get_theme_default_font(), Vector2(6, 13), note, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12.0, 10, color.lightened(0.4))
	draw_string(get_theme_default_font(), Vector2(0, size.y - 6.0), title_of(StringName(id)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, TitleLogo.CREAM if button_pressed else Color(TitleLogo.CREAM, 0.9 if offered else 0.45))
