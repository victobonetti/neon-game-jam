extends Node3D
## Bazuca lo-fi (ADR-55): tubo verde-oliva com faixas amarelas, boca larga com o nariz vermelho
## do foguete aparecendo quando carregada, sino de escape atrás, apoio de ombro, mira de
## armação e cabo de pistola (a mesma pega da pistola, para a mão fechar igual).
## Origem = mão (empunhadura); aponta para −Z. `kick()` dá o disparo: clarão na boca e fumaça
## atrás. `set_loaded()` mostra ou esconde o foguete.

const GunModel := preload("res://src/weapons/gun_model.gd")
const GRIP_CENTER := GunModel.GRIP_CENTER
const TUBE_Y := 0.1  ## altura do eixo do tubo acima da mão
const MUZZLE := Vector3(0.0, TUBE_Y, -0.74)
const TUBE_R := 0.07

var _warhead: Node3D
var _flash: MeshInstance3D
var _back_blast: MeshInstance3D
var _flash_t := 0.0
var back_blast := true  ## jato de fogo atrás no disparo (desligado na mão do jogador)


func _ready() -> void:
	var olive := LowPoly.material(Color(0.3, 0.34, 0.2), 0.1)
	var olive_dark := LowPoly.material(Color(0.18, 0.2, 0.12), 0.1)
	var stripe := LowPoly.material(Color(0.95, 0.75, 0.15), 0.0, 0.6)
	var steel := LowPoly.material(Color(0.32, 0.33, 0.37), 0.9)
	var rubber := LowPoly.material(Color(0.05, 0.05, 0.06))
	var bore := LowPoly.material(Color(0.01, 0.01, 0.01))
	var red := LowPoly.material(Color(0.9, 0.15, 0.1), 0.2, 0.8)
	var grip_basis := Basis(Vector3.RIGHT, GunModel.GRIP_TILT)
	# Cabo e gatilho.
	LowPoly.part(self, LowPoly.box(GRIP_CENTER, Vector3(0.036, 0.12, 0.05), grip_basis), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.02, -0.02), Vector3(0.04, 0.06, 0.12)), olive_dark)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.018, -0.052), Vector3(0.008, 0.028, 0.008), Basis(Vector3.RIGHT, 0.3)), steel)
	# Tubo, boca reforçada e sino de escape.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, 0.42), Vector3(0, TUBE_Y, -0.7), TUBE_R, TUBE_R, 8), olive)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, -0.66), MUZZLE, TUBE_R + 0.012, TUBE_R + 0.012, 8), olive_dark)
	LowPoly.part(self, LowPoly.frustum(MUZZLE, MUZZLE + Vector3(0, 0, -0.003), TUBE_R - 0.01, TUBE_R - 0.01, 8), bore)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, 0.42), Vector3(0, TUBE_Y, 0.56), TUBE_R, TUBE_R + 0.035, 8), olive_dark)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, 0.557), Vector3(0, TUBE_Y, 0.56), TUBE_R + 0.02, TUBE_R + 0.02, 8), bore)
	for z: float in [-0.45, 0.2]:
		LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, z), Vector3(0, TUBE_Y, z - 0.04), TUBE_R + 0.003, TUBE_R + 0.003, 8), stripe)
	# Apoio de ombro e mira de armação.
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y - 0.08, 0.28), Vector3(0.05, 0.05, 0.16)), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y + TUBE_R + 0.03, -0.12), Vector3(0.05, 0.05, 0.006)), steel)
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y + TUBE_R + 0.03, -0.12), Vector3(0.03, 0.03, 0.007)), bore)
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y + TUBE_R + 0.015, -0.6), Vector3(0.008, 0.03, 0.008)), steel)
	# Foguete na boca: nariz vermelho com ponta de aço.
	_warhead = Node3D.new()
	add_child(_warhead)
	LowPoly.part(_warhead, LowPoly.frustum(MUZZLE + Vector3(0, 0, 0.02), MUZZLE + Vector3(0, 0, -0.1), TUBE_R - 0.012, TUBE_R - 0.004, 8), red)
	LowPoly.part(_warhead, LowPoly.frustum(MUZZLE + Vector3(0, 0, -0.1), MUZZLE + Vector3(0, 0, -0.2), TUBE_R - 0.004, 0.01, 8), red)
	LowPoly.part(_warhead, LowPoly.frustum(MUZZLE + Vector3(0, 0, -0.2), MUZZLE + Vector3(0, 0, -0.23), 0.012, 0.004, 6), steel)
	# Clarão na boca e jato de trás no disparo.
	_flash = LowPoly.part(self, LowPoly.box(MUZZLE + Vector3(0, 0, -0.15), Vector3(0.3, 0.3, 0.3)), LowPoly.material(Color(1.0, 0.8, 0.4), 0.0, 6.0))
	_flash.visible = false
	_back_blast = LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, 0.56), Vector3(0, TUBE_Y, 1.2), 0.08, 0.3, 6), LowPoly.material(Color(1.0, 0.85, 0.6), 0.0, 4.0))
	_back_blast.visible = false


func set_loaded(on: bool) -> void:
	if _warhead != null:
		_warhead.visible = on


func kick() -> void:
	_flash_t = 0.12
	set_loaded(false)


func _process(delta: float) -> void:
	_flash_t = maxf(0.0, _flash_t - delta / maxf(Engine.time_scale, 0.05))
	if _flash != null:
		_flash.visible = _flash_t > 0.0
		_back_blast.visible = _flash_t > 0.0 and back_blast
