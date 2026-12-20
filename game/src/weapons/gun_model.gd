extends Node3D
## Pistola lo-fi (ADR-46, detalhada no ADR-49): armação escura de polímero, ferrolho de aço
## escovado com serrilhas, janela de ejeção, alça e massa com pontos luminosos, cano com bucha,
## trilho com módulo de laser, guarda-mato, gatilho, cão, painéis de borracha no cabo e pente
## com base neon na cor da equipe. Origem = mão (empunhadura); aponta para −Z.
## `kick()` dá o tiro: o ferrolho corre para trás e volta, clarão na boca. A pistola inteira não
## se mexe sozinha: o coice vem do braço de quem a segura.

const MUZZLE := Vector3(0.0, 0.04, -0.245)
const SIGHT_Y := 0.077  ## altura da linha de mira (alça e massa) acima da origem
const GRIP_CENTER := Vector3(0.0, -0.05, 0.03)
const GRIP_TILT := -0.26  ## rad: o cabo inclina com a base para trás
const GRIP_HALF := 0.018  ## meia largura do cabo (onde a mão fecha)
var accent := Color(0.3, 1.0, 0.9)
var _slide_back := 0.0
var _slide: Node3D
var _flash: MeshInstance3D
var _mag: Node3D


func _ready() -> void:
	var frame := LowPoly.material(Color(0.09, 0.09, 0.11), 0.2)
	var rubber := LowPoly.material(Color(0.05, 0.05, 0.06))
	var steel := LowPoly.material(Color(0.36, 0.37, 0.42), 0.9)
	var steel_dark := LowPoly.material(Color(0.2, 0.2, 0.23), 0.8)
	var bore := LowPoly.material(Color(0.01, 0.01, 0.01))
	var glow := LowPoly.material(accent, 0.0, 2.5)
	var dot := LowPoly.material(Color(1.0, 0.9, 0.5), 0.0, 3.0)
	var grip_basis := Basis(Vector3.RIGHT, GRIP_TILT)
	# Armação: cabo inclinado, painéis de borracha, rabo de castor e corpo sob o ferrolho.
	LowPoly.part(self, LowPoly.box(GRIP_CENTER, Vector3(GRIP_HALF * 2.0, 0.12, 0.05), grip_basis), frame)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(GRIP_CENTER + Vector3(side * (GRIP_HALF + 0.001), -0.005, 0.0), Vector3(0.003, 0.085, 0.038), grip_basis), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.008, 0.058), Vector3(0.034, 0.014, 0.03)), frame)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.003, -0.07), Vector3(0.036, 0.024, 0.15)), frame)
	# Guarda-mato e gatilho.
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.04, -0.075), Vector3(0.012, 0.006, 0.07)), frame)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.022, -0.108), Vector3(0.012, 0.04, 0.008)), frame)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.018, -0.052), Vector3(0.008, 0.028, 0.008), Basis(Vector3.RIGHT, 0.3)), steel)
	# Trilho e módulo de laser sob o cano.
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.016, -0.135), Vector3(0.03, 0.012, 0.06)), steel_dark)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.03, -0.14), Vector3(0.026, 0.022, 0.055)), frame)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.03, -0.168), Vector3(0.008, 0.008, 0.002)), LowPoly.material(Color(1.0, 0.2, 0.15), 0.0, 3.0))
	# Ferrolho: corre para trás no tiro.
	_slide = Node3D.new()
	add_child(_slide)
	LowPoly.part(_slide, LowPoly.box(Vector3(0, 0.04, -0.09), Vector3(0.042, 0.05, 0.23)), steel)
	LowPoly.part(_slide, LowPoly.box(Vector3(0, 0.066, -0.09), Vector3(0.03, 0.004, 0.21)), steel_dark)
	for i in 5:
		for side: float in [-1.0, 1.0]:
			LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.0215, 0.042, 0.005 - i * 0.008), Vector3(0.002, 0.036, 0.003)), steel_dark)
			if i < 3:
				LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.0215, 0.042, -0.175 - i * 0.008), Vector3(0.002, 0.03, 0.003)), steel_dark)
	LowPoly.part(_slide, LowPoly.box(Vector3(0.0215, 0.05, -0.06), Vector3(0.002, 0.02, 0.05)), bore)  # janela de ejeção
	LowPoly.part(_slide, LowPoly.box(Vector3(0, 0.04, 0.021), Vector3(0.036, 0.04, 0.002)), steel_dark)
	# Alça (dois pontos) e massa (um ponto na cor da equipe).
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.012, 0.071, 0.012), Vector3(0.01, 0.012, 0.012)), steel_dark)
		LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.012, SIGHT_Y - 0.003, 0.019), Vector3(0.005, 0.005, 0.002)), dot)
	LowPoly.part(_slide, LowPoly.box(Vector3(0, 0.072, -0.19), Vector3(0.006, 0.014, 0.01)), steel_dark)
	LowPoly.part(_slide, LowPoly.box(Vector3(0, SIGHT_Y - 0.001, -0.184), Vector3(0.005, 0.005, 0.002)), glow)
	# Filetes neon nas laterais do ferrolho.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.0215, 0.03, -0.12), Vector3(0.003, 0.006, 0.08)), glow)
	# Cano com bucha e boca escura.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.04, -0.2), Vector3(0, 0.04, -0.24), 0.014, 0.014, 8), steel)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.04, -0.2405), Vector3(0, 0.04, -0.242), 0.008, 0.008, 6), bore)
	# Cão e trava do ferrolho.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.05, 0.03), Vector3(0.01, 0.022, 0.012), Basis(Vector3.RIGHT, -0.4)), steel_dark)
	LowPoly.part(self, LowPoly.box(Vector3(-0.022, 0.02, -0.03), Vector3(0.004, 0.008, 0.025)), steel_dark)
	# Pente: base com filete na cor da equipe; sai e entra na recarga.
	_mag = Node3D.new()
	add_child(_mag)
	LowPoly.part(_mag, LowPoly.box(GRIP_CENTER + grip_basis * Vector3(0, -0.055, 0.002), Vector3(0.032, 0.03, 0.044), grip_basis), steel)
	LowPoly.part(_mag, LowPoly.box(GRIP_CENTER + grip_basis * Vector3(0, -0.072, 0.004), Vector3(0.038, 0.008, 0.05), grip_basis), glow)
	# Clarão da boca: visível só no instante do tiro.
	_flash = LowPoly.part(self, LowPoly.box(MUZZLE + Vector3(0, 0, -0.045), Vector3(0.1, 0.1, 0.11)),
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
	_slide_back = 1.0
	if _flash != null:
		_flash.visible = true


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_slide_back = maxf(0.0, _slide_back - real * 9.0)
	if _flash != null and _flash.visible and _slide_back < 0.7:
		_flash.visible = false
	if _slide != null:
		_slide.position = Vector3(0, 0, 0.035 * sin(_slide_back * PI * 0.5))
