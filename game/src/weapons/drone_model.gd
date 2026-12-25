class_name DroneModel
extends Node3D
## O drone caçador (ADR-142 a ADR-146): casco em cunha de aço de faces planas, vidro preto na frente e hélices.
## O corpo cresce com o nível (`DroneForm`) e cada melhoria prende uma peça:
## 1 MICRO: só o casco, quatro hélices nuas e um olho; 2 VESPA: aros; 3 CAÇADOR: aros vermelhos e acesos,
## faixa e luz de cauda; 4 PREDADOR: lâminas na frente e duas barbatanas; 5 COLOSSO: seis hélices e ombreiras.
## O nariz aponta para −Z.

## Por nível: casco (× o do CAÇADOR), x das hélices, z da frente e de trás, raio.
const HULL: Array[Vector3] = [Vector3(0.62, 0.72, 0.56), Vector3(0.8, 0.86, 0.78), Vector3.ONE, Vector3(1.08, 1.05, 1.1), Vector3(1.3, 1.25, 1.25)]
const REACH: Array[Vector4] = [Vector4(0.17, -0.1, 0.11, 0.075), Vector4(0.235, -0.14, 0.155, 0.1), Vector4(0.285, -0.17, 0.19, 0.125), Vector4(0.31, -0.18, 0.21, 0.135), Vector4(0.36, -0.29, 0.29, 0.135)]

var eye := Color(0.1, 0.85, 1.0)  ## de quem é: ciano = seu, vermelho = contra você
var spinning := true
var parts := 0:
	set(value):
		if value == parts:
			return
		parts = value
		if is_inside_tree():
			_build()
var _blades: Array[Node3D] = []


## De onde sai o tiro, no espaço do modelo.
static func muzzle(p: int) -> Vector3:
	var h := HULL[DroneForm.level(p) - 1]
	return Vector3(0.0, -0.075 * h.y, (-0.42 if DroneForm.has(p, &"bala_pesada") else -0.3) * h.z)


func _ready() -> void:
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_blades.clear()
	var level := DroneForm.level(parts)
	var h := HULL[level - 1]
	var steel := LowPoly.material(Color(0.66, 0.68, 0.72), 0.45)
	var red := AkiraKit.red()
	var rubber := AkiraKit.rubber()
	var glow := []  ## linhas na cor do dono
	var rail := []  ## linhas vermelhas
	_hull(h, steel, level)
	var spots := _rotor_spots(level)
	var rim := REACH[level - 1].w
	for at in spots:
		_arm(at, h, rim, level, steel, red, rubber, glow)
	_gun(h, rubber)
	glow.append(PackedVector3Array([Vector3(-0.117 * h.x, -0.007 * h.y, -0.312 * h.z), Vector3(0.117 * h.x, -0.007 * h.y, -0.312 * h.z)]) if level > 1
			else PackedVector3Array([Vector3(-0.03, -0.004, -0.312 * h.z), Vector3(0.03, -0.004, -0.312 * h.z)]))
	if level >= 3:
		rail.append(PackedVector3Array([Vector3(-0.1 * h.x, 0.03 * h.y, 0.3 * h.z), Vector3(0.1 * h.x, 0.03 * h.y, 0.3 * h.z)]))
	if level >= 4:
		_claws(h, steel, red, glow, rail)
	if level >= 5:
		_shoulders(h, red, glow)
	var extra := _pieces(h, red, rubber, glow)
	LowPoly.fuse(self, [], AkiraKit.INK)
	AkiraKit.neon_lines(self, glow, 0.0055 if level > 1 else 0.007, eye, 3.4)
	if not rail.is_empty():
		AkiraKit.neon_lines(self, rail, 0.005, Color(1.0, 0.08, 0.1), 3.0)
	for line: Array in extra:
		AkiraKit.neon_lines(self, line[0], line[1], line[2], 3.2)
	for at in spots:
		var hub := Node3D.new()
		hub.position = at + Vector3(0, 0.016, 0)
		add_child(hub)
		for k in 2:
			var turn := Basis(Vector3.UP, PI * k)
			LowPoly.part(hub, LowPoly.box(turn * Vector3(rim * 0.45, 0, 0), Vector3(rim * 0.82, 0.003, rim * 0.17), turn * Basis(Vector3.RIGHT, 0.25)), rubber)
		LowPoly.fuse(hub, [], AkiraKit.INK)
		_blades.append(hub)


func _rotor_spots(level: int) -> Array[Vector3]:
	var r := REACH[level - 1]
	var out: Array[Vector3] = []
	for z: float in ([r.y, 0.0, r.z] if level >= DroneForm.TOP else [r.y, r.z]):
		for side: float in [-1.0, 1.0]:
			out.append(Vector3(side * (r.x + (0.05 if z == 0.0 else 0.0)), 0.03, z))
	return out


func _hull(h: Vector3, steel: Material, level: int) -> void:
	# Pares esquerda/direita: 0 nariz, 2 lábio, 4 ombro, 6 cume, 8 cauda, 10 cauda baixa, 12 e 14 barriga.
	var points := PackedVector3Array()
	for v: Vector3 in [Vector3(0.115, 0.004, -0.31), Vector3(0.115, -0.018, -0.305), Vector3(0.16, 0.0, 0.06), Vector3(0.07, 0.092, -0.01),
			Vector3(0.105, 0.052, 0.29), Vector3(0.105, -0.008, 0.3), Vector3(0.08, -0.05, -0.13), Vector3(0.085, -0.05, 0.2)]:
		points.append(Vector3(-v.x, v.y, v.z) * h)
		points.append(v * h)
	AkiraKit.facets(self, points, [[0, 1, 7, 6]], LowPoly.material(Color(0.025, 0.025, 0.04), 0.0, 0.0, LowPoly.Finish.PAINT))
	var hull := [[6, 7, 9, 8], [2, 3, 13, 12], [12, 13, 15, 14], [14, 15, 11, 10], [10, 11, 9, 8], [0, 1, 3, 2]]
	for s in 2:
		hull.append_array([[0 + s, 4 + s, 6 + s], [6 + s, 4 + s, 8 + s], [2 + s, 4 + s, 0 + s], [2 + s, 12 + s, 4 + s], [12 + s, 14 + s, 4 + s], [14 + s, 10 + s, 4 + s], [10 + s, 8 + s, 4 + s]])
	AkiraKit.facets(self, points, hull, steel)
	if level < 3:
		return
	# A faixa vermelha corre pelo dorso; a pílula é o único adesivo.
	var back := (points[9] - points[7]).normalized()
	var up := back.cross(Vector3.RIGHT)
	var mid := (points[6] + points[7] + points[8] + points[9]) * 0.25
	LowPoly.part(self, LowPoly.box(mid + up * 0.001, Vector3(0.045 * h.x, 0.004, 0.302 * h.z), Basis(Vector3.RIGHT, up, back)), AkiraKit.red())
	AkiraKit.pill(self, Transform3D(Basis(Vector3.RIGHT, -back, up), mid + up * 0.004 + back * 0.08), 0.045 * h.x)


## Braço chato e, do nível 2 em diante, o aro de oito lados.
func _arm(at: Vector3, h: Vector3, rim: float, level: int, steel: Material, red: Material, rubber: Material, glow: Array) -> void:
	var side := signf(at.x)
	var arm := at - Vector3(side * 0.1 * h.x, 0.012, at.z * 0.45)
	LowPoly.part(self, LowPoly.box(at - arm * 0.5 + Vector3(0, -0.012, 0), Vector3(0.034 * h.x, 0.014, arm.length()), Basis.looking_at(arm.normalized(), Vector3.UP)), steel)
	var hub := rim * 0.18
	LowPoly.part(self, LowPoly.lathe(at + Vector3(0, -0.02, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(0, hub), Vector2(0.03, hub * 0.8), Vector2(0.034, 0)]), 8), rubber)
	if level < 2:
		return
	LowPoly.part(self, LowPoly.lathe(at + Vector3(0, -0.02, 0), Vector3.UP, PackedVector2Array([Vector2(0, rim - 0.004), Vector2(0.03, rim + 0.004), Vector2(0.036, rim - 0.008), Vector2(0, rim - 0.012), Vector2(0, rim - 0.004)]), 8),
			red if level >= 3 and at.z < 0.0 else steel)
	if level < 3:
		return
	var arc := PackedVector3Array()  # um risco de luz só na metade de fora do aro
	for k in range(-2, 3):
		arc.append(at + Vector3(side * cos(k * PI / 4.0), 0, sin(k * PI / 4.0)) * (rim + 0.004) + Vector3(0, -0.006, 0))
	glow.append(arc)


## O canhão pendurado: comprido com o CALIBRE, dois canos com o FOGO CERRADO.
func _gun(h: Vector3, rubber: Material) -> void:
	var long := DroneForm.has(parts, &"bala_pesada")
	var twin := DroneForm.has(parts, &"fogo_cerrado")
	var y := -0.075 * h.y
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.066 * h.y, -0.04 * h.z), Vector3(0.075 if twin else 0.04, 0.045, 0.15 * h.z)), rubber)
	for x: float in ([-0.024, 0.024] if twin else [0.0]):
		var front := (-0.42 if long else -0.29) * h.z
		var wide := 0.026 if long else 0.018
		LowPoly.part(self, LowPoly.box(Vector3(x, y, (front - 0.08 * h.z) * 0.5), Vector3(wide, wide, -front - 0.08 * h.z)), AkiraKit.steel())
		if long:
			LowPoly.part(self, LowPoly.box(Vector3(x, y, front + 0.02), Vector3(0.042, 0.036, 0.05)), AkiraKit.red())
			LowPoly.part(self, LowPoly.box(Vector3(x, y, front - 0.008), Vector3(0.022, 0.022, 0.012)), rubber)


## PREDADOR: duas lâminas para a frente e duas barbatanas atrás, com a ponta acesa.
func _claws(h: Vector3, steel: Material, red: Material, glow: Array, rail: Array) -> void:
	for side: float in [-1.0, 1.0]:
		var points := PackedVector3Array([Vector3(side * 0.12, 0.004, -0.2), Vector3(side * 0.165, 0.0, 0.0), Vector3(side * 0.15, 0.0, -0.44), Vector3(side * 0.14, 0.03, -0.1), Vector3(side * 0.14, -0.022, -0.1)])
		for i in points.size():
			points[i] *= h
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([points[1], points[3], Vector3(side * 0.142, -0.002, -0.3) * h, points[2]]), PackedVector2Array([Vector2(0.012, 0.018), Vector2(0.022, 0.02), Vector2(0.013, 0.012), Vector2(0.001, 0.001)]), 4), steel)
		glow.append(PackedVector3Array([Vector3(side * 0.158, 0.012, -0.24) * h, points[2]]))
		var fin := Basis(Vector3.BACK, -side * 0.4) * LowPoly.SIDE
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(-0.02, 0.0), Vector2(0.09, 0.13), Vector2(0.15, 0.13), Vector2(0.13, 0.0)]), 0.012, 0.003, Transform3D(fin, Vector3(side * 0.085, 0.045, 0.16) * h)), red)
		var tip := Transform3D(fin, Vector3(side * 0.085, 0.045, 0.16) * h)
		rail.append(PackedVector3Array([tip * Vector3(0.095, 0.134, 0), tip * Vector3(0.15, 0.134, 0)]))


## COLOSSO: ombreiras vermelhas e uma segunda barra de luz no alto do vidro.
func _shoulders(h: Vector3, red: Material, glow: Array) -> void:
	for side: float in [-1.0, 1.0]:
		var tilt := Basis(Vector3.BACK, -side * 0.62)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.128, 0.056, 0.05) * h, Vector3(0.1, 0.018, 0.24), tilt), red)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.134, 0.066, 0.05) * h, Vector3(0.06, 0.018, 0.16), tilt), AkiraKit.bone())
	glow.append(PackedVector3Array([Vector3(-0.07, 0.097, -0.02) * h, Vector3(0.07, 0.097, -0.02) * h]))


## As peças das cartas. Devolve as luzes de outra cor: [linhas, raio, cor].
func _pieces(h: Vector3, red: Material, rubber: Material, glow: Array) -> Array:
	var out := []
	if DroneForm.has(parts, &"bateria_extra"):  # duas pilhas nas costas
		var cells := []
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * 0.062, 0.078, 0.2) * h
			LowPoly.part(self, LowPoly.lathe(at + Vector3(0, 0, -0.06), Vector3.BACK, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.024), Vector2(0.12, 0.024), Vector2(0.12, 0.012), Vector2(0.13, 0.012), Vector2(0.13, 0)]), 8), AkiraKit.yellow())
			LowPoly.part(self, LowPoly.box(at, Vector3(0.052, 0.052, 0.014)), rubber)
			cells.append(PackedVector3Array([at + Vector3(0, 0.026, -0.05), at + Vector3(0, 0.026, 0.05)]))
		out.append([cells, 0.0045, Color(1.0, 0.8, 0.15)])
	if DroneForm.has(parts, &"casco_duro"):  # chapas nos flancos e uma sobre o nariz
		for side: float in [-1.0, 1.0]:
			LowPoly.part(self, LowPoly.box(Vector3(side * 0.148, -0.016, 0.05) * h, Vector3(0.016, 0.06, 0.26 * h.z), Basis(Vector3.BACK, side * 0.75)), AkiraKit.bone())
			LowPoly.part(self, LowPoly.box(Vector3(side * 0.074, 0.049, -0.16) * h, Vector3(0.032 * h.x, 0.012, 0.2 * h.z), Basis(Vector3.RIGHT, 0.29)), AkiraKit.bone())
	if DroneForm.has(parts, &"faro"):  # radar no dorso
		var at := Vector3(0, 0.1, 0.09) * h
		LowPoly.part(self, LowPoly.box(at + Vector3(0, 0.005, 0), Vector3(0.014, 0.06, 0.014)), rubber)
		LowPoly.part(self, LowPoly.lathe(at + Vector3(0, 0.048, 0.012), Vector3(0, 0.35, -1).normalized(), PackedVector2Array([Vector2(0, 0), Vector2(0, 0.02), Vector2(0.022, 0.06), Vector2(0.026, 0.058), Vector2(0.008, 0.0)]), 10), AkiraKit.bone())
		glow.append(PackedVector3Array([at + Vector3(0, 0.048, 0.01), at + Vector3(0, 0.068, -0.045)]))
	if DroneForm.has(parts, &"rancor"):  # a carga explosiva, embaixo da cauda
		var at := Vector3(0, -0.082, 0.15) * h
		LowPoly.part(self, LowPoly.lathe(at + Vector3(0, 0, -0.06), Vector3.BACK, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.022), Vector2(0.02, 0.036), Vector2(0.1, 0.036), Vector2(0.12, 0.022), Vector2(0.12, 0)]), 10), red)
		LowPoly.part(self, LowPoly.box(at + Vector3(0, 0.03, 0), Vector3(0.03, 0.03, 0.06)), rubber)
		out.append([[AkiraKit.ring(at, Vector3.RIGHT * 0.037, Vector3.UP * 0.037, 14)], 0.005, Color(1.0, 0.35, 0.05)])
	if DroneForm.has(parts, &"cacador"):  # mais dois olhos no vidro
		for side: float in [-1.0, 1.0]:
			glow.append(PackedVector3Array([Vector3(side * 0.035, 0.056, -0.15) * h, Vector3(side * 0.07, 0.044, -0.19) * h]))
	if DroneForm.has(parts, &"dupla"):  # o par anda com a mesma marca lilás
		var marks := []
		for side: float in [-1.0, 1.0]:
			marks.append(PackedVector3Array([Vector3(side * 0.082, 0.094, 0.0) * h, Vector3(side * 0.112, 0.057, 0.28) * h]))
		out.append([marks, 0.006, Color(0.8, 0.3, 1.0)])
	if DroneForm.has(parts, &"doca"):  # trem de pouso
		for side: float in [-1.0, 1.0]:
			LowPoly.part(self, LowPoly.box(Vector3(side * 0.12 * h.x, -0.115 * h.y, 0.02), Vector3(0.014, 0.012, 0.34 * h.z)), rubber)
			for z: float in [-0.08, 0.13]:
				LowPoly.part(self, LowPoly.box(Vector3(side * 0.1 * h.x, -0.082 * h.y, z * h.z), Vector3(0.012, 0.075 * h.y, 0.02), Basis(Vector3.BACK, side * 0.5)), AkiraKit.steel())
	if DroneForm.has(parts, &"elo_vital"):  # um anel verde em volta do cume
		out.append([[AkiraKit.ring(Vector3(0, 0.088, 0.03) * h, Vector3.RIGHT * 0.055 * h.x, Vector3(0, -0.14, 1).normalized() * 0.055 * h.x, 20)], 0.006, Color(0.25, 1.0, 0.45)])
	if DroneForm.has(parts, &"nucleo_guerra"):  # turbina na cauda
		var at := Vector3(0, 0.022, 0.29) * h
		LowPoly.part(self, LowPoly.lathe(at, Vector3.BACK, PackedVector2Array([Vector2(0, 0.05), Vector2(0.05, 0.056), Vector2(0.09, 0.044), Vector2(0.09, 0.034), Vector2(0.03, 0.03), Vector2(0.03, 0)]), 10), AkiraKit.dark_red())
		out.append([[AkiraKit.ring(at + Vector3(0, 0, 0.088), Vector3.RIGHT * 0.036, Vector3.UP * 0.036, 14), PackedVector3Array([at + Vector3(0, 0, 0.034), at + Vector3(0, 0, 0.06)])], 0.008, Color(1.0, 0.45, 0.08)])
	return out


func _process(delta: float) -> void:
	if spinning:
		for k in _blades.size():
			_blades[k].rotation.y += delta * (38.0 if k % 2 == 0 else -38.0)
