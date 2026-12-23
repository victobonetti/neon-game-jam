class_name NukeBoxModel
extends Node3D
## O botão da NUKE (ADR-92): uma caixinha creme inocente com um botão vermelho em cima, um adesivo
## sorridente e uma luzinha. Mesmo punho das outras armas de fogo. `press()` afunda o botão.

const BUTTON := Vector3(0.0, 0.074, -0.02)  ## topo do botão solto
const TRAVEL := 0.014
const GRIP_CENTER := Vector3(0.0, -0.05, 0.03)
const GRIP_TILT := -0.26
const INK := Color(0.02, 0.015, 0.03)

var armed := true  ## há bomba: a luzinha verde
var _down := 0.0
var _button: Node3D
var _green: MeshInstance3D
var _red: MeshInstance3D


func _ready() -> void:
	var cream := LowPoly.material(Color(0.86, 0.8, 0.66), 0.0, 0.0, LowPoly.Finish.PAINT)
	var beige := LowPoly.material(Color(0.68, 0.61, 0.48), 0.0, 0.0, LowPoly.Finish.RUBBER)
	var dark := LowPoly.material(Color(0.13, 0.12, 0.14), 0.0, 0.0, LowPoly.Finish.RUBBER)
	var steel := LowPoly.material(Color(0.6, 0.61, 0.66), 0.9)
	var yellow := LowPoly.material(Color(1.0, 0.83, 0.12), 0.0, 0.0, LowPoly.Finish.PAINT)
	WeaponParts.grip(self, GRIP_CENTER, GRIP_TILT, beige, dark, steel)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.026, -0.02), Vector3(0.15, 0.05, 0.13)), cream)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.0, -0.02), Vector3(0.156, 0.008, 0.136)), beige)
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.075, 0.035]:
			LowPoly.part(self, LowPoly.bolt(Vector3(x * 0.066, 0.051, z), Vector3.UP, 0.0045, 0.002), steel)
	# Aro do botão; adesivo sorridente virado para quem segura.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.05, -0.02), Vector3.UP, PackedVector2Array([Vector2(0, 0.047), Vector2(0.006, 0.046), Vector2(0.009, 0.041), Vector2(0.004, 0.038)]), 24), steel)
	var face := Vector3(0.0, 0.026, 0.0455)
	LowPoly.part(self, LowPoly.lathe(face + Vector3(-0.045, 0, 0), Vector3.BACK, PackedVector2Array([Vector2(0, 0.017), Vector2(0.0016, 0.0165), Vector2(0.0016, 0)]), 20), yellow)
	for x: float in [-0.006, 0.006]:
		LowPoly.part(self, LowPoly.box(face + Vector3(-0.045 + x, 0.005, 0.002), Vector3(0.003, 0.006, 0.001)), dark)
	var smile := PackedVector3Array()
	var thin := PackedVector2Array()
	for k in 7:
		var a := lerpf(PI * 1.15, PI * 1.85, k / 6.0)
		smile.append(face + Vector3(-0.045 + cos(a) * 0.0095, sin(a) * 0.0095 + 0.001, 0.002))
		thin.append(Vector2(0.0012, 0.0012))
	LowPoly.part(self, LowPoly.tube(smile, thin, 5), dark)
	LowPoly.part(self, LowPoly.box(face + Vector3(0.022, 0.0, 0.001), Vector3(0.05, 0.02, 0.001), Basis(Vector3.BACK, 0.05)), LowPoly.material(Color(0.95, 0.93, 0.86), 0.0, 0.0, LowPoly.Finish.CLOTH))  # etiqueta
	for k in 3:
		LowPoly.part(self, LowPoly.box(face + Vector3(0.02, 0.005 - k * 0.005, 0.002), Vector3(0.034 - k * 0.006, 0.0014, 0.0006), Basis(Vector3.BACK, 0.05)), dark)
	# Antena torta com bolinha.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(-0.06, 0.05, -0.068), Vector3(-0.066, 0.1, -0.072), Vector3(-0.062, 0.15, -0.085)]),
			PackedVector2Array([Vector2(0.003, 0.003), Vector2(0.002, 0.002), Vector2(0.0015, 0.0015)]), 6), steel)
	LowPoly.part(self, LowPoly.lathe(Vector3(-0.062, 0.145, -0.085), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(0.002, 0.005), Vector2(0.006, 0.0065), Vector2(0.011, 0.004), Vector2(0.013, 0)]), 10), yellow)
	_green = LowPoly.part(self, LowPoly.box(Vector3(0.058, 0.053, -0.05), Vector3(0.01, 0.006, 0.01)), LowPoly.material(Color(0.3, 1.0, 0.4), 0.0, 3.0))
	_red = LowPoly.part(self, LowPoly.box(Vector3(0.058, 0.053, -0.05), Vector3(0.01, 0.006, 0.01)), LowPoly.material(Color(1.0, 0.2, 0.12), 0.0, 1.5))
	LowPoly.fuse(self, [_green, _red], INK)
	_button = Node3D.new()
	_button.position = BUTTON
	add_child(_button)
	LowPoly.part(_button, LowPoly.lathe(Vector3(0, -0.024, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0.037), Vector2(0.012, 0.037), Vector2(0.019, 0.032), Vector2(0.023, 0.019), Vector2(0.024, 0)]), 28),
			LowPoly.material(Color(0.95, 0.06, 0.05), 0.0, 0.35))


func press() -> void:
	_down = 1.0


func kick() -> void:
	press()


func _process(delta: float) -> void:
	_down = maxf(0.0, _down - delta * 3.5)
	_button.position = BUTTON + Vector3.DOWN * TRAVEL * smoothstep(0.0, 0.5, _down)
	_green.visible = armed
	_red.visible = not armed and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.4
