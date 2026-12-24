class_name ZoneHud
extends Control
## A zona na tela (ADR-124): a pista esticada numa faixa no alto, com a parte a salvo acesa e você nela, e, do
## lado de fora, a borda da tela roxa e por onde voltar.

const WIDE := 150.0
const SAFE := Color(0.35, 0.95, 1.0)
const STORM := Color(0.85, 0.15, 0.9)
const INK := Color(0.96, 0.92, 0.88)
const TOP := 28.0

var zone: ArenaZone
var referee: Node
var _out := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var t: float = referee.get("clock")
	var me: Object = referee.get("fighters")[0]
	visible = zone.warned(t) and not referee.get("over") and not me.get("down")
	if not visible:
		return
	_out = move_toward(_out, 1.0 if zone.outside((me.get("sim") as BikeSim).s, t) else 0.0, delta * 5.0)
	queue_redraw()


## Para onde é a volta mais curta a partir de `s`, andando em `direction`: [m até a zona, é para trás?].
static func way_back(z: ArenaZone, s: float, direction: int, t: float) -> Array:
	var off := z.offset(s)
	return [maxf(0.0, absf(off) - z.half(t)), signf(off) == float(direction)]


func _draw() -> void:
	var t: float = referee.get("clock")
	var sim: BikeSim = referee.get("fighters")[0].get("sim")
	var ui := MobileMode.ui_scale()
	var wide := WIDE * ui
	var left := (size.x - wide) * 0.5
	var y := TOP * ui
	var half := zone.half(t) / zone.length * wide
	var mid := size.x * 0.5
	if _out > 0.0:
		var beat := 0.75 + 0.25 * sin(t * 9.0)
		var deep := 46.0 * ui
		var edge := Color(STORM, 0.55 * _out * beat)
		var none := Color(STORM, 0.0)
		for side in 2:
			var x0 := 0.0 if side == 0 else size.x
			var x1 := deep if side == 0 else size.x - deep
			draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, size.y), Vector2(x0, size.y)]), PackedColorArray([edge, none, none, edge]))
		draw_rect(Rect2(Vector2.ZERO, size), Color(STORM, 0.1 * _out))
	draw_rect(Rect2(left - 1, y - 1, wide + 2, 6 * ui + 2), Color(0.02, 0.02, 0.05, 0.8))
	draw_rect(Rect2(left, y, wide, 6 * ui), Color(STORM, 0.6) if t >= zone.begins else Color(SAFE, 0.35))
	draw_rect(Rect2(mid - half, y, half * 2.0, 6 * ui), Color(SAFE, 0.85))
	var x := mid + zone.offset(sim.s) / zone.length * wide
	var ahead := 4.0 * ui * sim.direction  # a ponta mostra para onde você anda
	draw_colored_polygon(PackedVector2Array([Vector2(x + ahead, y + 3 * ui), Vector2(x - ahead, y - 2 * ui), Vector2(x - ahead, y + 8 * ui)]), INK)
	var text := ""
	var color := INK
	if zone.outside(sim.s, t):
		var way := way_back(zone, sim.s, sim.direction, t)
		text = "A ZONA FECHOU!" if zone.half(t) < 1.0 else ("FORA DA ZONA: %s, %d m" % ["DÊ MEIA-VOLTA" if way[1] else "SIGA EM FRENTE", ceili(way[0])])
		color = Color(1.0, 0.55, 1.0)
	elif t < zone.begins:
		text = "A ZONA FECHA EM %d s" % ceili(zone.next_change(t))
	elif zone.closing(t):
		text = "A ZONA ESTÁ FECHANDO"
		color = Color(1.0, 0.82, 0.32)
	else:
		text = "FECHA MAIS EM %d s" % ceili(zone.next_change(t))
	var font := get_theme_default_font()
	var big := int((15.0 if zone.outside(sim.s, t) else 9.0) * ui)
	var at := Vector2(0, y + 9 * ui + big)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, 4, Color(0, 0, 0, 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, color)
