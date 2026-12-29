class_name ClownLook
extends RefCounted
## As peças dos Sem Graça (ADR-170): palhaços punk ciborgues. A cara de porcelana rachada veste o capacete de qualquer
## piloto; metade dela é de aço, com um olho de câmera. Cada `look` tem o seu cabelo.

const HEAD := Vector3(0, 1.6, -0.17)  ## meio da cabeça, no corpo
const NECK := Vector3(0, 1.43, -0.07)
const R := Vector3(0.168, 0.186, 0.182)  ## meias medidas da máscara


## Um ponto na casca da máscara: `yaw` para a direita dele, `pitch` para cima, a partir do nariz.
static func on_face(yaw: float, pitch: float, out: float = 0.0) -> Vector3:
	var d := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	return Vector3(d.x * (R.x + out), d.y * (R.y + out), d.z * (R.z + out))


static func _ball(parent: Node3D, at: Vector3, size: Vector3, mat: Material, sides: int = 12) -> MeshInstance3D:
	var profile := PackedVector2Array()
	for k in 9:
		var a := PI * k / 8.0
		profile.append(Vector2(-cos(a), sin(a)))
	var node := LowPoly.part(parent, LowPoly.lathe(Vector3.ZERO, Vector3.UP, profile, sides), mat)
	node.transform = Transform3D(Basis.from_scale(size), at)
	return node


## Uma tira que acompanha a máscara: pontos (yaw, pitch), espessura de `width`.
static func _stripe(parent: Node3D, path: Array, width: float, mat: Material, out: float = 0.004) -> void:
	var pts := PackedVector3Array()
	var radii := PackedVector2Array()
	for k in path.size():
		pts.append(on_face(path[k].x, path[k].y, out))
		var t := float(k) / (path.size() - 1)
		radii.append(Vector2(width, 0.007) * (0.35 + 0.65 * sin(PI * clampf(t, 0.04, 0.96))))
	LowPoly.part(parent, LowPoly.tube(pts, radii, 6, 1.6, Vector3.FORWARD), mat)


## Máscara, sorriso, nariz e cabelo. O nó acompanha a cabeça.
static func head(palette: Dictionary, look: int, ink: Color) -> Node3D:
	var h := Node3D.new()
	var bone := LowPoly.material(Color(0.93, 0.9, 0.84))
	var steel := LowPoly.material(Color(0.42, 0.43, 0.47), 0.85)
	var black := LowPoly.material(Color(0.03, 0.025, 0.035), 0.0, 0.0, LowPoly.Finish.PLAIN)
	var paint := LowPoly.material(palette.blue)
	var hair := LowPoly.material(palette.gold, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var nose := LowPoly.material(Color(1.0, 0.06, 0.05), 0.0, 2.6)
	var eye := LowPoly.material(palette.gold, 0.0, 3.0)
	_ball(h, Vector3.ZERO, R, bone, 20)
	# Metade direita: chapa de aço rebitada por cima da porcelana, com a emenda torta.
	for k in 4:
		var p := -0.75 + 0.42 * k
		LowPoly.part(h, LowPoly.box(on_face(0.95, p, 0.002), Vector3(0.09, 0.07, 0.012), Basis(Vector3.UP, -0.95) * Basis(Vector3.RIGHT, p)), steel)
		LowPoly.part(h, LowPoly.bolt(on_face(0.72, p, 0.01), on_face(0.72, p).normalized(), 0.009, 0.006), black)
	_stripe(h, [Vector2(0.5, 1.2), Vector2(0.62, 0.8), Vector2(0.5, 0.45), Vector2(0.64, 0.1), Vector2(0.52, -0.3), Vector2(0.62, -0.8)], 0.007, black)
	# Olho pintado: losango na cor dele, furo preto e brasa. O outro é uma câmera.
	_stripe(h, [Vector2(-0.4, 0.78), Vector2(-0.41, 0.5), Vector2(-0.42, 0.25), Vector2(-0.4, -0.08), Vector2(-0.4, -0.35)], 0.032, paint)
	_ball(h, on_face(-0.41, 0.24, 0.0), Vector3(0.04, 0.034, 0.02), black)
	_ball(h, on_face(-0.4, 0.23, 0.016), Vector3.ONE * 0.012, eye, 8)
	var lens := on_face(0.44, 0.26, 0.0)
	LowPoly.part(h, LowPoly.lathe(lens, lens.normalized(), PackedVector2Array([Vector2(-0.02, 0.0), Vector2(-0.02, 0.046), Vector2(0.03, 0.046), Vector2(0.036, 0.036), Vector2(0.022, 0.03), Vector2(0.022, 0.0)]), 14), steel)
	_ball(h, lens + lens.normalized() * 0.022, Vector3.ONE * 0.025, eye, 10)
	_ball(h, on_face(0.0, -0.03, 0.022), Vector3.ONE * 0.043, nose, 12)
	# O sorriso vai de orelha a orelha: tinta em volta, boca preta e dentes de aço.
	var lips := []
	var mouth := []
	for k in 9:
		var x := lerpf(-0.98, 0.98, k / 8.0)
		lips.append(Vector2(x, -0.62 + 0.52 * x * x))
		mouth.append(Vector2(x * 0.92, -0.61 + 0.52 * x * x))
	_stripe(h, lips, 0.05, paint, 0.002)
	_stripe(h, mouth, 0.032, black, 0.007)
	for k in 10:
		var x := lerpf(-0.68, 0.68, k / 9.0)
		var at := on_face(x, -0.61 + 0.52 * x * x, 0.012)
		LowPoly.part(h, LowPoly.box(at, Vector3(0.017, 0.032 - 0.014 * absf(x), 0.008), Basis(Vector3.UP, -x)), steel if k % 4 == 1 else bone)
	# Mangueira da nuca à mandíbula.
	LowPoly.part(h, LowPoly.tube(PackedVector3Array([on_face(1.3, -0.45, 0.0), Vector3(0.2, -0.12, 0.05), Vector3(0.14, -0.17, 0.16), Vector3(0.03, -0.2, 0.2)]),
			PackedVector2Array([Vector2.ONE * 0.016, Vector2.ONE * 0.018, Vector2.ONE * 0.018, Vector2.ONE * 0.016]), 6, 2.0), black)
	match look:
		0:  # dois tufos, careca no meio
			for side: float in [-1.0, 1.0]:
				for b: Array in [[0.2, 0.05, 0.03, 0.082], [0.235, 0.13, 0.05, 0.07], [0.19, 0.17, 0.01, 0.06], [0.22, 0.0, 0.1, 0.07], [0.27, 0.07, 0.07, 0.058], [0.19, 0.09, 0.13, 0.066]]:
					_ball(h, Vector3(side * b[0], b[1], b[2]), Vector3.ONE * float(b[3]), hair, 7)
		1:  # moicano de espinhos
			for k in 8:
				var a := lerpf(0.55, 2.9, k / 7.0)
				var way := Vector3(0, sin(a), -cos(a))
				var tall := 0.2 + 0.07 * sin(PI * k / 7.0) + 0.025 * (k % 2)
				LowPoly.part(h, LowPoly.frustum(way * 0.165, way * (0.165 + tall) + Vector3(0.012 * (1 - 2 * (k % 2)), 0, 0.05), 0.044, 0.005, 5), hair)
			for side: float in [-1.0, 1.0]:
				for k in 3:
					LowPoly.part(h, LowPoly.frustum(Vector3(side * 0.13, 0.1 - 0.02 * k, 0.02 + 0.05 * k), Vector3(side * 0.18, 0.14 - 0.02 * k, 0.03 + 0.05 * k), 0.012, 0.001, 5), steel)
		_:  # cartola amassada de lado e dois tufos
			var tilt := Basis(Vector3.BACK, -0.3)
			var at := Vector3(0.035, 0.15, 0.01)
			LowPoly.part(h, LowPoly.lathe(at, tilt * Vector3.UP, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.155), Vector2(0.016, 0.155), Vector2(0.018, 0.092), Vector2(0.17, 0.112), Vector2(0.178, 0.1), Vector2(0.17, 0.0)]), 14), black)
			LowPoly.part(h, LowPoly.lathe(at + tilt * Vector3(0, 0.02, 0), tilt * Vector3.UP, PackedVector2Array([Vector2(0.0, 0.094), Vector2(0.0, 0.1), Vector2(0.035, 0.103), Vector2(0.035, 0.094)]), 14), paint)
			for side: float in [-1.0, 1.0]:
				for b: Array in [[0.19, 0.03, 0.03, 0.07], [0.21, -0.03, 0.08, 0.065], [0.17, 0.02, 0.12, 0.065]]:
					_ball(h, Vector3(side * b[0], b[1], b[2]), Vector3.ONE * float(b[3]), hair, 7)
	LowPoly.fuse(h, [], ink)
	return h


## Gola de babados, com pregos na volta. O nó acompanha o peito.
static func collar(palette: Dictionary, ink: Color) -> Node3D:
	var c := Node3D.new()
	var cloth := LowPoly.material(Color(0.93, 0.9, 0.84), 0.0, 0.0, LowPoly.Finish.CLOTH)
	var tint := LowPoly.material(palette.blue, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var steel := LowPoly.material(Color(0.5, 0.51, 0.55), 0.85)
	for k in 16:
		var a := TAU * k / 16.0
		var way := Vector3(cos(a), 0.0, sin(a) * 0.9)
		var turn := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.55 if k % 2 == 0 else -0.55)
		LowPoly.part(c, LowPoly.box(NECK + way * 0.17 + Vector3.UP * 0.01 * (k % 2), Vector3(0.17, 0.014, 0.085), turn), cloth if k % 2 == 0 else tint)
		if k % 2 == 0:
			LowPoly.part(c, LowPoly.frustum(NECK + way * 0.24, NECK + way * 0.31 + Vector3.UP * 0.015, 0.013, 0.001, 5), steel)
	LowPoly.fuse(c, [], ink)
	return c


## Na moto: bolas pintadas na carenagem, buzina de corneta no guidão, pregos no bico e cano duplo para cima.
static func bike(parent: Node3D, palette: Dictionary) -> void:
	var dots := [LowPoly.material(palette.gold), LowPoly.material(palette.blue), LowPoly.material(Color(0.93, 0.9, 0.84))]
	var brass := LowPoly.material(Color(0.8, 0.58, 0.2), 0.9)
	var steel := LowPoly.material(Color(0.5, 0.51, 0.55), 0.85)
	var rubber := LowPoly.material(Color(0.6, 0.04, 0.05), 0.0, 0.0, LowPoly.Finish.CLOTH)
	for side: float in [-1.0, 1.0]:
		for d: Array in [[0.9, -0.42, 0.045], [0.58, -0.5, 0.05], [0.6, -0.02, 0.055], [0.9, -0.14, 0.035], [0.82, 0.86, 0.06]]:
			_ball(parent, Vector3(side * (0.475 if float(d[1]) < 0.5 else 0.505), d[0], d[1]), Vector3(0.022, d[2], d[2]), dots[hash([d, side]) % 3], 10)
		# Escapamento de lata, virado para cima.
		LowPoly.part(parent, LowPoly.tube(PackedVector3Array([Vector3(side * 0.2, 0.45, 0.35), Vector3(side * 0.27, 0.55, 0.75), Vector3(side * 0.29, 0.95, 1.0), Vector3(side * 0.3, 1.45, 1.1)]),
				PackedVector2Array([Vector2.ONE * 0.035, Vector2.ONE * 0.042, Vector2.ONE * 0.045, Vector2.ONE * 0.06]), 8, 2.0), steel)
	for k in 5:
		var a := lerpf(-0.9, 0.9, k / 4.0)
		var at := Vector3(sin(a) * 0.17, 0.98 - 0.05 * absf(a), -0.72 - cos(a) * 0.1)
		LowPoly.part(parent, LowPoly.frustum(at, at + Vector3(sin(a) * 0.1, 0.05, -0.17), 0.026, 0.002, 6), steel)
	LowPoly.part(parent, LowPoly.lathe(Vector3(0.23, 1.06, -0.72), Vector3(0.1, 0.05, -1.0), PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.24, 0.11), Vector2(0.2, 0.075), Vector2(0.12, 0.035), Vector2(-0.04, 0.02), Vector2(-0.04, 0.0)]), 14), brass)
	_ball(parent, Vector3(0.222, 1.055, -0.64), Vector3(0.05, 0.05, 0.065), rubber, 10)
