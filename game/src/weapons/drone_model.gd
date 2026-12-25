class_name DroneModel
extends Node3D
## O drone caçador (ADR-142, refeito no ADR-143 e no ADR-144): quatro hélices e o canhãozinho de antes, com o
## casco em cunha de aço de faces planas, vidro preto na frente, uma barra de luz no nariz e aros oitavados.
## Uns 70 cm; `scale` ajusta. O nariz aponta para −Z.

const MUZZLE := Vector3(0.0, -0.075, -0.3)
const ROTORS: Array[Vector3] = [Vector3(-0.285, 0.03, -0.17), Vector3(0.285, 0.03, -0.17), Vector3(-0.285, 0.03, 0.19), Vector3(0.285, 0.03, 0.19)]
const RIM := 0.125  ## raio do aro

var eye := Color(0.1, 0.85, 1.0)  ## de quem é: ciano = seu, vermelho = contra você
var spinning := true
var _blades: Array[Node3D] = []


func _ready() -> void:
	var steel := LowPoly.material(Color(0.66, 0.68, 0.72), 0.45)
	var glass := LowPoly.material(Color(0.025, 0.025, 0.04), 0.0, 0.0, LowPoly.Finish.PAINT)
	var red := AkiraKit.red()
	var rubber := AkiraKit.rubber()
	# Pares esquerda/direita: 0 nariz, 2 lábio, 4 ombro, 6 cume, 8 cauda, 10 cauda baixa, 12 e 14 barriga.
	var points := PackedVector3Array()
	for v: Vector3 in [Vector3(0.115, 0.004, -0.31), Vector3(0.115, -0.018, -0.305), Vector3(0.16, 0.0, 0.06), Vector3(0.07, 0.092, -0.01),
			Vector3(0.105, 0.052, 0.29), Vector3(0.105, -0.008, 0.3), Vector3(0.08, -0.05, -0.13), Vector3(0.085, -0.05, 0.2)]:
		points.append(Vector3(-v.x, v.y, v.z))
		points.append(v)
	AkiraKit.facets(self, points, [[0, 1, 7, 6]], glass)
	var hull := [[6, 7, 9, 8], [2, 3, 13, 12], [12, 13, 15, 14], [14, 15, 11, 10], [10, 11, 9, 8], [0, 1, 3, 2]]
	for s in 2:
		hull.append_array([[0 + s, 4 + s, 6 + s], [6 + s, 4 + s, 8 + s], [2 + s, 4 + s, 0 + s], [2 + s, 12 + s, 4 + s], [12 + s, 14 + s, 4 + s], [14 + s, 10 + s, 4 + s], [10 + s, 8 + s, 4 + s]])
	AkiraKit.facets(self, points, hull, steel)
	# A faixa vermelha corre pelo dorso; a pílula é o único adesivo.
	var back := (points[9] - points[7]).normalized()
	var up := back.cross(Vector3.RIGHT)
	var mid := (points[6] + points[7] + points[8] + points[9]) * 0.25
	LowPoly.part(self, LowPoly.box(mid + up * 0.001, Vector3(0.045, 0.004, 0.302), Basis(Vector3.RIGHT, up, back)), red)
	AkiraKit.pill(self, Transform3D(Basis(Vector3.RIGHT, -back, up), mid + up * 0.004 + back * 0.08), 0.045)
	# O canhão, pendurado.
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.068, -0.04), Vector3(0.04, 0.045, 0.15)), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.075, -0.2), Vector3(0.018, 0.018, 0.19)), AkiraKit.steel())
	# Braços chatos e aros de oito lados: os da frente vermelhos, os de trás de aço.
	var rings := []
	for at in ROTORS:
		var side := signf(at.x)
		var arm := (at - Vector3(side * 0.1, 0.012, at.z * 0.45))
		LowPoly.part(self, LowPoly.box(at - arm * 0.5 + Vector3(0, -0.012, 0), Vector3(0.034, 0.014, arm.length()), Basis.looking_at(arm.normalized(), Vector3.UP)), steel)
		LowPoly.part(self, LowPoly.lathe(at + Vector3(0, -0.02, 0), Vector3.UP, PackedVector2Array([Vector2(0, RIM - 0.004), Vector2(0.03, RIM + 0.004), Vector2(0.036, RIM - 0.008), Vector2(0, RIM - 0.012), Vector2(0, RIM - 0.004)]), 8), red if at.z < 0.0 else steel)
		LowPoly.part(self, LowPoly.lathe(at + Vector3(0, -0.02, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.022), Vector2(0.03, 0.018), Vector2(0.034, 0)]), 8), rubber)
		# Um risco de luz só na metade de fora do aro.
		var arc := PackedVector3Array()
		for k in range(-2, 3):
			var a := k * PI / 4.0
			arc.append(at + Vector3(side * cos(a), 0, sin(a)) * (RIM + 0.004) + Vector3(0, -0.006, 0))
		rings.append(arc)
	LowPoly.fuse(self, [], AkiraKit.INK)
	AkiraKit.neon_lines(self, [PackedVector3Array([Vector3(-0.117, -0.007, -0.312), Vector3(0.117, -0.007, -0.312)])], 0.0085, eye, 3.4)
	AkiraKit.neon_lines(self, [PackedVector3Array([Vector3(-0.1, 0.03, 0.299), Vector3(0.1, 0.03, 0.299)])], 0.005, Color(1.0, 0.08, 0.1), 3.0)
	AkiraKit.neon_lines(self, rings, 0.0035, eye, 3.2)
	for at in ROTORS:
		var hub := Node3D.new()
		hub.position = at + Vector3(0, 0.016, 0)
		add_child(hub)
		for k in 2:
			var turn := Basis(Vector3.UP, PI * k)
			LowPoly.part(hub, LowPoly.box(turn * Vector3(0.055, 0, 0), Vector3(0.1, 0.003, 0.02), turn * Basis(Vector3.RIGHT, 0.25)), rubber)
		LowPoly.fuse(hub, [], AkiraKit.INK)
		_blades.append(hub)


func _process(delta: float) -> void:
	if spinning:
		for k in _blades.size():
			_blades[k].rotation.y += delta * (38.0 if k % 2 == 0 else -38.0)
