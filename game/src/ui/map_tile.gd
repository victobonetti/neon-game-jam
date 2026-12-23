class_name MapTile
extends Button
## Um mapa para escolher (ADR-104): o traçado da pista de verdade, visto de cima e um pouco de lado, e
## o nome. Aceso = entra no sorteio da partida.

const SIZE := Vector2(138, 62)
const COLORS := {"anel": Color(0.31, 1.0, 0.88), "serra": Color(1.0, 0.72, 0.36), "brejo": Color(0.45, 0.62, 1.0), "torcido": Color(1.0, 0.2, 0.28)}

static var _plans := {}  ## id → pontos de 0 a 1

var id := ""
var note := ""  ## rounds em que ele cai, na ordem escolhida (ADR-105)


static func plan(map: String) -> PackedVector2Array:
	if _plans.has(map):
		return _plans[map]
	var track: RingTrack = {"serra": SerraTrack, "brejo": BrejoTrack, "torcido": TorcidoTrack}.get(map, RingTrack).new()
	var out := PackedVector2Array()
	var box := Rect2()
	for i in 97:
		var p := track.to_world(track.length() * i / 96.0, 0.0)
		var q := Vector2(p.x - p.z * 0.35, p.z * 0.6 - p.y)
		box = Rect2(q, Vector2.ZERO) if i == 0 else box.expand(q)
		out.append(q)
	for i in out.size():
		out[i] = (out[i] - box.get_center()) / maxf(box.size.x / 1.9, box.size.y)
	_plans[map] = out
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
	var over := is_hovered() and not disabled
	draw_rect(Rect2(Vector2.ZERO, size), TitleFrame.PANEL.lerp(color, 0.2 if button_pressed else (0.08 if over else 0.02)))
	draw_rect(Rect2(Vector2.ZERO, size).grow(-0.75), color if button_pressed else Color(TitleLogo.CREAM, 0.5 if over else 0.18), false, 1.5)
	var center := Vector2(size.x * 0.5, size.y * 0.5 - 7.0)
	var line := PackedVector2Array()
	for p in plan(id):
		line.append(center + p * 38.0)
	draw_polyline(line, Color(color, 0.3) if button_pressed else Color(TitleLogo.CREAM, 0.08), 5.0, true)
	draw_polyline(line, color.lightened(0.25) if button_pressed else Color(TitleLogo.CREAM, 0.35), 1.5, true)
	if note != "":
		draw_string(get_theme_default_font(), Vector2(6, 13), note, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12.0, 10, color.lightened(0.4))
	var name: String = CampaignRun.MAPS[StringName(id)]
	draw_string(get_theme_default_font(), Vector2(0, size.y - 6.0), name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, TitleLogo.CREAM if button_pressed else Color(TitleLogo.CREAM, 0.45))
