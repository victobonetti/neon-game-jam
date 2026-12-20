extends Node3D
## Pistola lo-fi (ADR-46): ferrolho escuro, cano, empunhadura e um filete neon na cor da equipe.
## Origem = mão; aponta para −Z. `kick()` dá o tranco do tiro (sobe e recua) e um clarão na boca.

const MUZZLE := Vector3(0.0, 0.035, -0.26)
var accent := Color(0.3, 1.0, 0.9)
var _recoil := 0.0
var _flash: MeshInstance3D
var _mag: Node3D


func _ready() -> void:
	var dark := LowPoly.material(Color(0.1, 0.1, 0.12), 0.6)
	var steel := LowPoly.material(Color(0.3, 0.31, 0.35), 0.85)
	var glow := LowPoly.material(accent, 0.0, 2.5)
	# Empunhadura inclinada, na mão.
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.05, 0.02), Vector3(0.035, 0.11, 0.045), Basis(Vector3.RIGHT, 0.25)), dark)
	# Ferrolho e cano.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.035, -0.08), Vector3(0.04, 0.045, 0.2)), dark)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.035, -0.17), Vector3(0, 0.035, -0.25), 0.012, 0.012, 6), steel)
	# Miras (ADR-48): alça com dois pontos e massa com um ponto, como se vê mirando.
	var sight := LowPoly.material(Color(0.2, 0.2, 0.23), 0.6)
	var dot := LowPoly.material(Color(1.0, 0.9, 0.5), 0.0, 3.0)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.013, 0.064, 0.012), Vector3(0.01, 0.014, 0.012)), sight)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.013, 0.066, 0.019), Vector3(0.005, 0.005, 0.002)), dot)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.064, -0.165), Vector3(0.006, 0.016, 0.01)), sight)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.068, -0.159), Vector3(0.005, 0.005, 0.002)), glow)
	# Traseira do ferrolho um pouco mais clara, para não virar um bloco preto de perto.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.035, 0.021), Vector3(0.036, 0.04, 0.002)), steel)
	# Filete neon ao longo do ferrolho.
	LowPoly.part(self, LowPoly.box(Vector3(0.021, 0.04, -0.08), Vector3(0.004, 0.01, 0.17)), glow)
	LowPoly.part(self, LowPoly.box(Vector3(-0.021, 0.04, -0.08), Vector3(0.004, 0.01, 0.17)), glow)
	# Pente (ADR-48): base com filete na cor da equipe; sai e entra na recarga.
	_mag = Node3D.new()
	add_child(_mag)
	LowPoly.part(_mag, LowPoly.box(Vector3(0, -0.1, 0.035), Vector3(0.03, 0.05, 0.04), Basis(Vector3.RIGHT, 0.25)), steel)
	LowPoly.part(_mag, LowPoly.box(Vector3(0, -0.125, 0.042), Vector3(0.038, 0.01, 0.048), Basis(Vector3.RIGHT, 0.25)), glow)
	# Clarão da boca: estrela achatada, visível só no instante do tiro.
	_flash = LowPoly.part(self, LowPoly.box(MUZZLE + Vector3(0, 0, -0.04), Vector3(0.09, 0.09, 0.1)),
			LowPoly.material(Color(1.0, 0.85, 0.4), 0.0, 6.0))
	_flash.visible = false


func set_mag(present: bool) -> void:
	if _mag != null:
		_mag.visible = present


## Um pente vazio cai da pistola e some (recarga, ADR-48). `holder`: quem leva a pistola (a
## moto), para o pente cair junto com ela e não ficar para trás a 40 m/s.
func drop_mag(holder: Node3D) -> void:
	if _mag == null or not is_inside_tree() or holder == null:
		return
	var copy := _mag.duplicate() as Node3D
	copy.set_script(preload("res://src/weapons/falling_part.gd"))
	copy.visible = true
	holder.add_child(copy)
	copy.global_transform = _mag.global_transform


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
