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
const INK := Color(0.02, 0.015, 0.03)  ## contorno das armas
const GRIP_HALF := 0.018  ## meia largura do cabo (onde a mão fecha)
var accent := Color(0.3, 1.0, 0.9)
var pull := 0.0  ## 0 a 1: ferrolho puxado com a mão (recarga, ADR-86)
var _slide_back := 0.0
var _slide: Node3D
var _flash: MuzzleFlash
var _mag: Node3D


func _ready() -> void:
	var frame := LowPoly.material(Color(0.17, 0.17, 0.2), 0.2, 0.0, LowPoly.Finish.RUBBER)
	var rubber := LowPoly.material(Color(0.1, 0.1, 0.12), 0.0, 0.0, LowPoly.Finish.RUBBER)
	var steel := LowPoly.material(Color(0.46, 0.47, 0.53), 0.9)
	var steel_dark := LowPoly.material(Color(0.33, 0.34, 0.39), 0.8)
	var chrome := LowPoly.material(Color(0.78, 0.79, 0.83), 0.95)
	var bore := LowPoly.material(Color(0.01, 0.01, 0.01))
	var glow := LowPoly.material(accent, 0.0, 2.5)
	var dot := LowPoly.material(Color(1.0, 0.9, 0.5), 0.0, 3.0)
	var side_xf := Transform3D(LowPoly.SIDE, Vector3.ZERO)
	# Armação de polímero: rabo de castor, corpo sob o ferrolho e proteção do cano.
	WeaponParts.grip(self, GRIP_CENTER, GRIP_TILT, frame, rubber, steel)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.074, 0.006), Vector2(0.05, 0.016), Vector2(-0.146, 0.016), Vector2(-0.15, 0.006), Vector2(-0.146, -0.01),
			Vector2(-0.1, -0.014), Vector2(-0.04, -0.012), Vector2(0.0, -0.02), Vector2(0.05, -0.004)]), 0.035, 0.005, side_xf), frame)
	WeaponParts.trigger(self, frame, steel)
	# Trilho e módulo de laser sob o cano, com lente e parafusos.
	WeaponParts.rail(self, Vector3(0, -0.014, -0.128), 0.055, 0.026, steel_dark, true)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(-0.102, -0.022), Vector2(-0.166, -0.022), Vector2(-0.17, -0.03), Vector2(-0.166, -0.042), Vector2(-0.112, -0.042), Vector2(-0.102, -0.034)]),
			0.026, 0.004, side_xf), frame)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, -0.031, -0.168), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.009), Vector2(0.006, 0.009), Vector2(0.006, 0.006), Vector2(0.002, 0.005)]), 12), steel_dark)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.031, -0.1715), Vector3(0.008, 0.008, 0.002)), LowPoly.material(Color(1.0, 0.2, 0.15), 0.0, 3.0))
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.bolt(Vector3(side * 0.0125, -0.032, -0.122), Vector3(side, 0, 0), 0.0032, 0.0016), steel)
		for z: float in [0.03, -0.022, -0.082]:  # pinos da armação
			LowPoly.part(self, LowPoly.bolt(Vector3(side * 0.0172, 0.004, z), Vector3(side, 0, 0), 0.0032, 0.0014), steel)
	# Ferrolho: corre para trás no tiro. Perfil chanfrado, ranhuras inclinadas, janela com o cano dentro.
	_slide = Node3D.new()
	add_child(_slide)
	LowPoly.part(_slide, LowPoly.plate(PackedVector2Array([Vector2(0.024, 0.018), Vector2(0.026, 0.05), Vector2(0.02, 0.064), Vector2(-0.19, 0.064), Vector2(-0.204, 0.054),
			Vector2(-0.206, 0.03), Vector2(-0.196, 0.018)]), 0.04, 0.007, side_xf), steel)
	LowPoly.part(_slide, LowPoly.box(Vector3(0, 0.0655, -0.085), Vector3(0.019, 0.004, 0.2)), steel_dark)
	for i in 14:  # filetes antirreflexo no alto
		LowPoly.part(_slide, LowPoly.box(Vector3(0, 0.068, -0.012 - i * 0.012), Vector3(0.017, 0.0016, 0.004)), steel_dark)
	var slant := Basis(Vector3.RIGHT, 0.3)
	for side: float in [-1.0, 1.0]:
		for i in 7:
			LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.0202, 0.041, 0.012 - i * 0.0068), Vector3(0.0022, 0.034, 0.0028), slant), steel_dark)
		for i in 5:
			LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.0202, 0.04, -0.164 - i * 0.0068), Vector3(0.0022, 0.028, 0.0028), slant), steel_dark)
		# Filete neon num rebaixo.
		LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.0198, 0.029, -0.1), Vector3(0.0024, 0.0095, 0.1)), bore)
		LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.0205, 0.029, -0.1), Vector3(0.0024, 0.0045, 0.092)), glow)
	LowPoly.part(_slide, LowPoly.box(Vector3(0.0165, 0.0545, -0.062), Vector3(0.0085, 0.0205, 0.052)), bore)  # janela de ejeção
	LowPoly.part(_slide, LowPoly.lathe(Vector3(0.0125, 0.053, -0.037), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.0), Vector2(0, 0.0095), Vector2(0.047, 0.0095), Vector2(0.047, 0.0)]), 12), chrome)
	LowPoly.part(_slide, LowPoly.box(Vector3(0.0206, 0.05, -0.028), Vector3(0.002, 0.005, 0.018)), chrome)  # extrator
	LowPoly.part(_slide, LowPoly.box(Vector3(0, 0.04, 0.0265), Vector3(0.03, 0.034, 0.003)), steel_dark)
	LowPoly.part(_slide, LowPoly.bolt(Vector3(0, 0.044, 0.028), Vector3.BACK, 0.006, 0.002), chrome)
	# Alça (dois pontos) e massa (um ponto na cor da equipe).
	LowPoly.part(_slide, LowPoly.box(Vector3(0, 0.068, 0.012), Vector3(0.034, 0.007, 0.015)), steel_dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.0115, 0.0745, 0.012), Vector3(0.0105, 0.0085, 0.014)), steel_dark)
		LowPoly.part(_slide, LowPoly.box(Vector3(side * 0.012, SIGHT_Y - 0.003, 0.0195), Vector3(0.005, 0.005, 0.002)), dot)
	LowPoly.part(_slide, LowPoly.plate(PackedVector2Array([Vector2(-0.176, 0.066), Vector2(-0.184, SIGHT_Y + 0.0015), Vector2(-0.189, SIGHT_Y + 0.0015), Vector2(-0.198, 0.066)]), 0.006, 0.001, side_xf), steel_dark)
	LowPoly.part(_slide, LowPoly.box(Vector3(0, SIGHT_Y - 0.001, -0.1825), Vector3(0.005, 0.005, 0.002)), glow)
	# Cano e compensador com duas janelas em cima.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.04, -0.196), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.012), Vector2(0.012, 0.012), Vector2(0.012, 0.0185), Vector2(0.015, 0.02),
			Vector2(0.042, 0.02), Vector2(0.046, 0.0175), Vector2(0.046, 0.0095), Vector2(0.03, 0.008)]), 16), chrome)
	for z: float in [-0.219, -0.231]:
		LowPoly.part(self, LowPoly.box(Vector3(0, 0.0585, z), Vector3(0.016, 0.004, 0.005)), bore)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.04, -0.228), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.0085), Vector2(0, 0)]), 12), bore)
	# Cão, trava do ferrolho e retém do pente.
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.022, 0.03), Vector2(0.034, 0.034), Vector2(0.043, 0.056), Vector2(0.036, 0.06), Vector2(0.026, 0.046)]), 0.009, 0.002, side_xf), steel_dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.0195, 0.012, -0.02), Vector3(0.004, 0.007, 0.034)), steel_dark)
		LowPoly.part(self, LowPoly.bolt(Vector3(side * 0.0175, -0.018, -0.006), Vector3(side, 0, 0), 0.005, 0.003), steel_dark)
	# Pente: base com filete na cor da equipe; sai e entra na recarga.
	var grip_basis := Basis(Vector3.RIGHT, GRIP_TILT)
	_mag = Node3D.new()
	add_child(_mag)
	LowPoly.part(_mag, LowPoly.box(GRIP_CENTER + grip_basis * Vector3(0, -0.055, 0.001), Vector3(0.027, 0.03, 0.044), grip_basis), steel)
	LowPoly.part(_mag, LowPoly.box(GRIP_CENTER + grip_basis * Vector3(0, -0.0665, 0.001), Vector3(0.036, 0.007, 0.056), grip_basis), steel_dark)
	LowPoly.part(_mag, LowPoly.box(GRIP_CENTER + grip_basis * Vector3(0, -0.0725, 0.001), Vector3(0.033, 0.0055, 0.052), grip_basis), glow)
	LowPoly.fuse(self, [], INK)
	LowPoly.fuse(_slide, [], INK)
	LowPoly.fuse(_mag)
	# Clarão da boca: visível só no instante do tiro.
	_flash = MuzzleFlash.new()
	_flash.size = 0.16
	_flash.position = MUZZLE + Vector3(0, 0, -0.03)
	add_child(_flash)


func set_mag(present: bool) -> void:
	if _mag != null:
		_mag.visible = present


## Um pente novo, solto, para a mão que recarrega. Origem na base do cabo, Y subindo por ele.
func spare_mag() -> Node3D:
	var holder := Node3D.new()
	var copy := _mag.duplicate() as Node3D
	var tilt := Basis(Vector3.RIGHT, GRIP_TILT)
	copy.transform = Transform3D(tilt, GRIP_CENTER + tilt * Vector3(0, -0.075, 0.0)).affine_inverse()
	holder.add_child(copy)
	# O corpo do pente, que dentro do cabo não se vê.
	var steel := LowPoly.material(Color(0.4, 0.41, 0.46), 0.85)
	var brass := LowPoly.material(Color(0.88, 0.63, 0.22), 0.85)
	LowPoly.part(holder, LowPoly.box(Vector3(0, 0.06, 0.001), Vector3(0.022, 0.1, 0.038)), steel)
	for i in 5:
		LowPoly.part(holder, LowPoly.box(Vector3(0.0112, 0.03 + i * 0.015, 0.004), Vector3(0.001, 0.005, 0.005)), brass)
	LowPoly.part(holder, LowPoly.lathe(Vector3(0, 0.114, 0.014), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.0055), Vector2(0.018, 0.0055), Vector2(0.026, 0.002), Vector2(0.026, 0)]), 8), brass)
	return holder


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
		_flash.fire(0.05)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_slide_back = maxf(0.0, _slide_back - real * 9.0)
	if _slide != null:
		_slide.position = Vector3(0, 0, 0.035 * maxf(sin(_slide_back * PI * 0.5), pull))
