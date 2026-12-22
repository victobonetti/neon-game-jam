extends Control
## O nome de cada jogador acima da moto (ADR-78), na cor dela. Aliados aparecem de longe.

const RANGE := 90.0
const ALLY_RANGE := 260.0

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
		var head := (f.get("node") as Node3D).global_position + Vector3.UP * 2.45
		var far := camera.global_position.distance_to(head)
		if far > (ALLY_RANGE if ally else RANGE) or camera.is_position_behind(head):
			continue
		var text := client.nicks[i]
		var size := 9
		var at := camera.unproject_position(head) - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, 4.0)
		var color := (f.get("team") as Color).lerp(Color.WHITE, 0.45)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
