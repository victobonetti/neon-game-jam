extends Node3D
## Metralhadora lo-fi (ADR-72): caixa da culatra de aço escuro, cano longo dentro de uma luva
## perfurada, freio de boca, alça de transporte com uma mira holográfica em cima, coronha curta, punho com a
## mesma pega da pistola e um carregador-tambor embaixo, com a faixa de munição aparecendo.
## Origem = mão (empunhadura); aponta para −Z.
## - `kick()`: um tiro (o ferrolho corre, clarão em estrela na boca).
## - `heat` (0 a 1): o cano fica em brasa com a rajada.
## - `reload` (0 a 1, ou negativo fora da recarga): o tambor desce, some e volta cheio.

const GunModel := preload("res://src/weapons/gun_model.gd")
const GRIP_CENTER := GunModel.GRIP_CENTER
const MUZZLE := Vector3(0.0, 0.05, -0.78)
const EJECT := Vector3(0.05, 0.06, -0.12)  ## janela de ejeção, à direita
const SIGHT_Y := 0.172  ## altura da linha de mira acima da origem (centro da janela)
const SIGHT_WINDOW := Vector2(0.03, 0.024)  ## m: meia largura e meia altura da janela da mira

const DRUM := Vector3(0.0, -0.04, -0.2)  ## centro do tambor
const DRUM_PATH := Vector3(0.1, -0.34, 0.14)  ## por onde ele cai e volta, na mão direita
const BOLT_KNOB := Vector3(0.06, 0.07, -0.05)  ## alavanca de armar

var pull := 0.0  ## 0 a 1: ferrolho puxado com a mão (recarga, ADR-86)
var heat := 0.0
var reload := -1.0
var _bolt: Node3D
var _flash: MuzzleFlash
var _drum: Node3D
var _heat_mat: ShaderMaterial
var _bolt_t := 0.0


func _ready() -> void:
	var steel := LowPoly.material(Color(0.52, 0.53, 0.59), 0.9)
	var dark := LowPoly.material(Color(0.26, 0.265, 0.31), 0.6)
	var poly := LowPoly.material(Color(0.16, 0.16, 0.18), 0.1, 0.0, LowPoly.Finish.RUBBER)
	var rubber := LowPoly.material(Color(0.09, 0.09, 0.1), 0.0, 0.0, LowPoly.Finish.RUBBER)
	var bore := LowPoly.material(Color(0.01, 0.01, 0.01))
	var brass := LowPoly.material(Color(0.88, 0.63, 0.22), 0.85)
	var copper := LowPoly.material(Color(0.8, 0.4, 0.22), 0.85)
	var olive := LowPoly.material(Color(0.24, 0.27, 0.17), 0.1)
	var red := LowPoly.material(Color(0.75, 0.1, 0.08))
	var dot := LowPoly.material(Color(1.0, 0.85, 0.35), 0.0, 3.0)
	var side_xf := Transform3D(LowPoly.SIDE, Vector3.ZERO)
	# Punho, gatilho e guarda.
	WeaponParts.grip(self, GRIP_CENTER, GunModel.GRIP_TILT, poly, rubber, steel)
	WeaponParts.trigger(self, dark, steel)
	# Caixa da culatra usinada, com rebaixos, tampa articulada com nervuras e a janela de ejeção à direita.
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.08, 0.02), Vector2(0.08, 0.082), Vector2(0.066, 0.092), Vector2(-0.262, 0.092), Vector2(-0.28, 0.078),
			Vector2(-0.28, 0.022), Vector2(-0.25, 0.008), Vector2(0.02, 0.008), Vector2(0.05, 0.004)]), 0.066, 0.006, side_xf), dark)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.066, 0.09), Vector2(0.05, 0.102), Vector2(-0.236, 0.104), Vector2(-0.262, 0.096), Vector2(-0.262, 0.09)]), 0.054, 0.005, side_xf), steel)
	for i in 8:
		LowPoly.part(self, LowPoly.box(Vector3(0, 0.105, 0.034 - i * 0.036), Vector3(0.056, 0.005, 0.011)), dark)
	LowPoly.part(self, LowPoly.lathe(Vector3(-0.032, 0.093, -0.268), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.007), Vector2(0.064, 0.007), Vector2(0.064, 0)]), 10), steel)  # dobradiça
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.05, 0.03), Vector2(0.05, 0.05), Vector2(0.0, 0.05), Vector2(-0.02, 0.03)]), 0.004, 0.0015, Transform3D(LowPoly.SIDE, Vector3(side * 0.033, 0, 0))), steel)
		for at: Vector2 in [Vector2(0.066, 0.072), Vector2(0.066, 0.026), Vector2(-0.018, 0.02), Vector2(-0.2, 0.024), Vector2(-0.262, 0.07), Vector2(-0.262, 0.032), Vector2(-0.206, 0.08)]:
			LowPoly.part(self, LowPoly.bolt(Vector3(side * 0.0328, at.y, at.x), Vector3(side, 0, 0), 0.0055, 0.003), steel)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.0335, 0.06, -0.232), Vector3(0.002, 0.018, 0.03)), red)  # marca de perigo
	LowPoly.part(self, LowPoly.box(Vector3(0.033, 0.06, -0.12), Vector3(0.003, 0.03, 0.09)), bore)
	LowPoly.part(self, LowPoly.box(Vector3(0.036, 0.077, -0.12), Vector3(0.006, 0.004, 0.098)), steel)
	_bolt = Node3D.new()
	add_child(_bolt)
	LowPoly.part(_bolt, LowPoly.lathe(Vector3(0.03, 0.06, -0.088), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.0105), Vector2(0.034, 0.0105), Vector2(0.036, 0.008), Vector2(0.06, 0.008), Vector2(0.06, 0)]), 12), steel)
	LowPoly.part(_bolt, LowPoly.lathe(Vector3(0.034, 0.07, -0.05), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0.004), Vector2(0.014, 0.004), Vector2(0.016, 0.0075), Vector2(0.03, 0.0085), Vector2(0.033, 0.006), Vector2(0.033, 0)]), 12), steel)  # alavanca de armar
	# Coronha vazada, com amortecedor e chapa de borracha estriada.
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.08, 0.036), Vector2(0.08, 0.076), Vector2(0.245, 0.072), Vector2(0.25, 0.05), Vector2(0.13, 0.05), Vector2(0.11, 0.036)]), 0.042, 0.006, side_xf), poly)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.24, -0.036), Vector2(0.252, -0.036), Vector2(0.252, 0.06), Vector2(0.232, 0.06), Vector2(0.21, 0.02)]), 0.042, 0.005, side_xf), poly)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.1, 0.02), Vector2(0.235, -0.03), Vector2(0.235, -0.012), Vector2(0.1, 0.036)]), 0.03, 0.004, side_xf), poly)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.02, 0.262), Vector3(0.05, 0.118, 0.022)), rubber)
	for i in 7:
		LowPoly.part(self, LowPoly.box(Vector3(0, -0.028 + i * 0.016, 0.2745), Vector3(0.046, 0.007, 0.004)), rubber)
	# Cano: luva perfurada, aletas de resfriamento, tubo de gás, freio de boca com janelas.
	var axis := Vector3(0, 0.05, 0)
	LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, -0.27), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.0), Vector2(0, 0.046), Vector2(0.02, 0.046), Vector2(0.024, 0.041), Vector2(0.325, 0.041),
			Vector2(0.33, 0.045), Vector2(0.348, 0.045), Vector2(0.352, 0.04), Vector2(0.352, 0.0)]), 24), olive)
	for ring in 5:
		for k in 6:
			var a := -1.5 + k * 0.6
			var out := Vector3(sin(a), cos(a), 0.0)
			LowPoly.part(self, LowPoly.tube(PackedVector3Array([axis + out * 0.0412 + Vector3(0, 0, -0.312 - ring * 0.058 - 0.028 * (k % 2)), axis + out * 0.0412 + Vector3(0, 0, -0.334 - ring * 0.058 - 0.028 * (k % 2))]),
					PackedVector2Array([Vector2(0.0075, 0.0014), Vector2(0.0075, 0.0014)]), 6, 2.6, out), bore)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, -0.002, -0.26), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.009), Vector2(0.33, 0.009), Vector2(0.332, 0.013), Vector2(0.36, 0.013), Vector2(0.362, 0.008), Vector2(0.366, 0)]), 12), steel)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(-0.6, -0.01), Vector2(-0.6, 0.05), Vector2(-0.62, 0.05), Vector2(-0.62, -0.01)]), 0.018, 0.003, side_xf), steel)
	_heat_mat = LowPoly.hot(Color(0.32, 0.32, 0.36))
	LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, -0.62), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.017), Vector2(0.018, 0.017), Vector2(0.02, 0.022), Vector2(0.026, 0.022), Vector2(0.028, 0.017),
			Vector2(0.046, 0.017), Vector2(0.048, 0.022), Vector2(0.054, 0.022), Vector2(0.056, 0.017), Vector2(0.074, 0.017), Vector2(0.076, 0.022), Vector2(0.082, 0.022), Vector2(0.084, 0.017), Vector2(0.1, 0.017)]), 16), _heat_mat)
	LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, -0.718), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.018), Vector2(0.004, 0.027), Vector2(0.012, 0.03), Vector2(0.056, 0.03), Vector2(0.0625, 0.027), Vector2(0.0625, 0.0125), Vector2(0.03, 0.011)]), 20), steel)
	for z: float in [-0.736, -0.75, -0.764]:
		for side: float in [-1.0, 1.0]:
			LowPoly.part(self, LowPoly.box(Vector3(side * 0.0285, 0.05, z), Vector3(0.006, 0.026, 0.0075)), bore)
	LowPoly.part(self, LowPoly.lathe(MUZZLE + Vector3(0, 0, 0.02), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.012), Vector2(0, 0)]), 12), bore)
	# Bipé dobrado embaixo do cano, com sapatas.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.lathe(Vector3(side * 0.024, 0.0, -0.4), Vector3(0, 0.0, -1.0), PackedVector2Array([Vector2(0, 0), Vector2(0, 0.0055), Vector2(0.1, 0.0055), Vector2(0.1, 0.004), Vector2(0.19, 0.004), Vector2(0.192, 0.0075), Vector2(0.21, 0.0075), Vector2(0.212, 0)]), 8), steel)
	# Alça de transporte com a mira em cima.
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.012, 0.102), Vector2(0.004, 0.137), Vector2(-0.206, 0.137), Vector2(-0.214, 0.102), Vector2(-0.196, 0.102), Vector2(-0.19, 0.124), Vector2(-0.01, 0.124), Vector2(-0.006, 0.102)]), 0.016, 0.003, side_xf), steel)
	# Mira holográfica (ADR-80): janela aberta em cima da alça; o ponto e o anel são da HUD.
	LowPoly.part(self, LowPoly.box(Vector3(0, SIGHT_Y - SIGHT_WINDOW.y - 0.006, -0.09), Vector3(SIGHT_WINDOW.x * 2.0 + 0.012, 0.012, 0.06)), poly)
	LowPoly.part(self, LowPoly.box(Vector3(0, SIGHT_Y + SIGHT_WINDOW.y + 0.002, -0.1), Vector3(SIGHT_WINDOW.x * 2.0 + 0.012, 0.004, 0.022)), dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * (SIGHT_WINDOW.x + 0.003), SIGHT_Y, -0.1), Vector3(0.006, SIGHT_WINDOW.y * 2.0, 0.022)), dark)
		LowPoly.part(self, LowPoly.box(Vector3(side * (SIGHT_WINDOW.x + 0.003), SIGHT_Y - SIGHT_WINDOW.y - 0.004, -0.0585), Vector3(0.005, 0.004, 0.002)), dot)
		LowPoly.part(self, LowPoly.bolt(Vector3(side * (SIGHT_WINDOW.x + 0.005), SIGHT_Y - SIGHT_WINDOW.y - 0.006, -0.075), Vector3(side, 0, 0), 0.0045, 0.003), steel)
	LowPoly.part(self, LowPoly.lathe(Vector3(SIGHT_WINDOW.x + 0.005, SIGHT_Y - SIGHT_WINDOW.y - 0.002, -0.1), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0.008), Vector2(0.009, 0.008), Vector2(0.01, 0.006), Vector2(0.01, 0)]), 12), steel)
	# Massa de ferro dobrada para não tapar a janela.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.1, -0.55), Vector3(0.01, 0.018, 0.02)), steel)
	# Tambor embaixo, com nervuras e a fita de balas subindo para a culatra.
	_drum = Node3D.new()
	add_child(_drum)
	LowPoly.part(_drum, LowPoly.lathe(Vector3(-0.047, -0.04, -0.2), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.03), Vector2(0.004, 0.032), Vector2(0.004, 0.058), Vector2(0, 0.062), Vector2(0.003, 0.07),
			Vector2(0.028, 0.07), Vector2(0.03, 0.0725), Vector2(0.038, 0.0725), Vector2(0.04, 0.07), Vector2(0.054, 0.07), Vector2(0.056, 0.0725), Vector2(0.064, 0.0725), Vector2(0.066, 0.07), Vector2(0.091, 0.07), Vector2(0.094, 0.062), Vector2(0.09, 0.058), Vector2(0.09, 0.032), Vector2(0.094, 0.03), Vector2(0.094, 0)]), 24), olive)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_drum, LowPoly.bolt(Vector3(side * 0.047, -0.04, -0.2), Vector3(side, 0, 0), 0.012, 0.005), steel)
		for k in 6:
			var a := TAU * k / 6.0
			LowPoly.part(_drum, LowPoly.bolt(Vector3(side * 0.0445, -0.04 + sin(a) * 0.066, -0.2 + cos(a) * 0.066), Vector3(side, 0, 0), 0.0045, 0.003), steel)
	for i in 7:
		var t := i / 6.0
		var at := Vector3(-0.052 + 0.012 * sin(t * PI), -0.005 + t * 0.075, -0.185 + 0.01 * t)
		WeaponParts.cartridge(_drum, at + Vector3(0, 0, 0.012), Vector3.FORWARD, brass, copper, 0.0052, 0.042)
		LowPoly.part(_drum, LowPoly.box(at + Vector3(0, 0, -0.002), Vector3(0.0125, 0.0115, 0.006)), dark)
	LowPoly.fuse(self, [], GunModel.INK)
	LowPoly.fuse(_drum, [], GunModel.INK)
	LowPoly.fuse(_bolt)
	_flash = MuzzleFlash.new()
	_flash.size = 0.24
	_flash.position = MUZZLE + Vector3(0, 0, -0.05)
	add_child(_flash)


func kick() -> void:
	if _flash != null:
		_flash.fire(0.045)
	_bolt_t = 0.06


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_bolt_t = maxf(0.0, _bolt_t - real)
	if _flash == null:
		return
	_bolt.position.z = 0.05 * maxf(_bolt_t / 0.06, pull)
	LowPoly.glow(_heat_mat, heat * heat)
	if reload >= 0.0:
		# O tambor cai e um novo sobe na mão direita (ADR-86).
		var down := ReloadAnim.drum_drop(reload)
		_drum.position = DRUM_PATH * down
		_drum.visible = down < 0.97
	else:
		_drum.position = Vector3.ZERO
		_drum.visible = true
