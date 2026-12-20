extends Node3D
## Pistola lo-fi (ADR-46): ferrolho escuro, cano, empunhadura e um filete neon na cor da equipe.
## Origem = mão; aponta para −Z. `kick()` dá o tranco do tiro (sobe e recua) e um clarão na boca.

const MUZZLE := Vector3(0.0, 0.035, -0.26)
var accent := Color(0.3, 1.0, 0.9)
var _recoil := 0.0
var _flash: MeshInstance3D


func _ready() -> void:
	var dark := LowPoly.material(Color(0.1, 0.1, 0.12), 0.6)
	var steel := LowPoly.material(Color(0.3, 0.31, 0.35), 0.85)
	var glow := LowPoly.material(accent, 0.0, 2.5)
	# Empunhadura inclinada, na mão.
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.05, 0.02), Vector3(0.035, 0.11, 0.045), Basis(Vector3.RIGHT, 0.25)), dark)
	# Ferrolho e cano.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.035, -0.08), Vector3(0.04, 0.045, 0.2)), dark)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.035, -0.17), Vector3(0, 0.035, -0.25), 0.012, 0.012, 6), steel)
	# Filete neon ao longo do ferrolho.
	LowPoly.part(self, LowPoly.box(Vector3(0.021, 0.04, -0.08), Vector3(0.004, 0.01, 0.17)), glow)
	LowPoly.part(self, LowPoly.box(Vector3(-0.021, 0.04, -0.08), Vector3(0.004, 0.01, 0.17)), glow)
	# Clarão da boca: estrela achatada, visível só no instante do tiro.
	_flash = LowPoly.part(self, LowPoly.box(MUZZLE + Vector3(0, 0, -0.04), Vector3(0.09, 0.09, 0.1)),
			LowPoly.material(Color(1.0, 0.85, 0.4), 0.0, 6.0))
	_flash.visible = false


func kick() -> void:
	_recoil = 1.0
	_flash.visible = true


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_recoil = maxf(0.0, _recoil - real * 7.0)
	if _flash.visible and _recoil < 0.7:
		_flash.visible = false
	position = Vector3(0, 0.0, 0.06 * _recoil)
	rotation = Vector3(0.45 * _recoil, 0.0, 0.0)
