class_name SkillIcon
extends Control
## O desenho de cada skill (ADR-97): ampulheta, vulto e onda. Igual na escolha, na tela e no toque.

var id := SkillCatalog.TEMPO
var color := Color.WHITE


func _draw() -> void:
	paint(self, id, size * 0.5, minf(size.x, size.y) * 0.5, color)


static func paint(on: CanvasItem, skill: StringName, c: Vector2, r: float, ink: Color) -> void:
	var line := maxf(1.0, r * 0.13)
	match skill:
		SkillCatalog.FANTASMA:
			# Capuz com a barra em farrapos e riscos de velocidade atrás.
			var body := PackedVector2Array()
			for k in 13:
				var a := PI + PI * k / 12.0
				body.append(c + Vector2(cos(a) * 0.52, -0.2 + sin(a) * 0.62) * r)
			for p: Vector2 in [Vector2(0.52, 0.72), Vector2(0.3, 0.46), Vector2(0.12, 0.78), Vector2(-0.1, 0.48), Vector2(-0.3, 0.76), Vector2(-0.52, 0.5)]:
				body.append(c + p * r)
			on.draw_colored_polygon(body, ink)
			var dark := Color(0.03, 0.03, 0.07, ink.a)
			for x: float in [-0.02, 0.3]:
				on.draw_circle(c + Vector2(x, -0.2) * r, r * 0.1, dark)
			for y: float in [-0.35, 0.02, 0.38]:
				on.draw_line(c + Vector2(-1.0, y) * r, c + Vector2(-0.64, y) * r, ink, line)
		SkillCatalog.PULSO:
			on.draw_circle(c, r * 0.2, ink)
			on.draw_arc(c, r * 0.5, 0.0, TAU, 28, ink, line * 1.3)
			for k in 4:
				var a := TAU * k / 4.0 + 0.2
				on.draw_arc(c, r * 0.86, a, a + 1.17, 10, Color(ink, ink.a * 0.75), line)
		_:
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.55, -0.72) * r, c + Vector2(0.55, -0.72) * r, c]), ink)
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.55, 0.72) * r, c, c + Vector2(0.55, 0.72) * r]), ink)
			for y: float in [-0.82, 0.82]:
				on.draw_line(c + Vector2(-0.7, y) * r, c + Vector2(0.7, y) * r, ink, line * 1.3)
