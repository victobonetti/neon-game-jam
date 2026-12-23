extends Control
## Plaquinha de cada jogador (ADR-78): o nome, na cor da moto, colado acima da barra de vida; na arena,
## também os pontos e a coroa de quem lidera. Aliados aparecem de longe.

const RANGE := 90.0
const ALLY_RANGE := 260.0
const HEAD := 2.05  ## m: mesma altura das barras de `combat_feedback.gd`
const MARKER_FROM := 22.0  ## m: daqui para longe há a seta da postura entre a barra e o nome
const GOLD := Color(1.0, 0.82, 0.32)

var session: Node3D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var client: PvpClient = session.get("client")
	var camera := get_viewport().get_camera_3d()
	if client == null or camera == null or client.nicks.size() < 2:
		return
	var watching := int(session.get("spectator").get("watching")) if session.get("spectator") != null else -1
	var fighters: Array = session.get("referee").get("fighters")
	var font := ThemeDB.fallback_font
	var ally := client.mode == PvpMatch.HUNT
	for i in range(1, mini(client.nicks.size(), fighters.size())):
		var f: Object = fighters[i]
		if f.get("down") or i == watching:
			continue
		var head := (f.get("node") as Node3D).global_position + (f.get("sim") as BikeSim).world_up() * HEAD
		var far := camera.global_position.distance_to(head)
		if far > (ALLY_RANGE if ally else RANGE) or camera.is_position_behind(head):
			continue
		var ui := MobileMode.ui_scale()
		var at := camera.unproject_position(head)
		if watching > 0:
			_bars(at, f, clampf(420.0 / far, 16.0, 40.0) * ui, ui)  # na plateia o resto da HUD está desligado
		var points := "  %d" % client.scores[i] if client.mode == PvpMatch.ARENA and i < client.scores.size() else ""
		var size := int((12.0 if far < 45.0 else 10.0) * ui)
		var width := font.get_string_size(client.nicks[i] + points, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var base := at - Vector2(width * 0.5, 5.0 * ui + (12.0 if far > MARKER_FROM and watching <= 0 else 0.0))
		draw_rect(Rect2(base - Vector2(3, size * 0.9), Vector2(width + 6, size * 1.15)), Color(0.02, 0.02, 0.06, 0.55))
		_text(font, base, client.nicks[i], size, (f.get("team") as Color).lerp(Color.WHITE, 0.5))
		if points != "":
			_text(font, base + Vector2(font.get_string_size(client.nicks[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, 0), points, size, GOLD)
			if int(client.round_data.get("crown", -1)) == i:
				var c := base + Vector2(width * 0.5, -size * 0.9 - 5.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 4), c + Vector2(-6, -3), c + Vector2(-3, 0), c + Vector2(0, -5), c + Vector2(3, 0),
						c + Vector2(6, -3), c + Vector2(6, 4)]), GOLD)


func _text(font: Font, at: Vector2, text: String, size: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Piloto em cima, moto embaixo.
func _bars(at: Vector2, f: Object, w: float, ui: float) -> void:
	for row in 2:
		var part := "rider" if row == 0 else "machine"
		var ratio := clampf(float(f.get(part)) / float(f.get("max_" + part)), 0.0, 1.0)
		var origin := at + Vector2(-w * 0.5, 4.0 * ui * row)
		draw_rect(Rect2(origin - Vector2.ONE, Vector2(w + 2, 3.0 * ui + 2)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(origin, Vector2(w * ratio, 3.0 * ui)), Color(1.0, 0.7, 0.25) if row == 0 else Color(0.31, 1.0, 0.88))
