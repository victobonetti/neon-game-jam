@tool
class_name TitleFrame
extends Control
## A moldura da tela de início (ADR-96): o painel preto de corte inclinado, os riscos dos cantos e a
## barra vermelha que escorrega até o item apontado.

const PANEL := Color(0.043, 0.043, 0.05)
const RED := Color(0.92, 0.1, 0.15)
const LINE := Color(0.55, 0.5, 0.48, 0.5)
const LEFT := 40.0

var target: Control  ## item apontado; null = sem barra
var _bar := Rect2()


## O x do corte na altura `y`: no alto o painel é mais largo.
func cut(y: float) -> float:
	var wide := 0.32 * maxf(0.0, size.x - 640.0)
	return lerpf(372.0, 272.0, y / maxf(1.0, size.y)) + wide


func _process(delta: float) -> void:
	if target == null or not target.is_visible_in_tree():
		return
	var want := Rect2(target.global_position - global_position, target.size)
	want.position.x = LEFT
	want.size.x = maxf(want.size.x + 30.0, 150.0)
	if _bar == want:
		return
	_bar = want if _bar.size == Vector2.ZERO else Rect2(_bar.position.lerp(want.position, 1.0 - exp(-22.0 * delta)), _bar.size.lerp(want.size, 1.0 - exp(-22.0 * delta)))
	if _bar.position.distance_to(want.position) + _bar.size.distance_to(want.size) < 0.3:
		_bar = want
	queue_redraw()


func _draw() -> void:
	var h := size.y
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(cut(0), 0), Vector2(cut(h), h), Vector2(0, h)]), PANEL)
	draw_line(Vector2(cut(0), 0), Vector2(cut(h), h), RED, 1.5, true)
	for y: float in [11.0, h - 19.0]:
		for i in 3:
			var x := 6.0 + i * 11.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 5, y - 4), Vector2(x + 12, y - 4), Vector2(x + 7, y + 4), Vector2(x, y + 4)]), RED)
		draw_line(Vector2(46, y), Vector2(cut(y) - 14.0, y), LINE, 1.0)
	if target != null and _bar.size != Vector2.ZERO:
		var a := _bar.position
		var b := _bar.end
		draw_colored_polygon(PackedVector2Array([a, Vector2(b.x + 7, a.y), Vector2(b.x - 7, b.y), Vector2(a.x, b.y)]), RED)
		var mid := (a.y + b.y) * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(a.x + 8, mid - 5), Vector2(a.x + 16, mid), Vector2(a.x + 8, mid + 5)]), PANEL)
