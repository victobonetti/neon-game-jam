class_name WeaponIcon
extends RefCounted
## Silhueta de cada arma (ADR-117), deitada e com a ponta para a direita, em traços que se leem com 16 px
## de altura. `paint` desenha em qualquer Control; `w` = largura total, a altura cabe em `w` × 0,46.


static func paint(on: CanvasItem, id: StringName, c: Vector2, w: float, ink: Color) -> void:
	var r := w * 0.5
	var dark := Color(0.02, 0.02, 0.04, ink.a)
	match id:
		WeaponCatalog.LANCE:  # haste comprida, copo que protege a mão e ponta em coroa
			_poly(on, c, r, [-1.0, -0.05, -0.5, -0.08, -0.5, 0.08, -1.0, 0.05], ink)
			_poly(on, c, r, [-0.5, -0.34, -0.42, -0.34, -0.12, -0.1, 0.78, -0.05, 0.78, 0.05, -0.12, 0.1, -0.42, 0.34, -0.5, 0.34], ink)
			_poly(on, c, r, [0.74, -0.17, 1.0, -0.17, 0.9, 0.0, 1.0, 0.17, 0.74, 0.17], ink)
		WeaponCatalog.SWORD:  # punho, guarda e lâmina de um fio só
			_poly(on, c, r, [-1.0, -0.08, -0.56, -0.08, -0.56, 0.08, -1.0, 0.08], ink)
			_poly(on, c, r, [-0.54, -0.3, -0.42, -0.3, -0.42, 0.3, -0.54, 0.3], ink)
			_poly(on, c, r, [-0.38, -0.12, 0.72, -0.12, 1.0, 0.12, -0.38, 0.12], ink)
		WeaponCatalog.BAT:  # taco que engrossa, com pregos
			_poly(on, c, r, [-1.0, -0.13, -0.92, -0.13, -0.9, -0.06, -0.3, -0.09, 0.3, -0.21, 0.86, -0.22, 1.0, -0.1, 1.0, 0.1, 0.86, 0.22, 0.3, 0.21, -0.3, 0.09, -0.9, 0.06, -0.92, 0.13, -1.0, 0.13], ink)
			for x: float in [0.4, 0.62, 0.84]:
				_poly(on, c, r, [x - 0.05, -0.2, x, -0.42, x + 0.05, -0.2], ink)
				_poly(on, c, r, [x - 0.05, 0.2, x, 0.42, x + 0.05, 0.2], ink)
		WeaponCatalog.AXE:  # cabo e a meia-lua
			_poly(on, c, r, [-1.0, -0.06, 0.86, -0.06, 0.86, 0.06, -1.0, 0.06], ink)
			var moon := PackedVector2Array()
			for k in 11:
				var a := lerpf(-0.15, PI + 0.15, k / 10.0)
				moon.append(c + (Vector2(0.55, -0.02) + Vector2(cos(a) * 0.44, sin(a) * 0.5)) * r)
			for k in 11:
				var a := lerpf(PI + 0.15, -0.15, k / 10.0)
				moon.append(c + (Vector2(0.55, -0.02) + Vector2(cos(a) * 0.4, sin(a) * 0.17)) * r)
			on.draw_colored_polygon(moon, ink)
			_poly(on, c, r, [0.44, -0.24, 0.66, -0.24, 0.66, 0.2, 0.44, 0.2], ink)
		WeaponCatalog.SHIELD:  # punho e o painel curvo na frente
			_poly(on, c, r, [-0.95, -0.2, -0.3, -0.26, -0.16, -0.12, -0.16, 0.16, -0.3, 0.28, -0.95, 0.2], ink)
			for y: float in [-0.12, 0.02, 0.16]:
				_line(on, c, r, [-0.42, y, -0.16, y], dark, 0.05)
			_poly(on, c, r, [0.3, -0.46, 0.55, -0.36, 0.82, -0.12, 0.82, 0.12, 0.55, 0.36, 0.3, 0.46, 0.5, 0.12, 0.5, -0.12], ink)
			for y: float in [-0.2, 0.0, 0.2]:
				_line(on, c, r, [-0.04, y * 0.6, 0.34, y], ink, 0.05)
		WeaponCatalog.GUN:
			_poly(on, c, r, [-0.6, -0.36, 0.72, -0.36, 0.72, -0.08, -0.6, -0.08], ink)
			_poly(on, c, r, [-0.6, -0.12, -0.12, -0.12, -0.26, 0.46, -0.66, 0.46], ink)
			_ring(on, c, r, [-0.18, -0.06, 0.16, -0.06, 0.12, 0.16, -0.16, 0.18], ink)
			_line(on, c, r, [-0.4, -0.22, 0.6, -0.22], dark, 0.05)
		WeaponCatalog.SHOTGUN:  # dois canos, telha e coronha serrada
			_poly(on, c, r, [-0.36, -0.22, 1.0, -0.22, 1.0, -0.06, -0.36, -0.06], ink)
			_poly(on, c, r, [-0.36, -0.02, 1.0, -0.02, 1.0, 0.12, -0.36, 0.12], ink)
			_poly(on, c, r, [0.12, 0.08, 0.6, 0.08, 0.54, 0.24, 0.16, 0.24], ink)
			_poly(on, c, r, [-0.3, -0.22, -0.3, 0.14, -0.52, 0.18, -0.86, 0.46, -1.0, 0.28, -0.7, -0.08, -0.46, -0.22], ink)
			_ring(on, c, r, [-0.3, 0.12, -0.06, 0.12, -0.08, 0.28, -0.26, 0.28], ink)
		WeaponCatalog.FIRE:  # escapamento cuspindo fogo
			_poly(on, c, r, [-1.0, -0.14, -0.3, -0.14, -0.3, 0.14, -1.0, 0.14], ink)
			_line(on, c, r, [-0.5, -0.2, -0.5, 0.2], dark, 0.06)
			_poly(on, c, r, [-0.22, -0.14, 0.1, -0.4, 0.28, -0.26, 0.62, -0.42, 0.62, -0.18, 1.0, -0.08, 0.7, 0.08, 0.78, 0.34, 0.38, 0.22, 0.1, 0.4, -0.22, 0.14], ink)
			_poly(on, c, r, [-0.1, -0.05, 0.16, -0.14, 0.46, 0.0, 0.16, 0.14, -0.1, 0.05], dark)
		WeaponCatalog.MACHINE_GUN:
			_poly(on, c, r, [-0.5, -0.24, 0.36, -0.24, 0.36, 0.06, -0.5, 0.06], ink)
			_poly(on, c, r, [0.36, -0.16, 1.0, -0.16, 1.0, -0.04, 0.36, -0.04], ink)
			_poly(on, c, r, [-0.54, -0.18, -1.0, -0.12, -1.0, 0.24, -0.86, 0.24, -0.54, 0.02], ink)
			_poly(on, c, r, [-0.42, 0.04, -0.2, 0.04, -0.28, 0.44, -0.5, 0.44], ink)
			_poly(on, c, r, [0.0, 0.04, 0.24, 0.04, 0.34, 0.42, 0.1, 0.46], ink)
			_poly(on, c, r, [-0.2, -0.4, 0.16, -0.4, 0.16, -0.28, -0.2, -0.28], ink)
			_line(on, c, r, [0.84, -0.16, 0.84, -0.32], ink, 0.07)
		WeaponCatalog.BAZOOKA:  # tubo com o cone atrás e o foguete saindo
			_poly(on, c, r, [-0.72, -0.16, 0.5, -0.16, 0.5, 0.12, -0.72, 0.12], ink)
			_poly(on, c, r, [-1.0, -0.32, -0.72, -0.16, -0.72, 0.12, -1.0, 0.28], ink)
			_poly(on, c, r, [0.54, -0.2, 0.72, -0.2, 1.0, -0.02, 0.72, 0.16, 0.54, 0.16], ink)
			_poly(on, c, r, [-0.2, 0.1, 0.0, 0.1, -0.06, 0.44, -0.26, 0.44], ink)
			_poly(on, c, r, [0.06, -0.38, 0.34, -0.38, 0.34, -0.2, 0.06, -0.2], ink)
		WeaponCatalog.NUKE:  # o trevo da radiação
			on.draw_circle(c, r * 0.46, ink)
			on.draw_circle(c, r * 0.4, dark)
			for k in 3:
				var fan := PackedVector2Array()
				for j in 7:
					fan.append(c + Vector2.from_angle(TAU * k / 3.0 - PI * 0.5 - 0.5 + j / 6.0) * r * 0.36)
				for j in 4:
					fan.append(c + Vector2.from_angle(TAU * k / 3.0 - PI * 0.5 + 0.5 - j / 3.0) * r * 0.13)
				on.draw_colored_polygon(fan, ink)
			on.draw_circle(c, r * 0.08, ink)
		WeaponCatalog.FLASH:  # lata deitada com as janelas acesas e raios saindo
			_poly(on, c, r, [-0.72, -0.2, -0.6, -0.27, -0.42, -0.27, -0.42, 0.27, -0.6, 0.27, -0.72, 0.2], ink)
			_ring(on, c, r, [-0.38, -0.2, 0.12, -0.2, 0.12, 0.2, -0.38, 0.2], ink)
			_poly(on, c, r, [-0.28, -0.1, 0.02, -0.1, 0.02, 0.1, -0.28, 0.1], ink)
			_poly(on, c, r, [0.16, -0.27, 0.32, -0.27, 0.4, -0.12, 0.4, 0.12, 0.32, 0.27, 0.16, 0.27], ink)
			for ray: Array in [[0.54, 0.0, 0.98, 0.0], [0.5, -0.2, 0.84, -0.42], [0.5, 0.2, 0.84, 0.42]]:
				_line(on, c, r, ray, ink, 0.08)
		WeaponCatalog.CROSSBOW:  # de cima: arco varrido, corda em V e o virote
			_poly(on, c, r, [-1.0, -0.09, 0.34, -0.06, 0.34, 0.06, -1.0, 0.09], ink)
			_poly(on, c, r, [0.36, -0.05, 0.78, -0.05, 0.76, -0.15, 1.0, 0.0, 0.76, 0.15, 0.78, 0.05, 0.36, 0.05], ink)
			for s: float in [-1.0, 1.0]:
				_poly(on, c, r, [0.3, s * 0.02, 0.44, s * 0.02, 0.4, s * 0.24, 0.06, s * 0.46, 0.02, s * 0.4, 0.26, s * 0.2], ink)
				_line(on, c, r, [0.04, s * 0.43, -0.42, s * 0.05], ink, 0.045)
		WeaponCatalog.DRONE:  # de frente: olho, braços e rotores
			_poly(on, c, r, [-0.34, -0.06, -0.2, -0.24, 0.2, -0.24, 0.34, -0.06, 0.2, 0.2, -0.2, 0.2], ink)
			on.draw_circle(c + Vector2(0, -0.02) * r, r * 0.12, dark)
			on.draw_circle(c + Vector2(0, -0.02) * r, r * 0.06, ink)
			_poly(on, c, r, [-0.05, 0.22, 0.05, 0.22, 0.04, 0.44, -0.04, 0.44], ink)
			for s: float in [-1.0, 1.0]:
				_line(on, c, r, [s * 0.3, -0.1, s * 0.68, -0.18], ink, 0.08)
				_line(on, c, r, [s * 0.68, -0.18, s * 0.68, -0.32], ink, 0.08)
				_line(on, c, r, [s * 0.38, -0.33, s * 0.98, -0.33], ink, 0.08)
		_:
			on.draw_circle(c, r * 0.2, ink)


static func _points(c: Vector2, r: float, flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, flat.size(), 2):
		out.append(c + Vector2(flat[k], flat[k + 1]) * r)
	return out


static func _poly(on: CanvasItem, c: Vector2, r: float, flat: Array, ink: Color) -> void:
	on.draw_colored_polygon(_points(c, r, flat), ink)


static func _line(on: CanvasItem, c: Vector2, r: float, flat: Array, ink: Color, w: float) -> void:
	on.draw_polyline(_points(c, r, flat), ink, maxf(1.0, w * r))


static func _ring(on: CanvasItem, c: Vector2, r: float, flat: Array, ink: Color) -> void:
	var p := _points(c, r, flat)
	p.append(p[0])
	on.draw_polyline(p, ink, maxf(1.0, 0.06 * r))
