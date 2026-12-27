class_name MobilityHud
extends Control
## O que o campo de provas mostra (ADR-179): velocidade, energia, o ângulo entre o nariz e a trajetória, a vista
## de cima dos últimos segundos e a medida da última manobra.

const MAP := 104.0
const MAP_SCALE := 0.5  ## px por metro
const HOVER_KEYS := "WASD deslizar   MOUSE apontar   ESPAÇO impulso   CLIQUE atirar   1 a 4 motos   P pvp   T rastro   R recomeçar   ESC ajustes"
const PVP_KEYS := "WASD pilotar   MOUSE apontar   ESPAÇO impulso ou slide   CLIQUE atirar   ESC sala"
const KEYS := "WASD pilotar   ESPAÇO slide (segurar: cavalo de pau)   Q impulso   CLIQUE atirar   1 a 4 motos   P pvp   T rastro   R recomeçar   ESC ajustes"

var sim: MobilitySim
var net: MobilityNet
var path: Array[Vector3] = []  ## x, z, rumo do nariz
var note := ""
var note_left := 0.0
var bumps := 0
var hits := 0
var hurt := 0.0  ## 1 ao levar um tiro
var landed := 0.0  ## 1 ao acertar um
var feed: Array = []  ## [texto, s que faltam]
var free := true  ## o mouse ainda não está preso


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(text: String) -> void:
	note = text
	note_left = 3.5


func tell(text: String) -> void:
	feed.append([text, 4.0])
	if feed.size() > 4:
		feed.pop_front()


func _process(delta: float) -> void:
	hurt = maxf(0.0, hurt - delta * 2.5)
	landed = maxf(0.0, landed - delta * 5.0)
	for f: Array in feed:
		f[1] -= delta
	feed = feed.filter(func(f: Array) -> bool: return f[1] > 0.0)
	note_left = maxf(0.0, note_left - delta)
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var c := size * 0.5
	var mobile := MobileMode.active()
	var pvp := net != null and net.in_room()
	if hurt > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(TitleLogo.RED, 0.28 * hurt))
	draw_arc(c, 7.0 + 4.0 * landed, 0.0, TAU, 20, MenuPage.GOLD if landed > 0.0 else Color(TitleLogo.CREAM, 0.8), 1.2 + 1.5 * landed)
	draw_circle(c, 1.3, TitleLogo.CREAM)
	# Velocidade, energia e ângulo, embaixo ao centro.
	var y := size.y - (34.0 if not mobile else 20.0)
	_text(font, Vector2(c.x - 80.0, y), "%d" % roundi(sim.speed() * 3.6), 30, TitleLogo.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 80.0)
	_text(font, Vector2(c.x + 5.0, y), "km/h", 10, TitleLogo.CREAM)
	draw_rect(Rect2(c.x + 5.0, y - 20.0, 72.0, 4.0), Color(MenuPage.FIELD, 0.8))
	draw_rect(Rect2(c.x + 5.0, y - 20.0, 72.0 * sim.energy / MobilitySim.ENERGY, 4.0), MenuPage.GOLD)
	var off := roundi(rad_to_deg(sim.slip()))
	_text(font, Vector2(c.x + 34.0, y), "%d° de lado" % absi(off), 10, MenuPage.GOLD if absi(off) > 8 else Color(TitleLogo.CREAM, 0.7))
	if note_left > 0.0:
		_text(font, Vector2(0.0, 62.0), note, 13, Color(MenuPage.GOLD, minf(1.0, note_left)), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_text(font, Vector2(12.0, 20.0), "%s  •  %s" % [sim.tune.title(), ["PELA CÂMERA", "PELO GUIDÃO", "DESLIZA DE LADO"][sim.tune.scheme]], 12, TitleLogo.CREAM)
	if pvp:
		_score(font)
	else:
		_text(font, Vector2(12.0, 34.0), "MUROS %d   ALVOS %d" % [bumps, hits], 9, Color(TitleLogo.CREAM, 0.7))
	if not pvp:
		_map(Vector2(12.0, size.y - MAP - 26.0) if not mobile else Vector2(12.0, 44.0), 1.0 if not mobile else 0.7)
	if mobile:
		return
	_text(font, Vector2(0.0, size.y - 8.0), PVP_KEYS if pvp else (HOVER_KEYS if sim.tune.scheme == MobilityTune.HOVER else KEYS), 9, Color(TitleLogo.CREAM, 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if free:
		_text(font, Vector2(0.0, c.y - 40.0), "CLIQUE PARA PILOTAR", 16, TitleLogo.CREAM, HORIZONTAL_ALIGNMENT_CENTER, size.x)


## A sala: código, placar, sua vida e quem derrubou quem.
func _score(font: Font) -> void:
	_text(font, Vector2(12.0, 34.0), "SALA %s   ATÉ %d" % [net.code, net.goal], 9, Color(TitleLogo.CREAM, 0.7))
	var order := net.players.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return net.players[a].k > net.players[b].k)
	var y := 52.0
	for i: int in order:
		var p: Dictionary = net.players[i]
		draw_rect(Rect2(12.0, y - 9.0, 5.0, 10.0), MobilityBike.colors(i).blue)
		_text(font, Vector2(22.0, y), "%d  %s" % [p.k, "VOCÊ" if i == net.you else p.nick], 11, MenuPage.GOLD if i == net.you else TitleLogo.CREAM)
		y += 15.0
	if net.players.size() < 2:
		_text(font, Vector2(0.0, size.y * 0.5 + 60.0), "ESPERANDO ALGUÉM ENTRAR. CÓDIGO: %s" % net.code, 13, TitleLogo.CREAM, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for i in feed.size():
		_text(font, Vector2(0.0, 52.0 + 14.0 * i), feed[i][0], 10, Color(TitleLogo.CREAM, minf(1.0, feed[i][1])), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 12.0)
	var hp := float(net.players.get(net.you, {}).get("hp", 0)) / MobilityRoom.HEALTH
	var at := Vector2(size.x * 0.5 - 77.0, size.y - (64.0 if not MobileMode.active() else 50.0))
	draw_rect(Rect2(at, Vector2(154.0, 5.0)), Color(MenuPage.FIELD, 0.8))
	draw_rect(Rect2(at, Vector2(154.0 * hp, 5.0)), TitleLogo.RED)


## Vista de cima: dourado = por onde ela andou; creme = para onde o nariz apontava.
func _map(at: Vector2, k: float) -> void:
	var side := MAP * k
	draw_rect(Rect2(at, Vector2.ONE * side), Color(MenuPage.FIELD, 0.75))
	draw_rect(Rect2(at, Vector2.ONE * side), MenuPage.EDGE, false, 1.0)
	var mid := at + Vector2.ONE * side * 0.5
	var box := Rect2(at, Vector2.ONE * side).grow(-3.0)
	var line := PackedVector2Array()
	for i in path.size():
		var p := mid + (Vector2(path[i].x, path[i].y) - sim.pos) * MAP_SCALE * k
		if not box.has_point(p):
			continue
		line.append(p)
		if i % 8 == 0:
			draw_line(p, p + MobilitySim.dir(path[i].z) * 6.0 * k, Color(TitleLogo.CREAM, 0.55), 1.0)
	if line.size() > 1:
		draw_polyline(line, MenuPage.GOLD, 1.5)
	draw_line(mid, mid + sim.vel.limit_length(60.0) * 0.6 * k, MenuPage.GOLD, 2.0)
	var nose := MobilitySim.dir(sim.yaw)
	draw_colored_polygon(PackedVector2Array([mid + nose * 7.0, mid - nose * 4.0 + nose.orthogonal() * 3.5, mid - nose * 4.0 - nose.orthogonal() * 3.5]), TitleLogo.RED)


func _text(font: Font, at: Vector2, text: String, big: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string_outline(font, at, text, align, width, big, 4, Color(TitleFrame.PANEL, 0.85 * color.a))
	draw_string(font, at, text, align, width, big, color)
