class_name KnuckleModel
extends Node3D
## A soqueira do escudo de choque (ADR-136): quatro anéis de aço na frente dos dedos, uma placa no dorso e
## a lente que projeta o escudo. Mesmo punho das armas de fogo. `lit` (0 a 1): quanto resta da força.

const GRIP := Vector3(0.0, -0.05, 0.03)
const TILT := -0.26
const INK := Color(0.015, 0.02, 0.03)

var lit := 1.0
var demo := false  ## na carta: o escudo aparece aberto, em miniatura, na frente do punho
var _glow: StandardMaterial3D


func _ready() -> void:
	var steel := LowPoly.material(Color(0.56, 0.6, 0.68), 0.9)
	var dark := LowPoly.material(Color(0.2, 0.22, 0.28), 0.3)
	var rubber := LowPoly.material(Color(0.07, 0.07, 0.09), 0.0, 0.0, LowPoly.Finish.RUBBER)
	var brass := LowPoly.material(Color(0.85, 0.62, 0.26), 0.9)
	_glow = LowPoly.material(Color(0.2, 0.75, 1.0), 0.0, 1.6) as StandardMaterial3D
	WeaponParts.grip(self, GRIP, TILT, dark, rubber, steel)
	var b := Basis(Vector3.RIGHT, TILT)
	var keep: Array = []
	# Barra dos nós dos dedos, com um espigão por dedo.
	LowPoly.part(self, LowPoly.box(GRIP + b * Vector3(0, 0.004, -0.066), Vector3(0.034, 0.128, 0.016), b), steel)
	for k in 4:
		var y := 0.049 - 0.03 * k
		LowPoly.part(self, LowPoly.lathe(GRIP + b * Vector3(0, y, -0.07), b * Vector3.FORWARD,
				PackedVector2Array([Vector2(0, 0.0145), Vector2(0.012, 0.013), Vector2(0.024, 0.006), Vector2(0.03, 0.0)]), 8), brass if k % 2 == 0 else steel)
	for y: float in [0.066, -0.06]:  # as pontas voltam ao punho e fecham a soqueira
		LowPoly.part(self, LowPoly.box(GRIP + b * Vector3(0, y, -0.03), Vector3(0.026, 0.013, 0.082), b), steel)
	# Placa do dorso (lado de fora) com a lente do projetor.
	LowPoly.part(self, LowPoly.box(GRIP + b * Vector3(-0.052, 0.008, -0.022), Vector3(0.012, 0.1, 0.078), b), dark)
	LowPoly.part(self, LowPoly.box(GRIP + b * Vector3(-0.026, 0.06, -0.03), Vector3(0.056, 0.012, 0.05), b), steel)
	LowPoly.part(self, LowPoly.lathe(GRIP + b * Vector3(-0.057, 0.008, -0.022), b * Vector3.LEFT,
			PackedVector2Array([Vector2(0, 0.029), Vector2(0.008, 0.028), Vector2(0.011, 0.022), Vector2(0.005, 0.02)]), 16), brass)
	keep.append(LowPoly.part(self, LowPoly.lathe(GRIP + b * Vector3(-0.06, 0.008, -0.022), b * Vector3.LEFT,
			PackedVector2Array([Vector2(0, 0.02), Vector2(0.006, 0.016), Vector2(0.009, 0.0)]), 12), _glow))
	keep.append(LowPoly.part(self, LowPoly.box(GRIP + b * Vector3(0, 0.004, -0.0765), Vector3(0.036, 0.11, 0.004), b), _glow))
	keep.append(LowPoly.part(self, LowPoly.box(GRIP + b * Vector3(-0.0, 0.0745, -0.03), Vector3(0.012, 0.004, 0.066), b), _glow))
	LowPoly.fuse(self, keep, INK)
	if demo:
		var panel := HoloShield.new()
		panel.scale = Vector3.ONE * 0.13
		panel.position = Vector3(0.0, -0.18, 0.09)
		add_child(panel)
		panel.unfold_now()


func _process(_delta: float) -> void:
	_glow.emission_energy_multiplier = 0.15 + 1.5 * lit
	_glow.albedo_color = Color(0.05, 0.1, 0.13).lerp(Color(0.2, 0.75, 1.0), lit)


func kick() -> void:
	pass
