class_name DroneModel
extends Node3D
## O drone caçador (ADR-142, refeito no ADR-143): uma cunha de aço sem hélice nem parafuso, só faces planas,
## com o vidro preto na frente, uma barra de luz de ponta a ponta, uma faixa vermelha e duas placas que o
## seguram no ar. Uns 60 cm; `scale` ajusta. O nariz aponta para −Z.

const MUZZLE := Vector3(0.0, -0.03, -0.32)

var eye := Color(0.1, 0.85, 1.0)  ## de quem é: ciano = seu, vermelho = contra você
var spinning := true  ## as placas de baixo acesas
var _pads: MeshInstance3D
var _t := randf() * TAU
var _pad_halo: ShaderMaterial


func _ready() -> void:
	var steel := LowPoly.material(Color(0.66, 0.68, 0.72), 0.45)
	var glass := LowPoly.material(Color(0.025, 0.025, 0.04), 0.0, 0.0, LowPoly.Finish.PAINT)
	# Pares esquerda/direita: 0 nariz, 2 lábio, 4 ombro, 6 cume, 8 cauda, 10 cauda baixa, 12 e 14 barriga.
	var points := PackedVector3Array()
	for v: Vector3 in [Vector3(0.18, 0.004, -0.31), Vector3(0.18, -0.018, -0.305), Vector3(0.265, 0.0, 0.08), Vector3(0.1, 0.092, -0.01),
			Vector3(0.17, 0.052, 0.3), Vector3(0.17, -0.008, 0.31), Vector3(0.12, -0.05, -0.13), Vector3(0.13, -0.05, 0.2)]:
		points.append(Vector3(-v.x, v.y, v.z))
		points.append(v)
	AkiraKit.facets(self, points, [[0, 1, 7, 6]], glass)
	var hull := [[6, 7, 9, 8], [2, 3, 13, 12], [12, 13, 15, 14], [14, 15, 11, 10], [10, 11, 9, 8], [0, 1, 3, 2]]
	for s in 2:
		hull.append_array([[0 + s, 4 + s, 6 + s], [6 + s, 4 + s, 8 + s], [2 + s, 4 + s, 0 + s], [2 + s, 12 + s, 4 + s], [12 + s, 14 + s, 4 + s], [14 + s, 10 + s, 4 + s], [10 + s, 8 + s, 4 + s]])
	AkiraKit.facets(self, points, hull, steel)
	# A faixa vermelha corre pelo dorso; a pílula é o único adesivo.
	var back := (points[9] - points[7]).normalized()
	var side := Vector3.RIGHT
	var deck := Basis(side, back.cross(side) * -1.0, back)
	var mid := (points[6] + points[7] + points[8] + points[9]) * 0.25
	var up := deck.y if deck.y.y > 0.0 else -deck.y
	LowPoly.part(self, LowPoly.box(mid + up * 0.001, Vector3(0.05, 0.004, 0.312), Basis(side, up, side.cross(up))), AkiraKit.red())
	AkiraKit.pill(self, Transform3D(Basis(side, up.cross(side), up), mid + up * 0.004 + back * 0.08), 0.05)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.03, -0.24), Vector3(0.022, 0.014, 0.16)), AkiraKit.rubber())
	LowPoly.fuse(self, [], AkiraKit.INK)
	AkiraKit.neon_lines(self, [PackedVector3Array([Vector3(-0.182, -0.007, -0.312), Vector3(0.182, -0.007, -0.312)])], 0.0085, eye, 3.4)
	AkiraKit.neon_lines(self, [PackedVector3Array([Vector3(-0.165, 0.03, 0.308), Vector3(0.165, 0.03, 0.308)])], 0.005, Color(1.0, 0.08, 0.1), 3.0)
	var pads := []
	for s: float in [-1.0, 1.0]:
		pads.append(PackedVector3Array([Vector3(s * 0.085, -0.054, -0.1), Vector3(s * 0.09, -0.054, 0.17)]))
	var glow := AkiraKit.neon_lines(self, pads, 0.011, eye, 3.6)
	_pads = glow[0]
	_pad_halo = glow[1].material_override


func _process(delta: float) -> void:
	_t += delta
	_pads.visible = spinning
	_pad_halo.set_shader_parameter("level", 1.0 + 0.25 * sin(_t * 7.0) if spinning else 0.0)
