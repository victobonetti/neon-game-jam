extends Node3D
## Lança-chamas de mão do RASTRO DE FOGO (ADR-54): cabo de pistola (mesma pega da pistola, para
## a mão do piloto fechar igual), corpo de aço, tanque laranja com faixas de perigo e manômetro,
## mangueira, cano longo com aletas e bico. A chama-piloto azul fica acesa enquanto a arma está
## na mão; segurando o clique o bico cospe uma labareda (a chama na pista é do FireFx).
## Origem = mão (empunhadura); aponta para −Z.
## ADR-60: uma faixa acesa no tanque mostra o combustível (`fuel`), o bico fica em brasa enquanto
## solta fogo e o jato do bico é só o núcleo; a labareda para a frente é do FireFx.

const GunModel := preload("res://src/weapons/gun_model.gd")
const GRIP_CENTER := GunModel.GRIP_CENTER
const GRIP_TILT := GunModel.GRIP_TILT
const NOZZLE := Vector3(0.0, 0.03, -0.46)

var accent := Color(1.0, 0.5, 0.12)
var firing := false
var fuel := 1.0  ## 0 a 1, desenhado na faixa do tanque
var _fuel_bar: MeshInstance3D
var _fuel_mat: StandardMaterial3D
var _tip_mat: StandardMaterial3D
var _heat := 0.0
var _pilot: MeshInstance3D
var _jet: MeshInstance3D
var _time := 0.0


func _ready() -> void:
	var frame := LowPoly.material(Color(0.09, 0.09, 0.11), 0.2)
	var rubber := LowPoly.material(Color(0.05, 0.05, 0.06))
	var steel := LowPoly.material(Color(0.36, 0.37, 0.42), 0.9)
	var steel_dark := LowPoly.material(Color(0.2, 0.2, 0.23), 0.8)
	var tank := LowPoly.material(accent, 0.3)
	var hazard := LowPoly.material(Color(0.08, 0.07, 0.05))
	var glass := LowPoly.material(Color(0.9, 0.9, 0.8), 0.0, 1.2)
	var grip_basis := Basis(Vector3.RIGHT, GRIP_TILT)
	# Cabo e gatilho: a mesma pega da pistola.
	LowPoly.part(self, LowPoly.box(GRIP_CENTER, Vector3(0.036, 0.12, 0.05), grip_basis), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.04, -0.075), Vector3(0.012, 0.006, 0.07)), frame)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.018, -0.052), Vector3(0.008, 0.028, 0.008), Basis(Vector3.RIGHT, 0.3)), steel)
	# Corpo sobre o cabo.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.02, -0.06), Vector3(0.05, 0.05, 0.2)), frame)
	# Tanque deitado sob o cano, com faixas de perigo e manômetro.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, -0.025, -0.1), Vector3(0, -0.025, -0.3), 0.04, 0.04, 8), tank)
	for z: float in [-0.14, -0.2, -0.26]:
		LowPoly.part(self, LowPoly.frustum(Vector3(0, -0.025, z), Vector3(0, -0.025, z - 0.012), 0.0415, 0.0415, 8), hazard)
	LowPoly.part(self, LowPoly.frustum(Vector3(0.035, 0.0, -0.2), Vector3(0.05, 0.0, -0.2), 0.016, 0.016, 8), steel_dark)
	LowPoly.part(self, LowPoly.box(Vector3(0.051, 0.0, -0.2), Vector3(0.002, 0.022, 0.022)), glass)
	# Mangueira do tanque ao corpo.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(-0.03, -0.03, -0.09), Vector3(-0.045, -0.01, -0.04), Vector3(-0.03, 0.02, 0.0)]),
			PackedVector2Array([Vector2(0.008, 0.008), Vector2(0.008, 0.008), Vector2(0.008, 0.008)]), 5), rubber)
	# Cano longo com aletas e bico alargado.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.03, -0.16), Vector3(0, 0.03, -0.42), 0.014, 0.014, 8), steel)
	for i in 5:
		var z := -0.2 - i * 0.04
		LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.03, z), Vector3(0, 0.03, z - 0.008), 0.024, 0.024, 8), steel_dark)
	_tip_mat = LowPoly.material(Color(0.2, 0.2, 0.23), 0.8)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.03, -0.42), NOZZLE, 0.016, 0.026, 8), _tip_mat)
	# Faixa de combustível no lado do tanque virado para o olho: encolhe para trás ao gastar.
	LowPoly.part(self, LowPoly.box(Vector3(0.041, -0.025, -0.2), Vector3(0.004, 0.018, 0.2)), hazard)
	_fuel_mat = LowPoly.material(Color(1.0, 0.6, 0.15), 0.0, 4.0)
	_fuel_bar = LowPoly.part(self, LowPoly.box(Vector3(0, 0, -0.1), Vector3(0.004, 0.012, 0.2)), _fuel_mat)
	_fuel_bar.position = Vector3(0.044, -0.025, -0.1)
	# Chama-piloto azul sob o bico e labareda (só segurando o clique).
	_pilot = LowPoly.part(self, LowPoly.box(NOZZLE + Vector3(0, -0.03, 0.01), Vector3(0.012, 0.018, 0.012)),
			LowPoly.material(Color(0.4, 0.7, 1.0), 0.0, 4.0))
	var jet_root := Node3D.new()
	jet_root.position = NOZZLE
	add_child(jet_root)
	_jet = LowPoly.part(jet_root, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0, -0.35), 0.018, 0.06, 6),
			LowPoly.material(Color(1.0, 0.55, 0.15), 0.0, 4.0))
	_jet.visible = false


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_time += real
	_heat = move_toward(_heat, 1.0 if firing else 0.0, real * (2.5 if firing else 0.6))
	if _tip_mat != null:
		_tip_mat.emission_enabled = _heat > 0.02
		_tip_mat.emission = Color(1.0, 0.35, 0.1)
		_tip_mat.emission_energy_multiplier = 3.0 * _heat
	if _fuel_bar != null:
		var f := clampf(fuel, 0.0, 1.0)
		_fuel_bar.scale = Vector3(1.0, 1.0, maxf(f, 0.001))
		var low := f < 0.25
		var blink := low and fmod(_time * 5.0, 1.0) < 0.5
		_fuel_mat.emission = Color(1.0, 0.2, 0.1) if low else Color(1.0, 0.6, 0.15)
		_fuel_mat.emission_energy_multiplier = 0.8 if blink else 4.0
	if _jet != null:
		_jet.visible = firing
		if firing:
			var s := 0.8 + 0.35 * absf(sin(_time * 31.0)) + 0.15 * sin(_time * 53.0)
			_jet.scale = Vector3(s, s, 0.8 + 0.4 * s)
	if _pilot != null:
		_pilot.visible = not firing
