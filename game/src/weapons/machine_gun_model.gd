extends Node3D
## Metralhadora lo-fi (ADR-72): caixa da culatra de aço escuro, cano longo dentro de uma luva
## perfurada, freio de boca, alça de transporte com uma mira holográfica em cima, coronha curta, punho com a
## mesma pega da pistola e um carregador-tambor embaixo, com a faixa de munição aparecendo.
## Origem = mão (empunhadura); aponta para −Z.
## - `kick()`: um tiro (o ferrolho corre, clarão em estrela girando na boca).
## - `heat` (0 a 1): o cano fica em brasa com a rajada.
## - `reload` (0 a 1, ou negativo fora da recarga): o tambor desce, some e volta cheio.

const GunModel := preload("res://src/weapons/gun_model.gd")
const GRIP_CENTER := GunModel.GRIP_CENTER
const MUZZLE := Vector3(0.0, 0.05, -0.78)
const EJECT := Vector3(0.05, 0.06, -0.12)  ## janela de ejeção, à direita
const SIGHT_Y := 0.172  ## altura da linha de mira acima da origem (centro da janela)
const SIGHT_WINDOW := Vector2(0.03, 0.024)  ## m: meia largura e meia altura da janela da mira

var heat := 0.0
var reload := -1.0
var _bolt: Node3D
var _flash: Node3D
var _drum: Node3D
var _heat_mat: StandardMaterial3D
var _flash_t := 0.0
var _bolt_t := 0.0
var _spin := 0.0


func _ready() -> void:
	var steel := LowPoly.material(Color(0.3, 0.31, 0.35), 0.9)
	var dark := LowPoly.material(Color(0.12, 0.12, 0.14), 0.5)
	var poly := LowPoly.material(Color(0.08, 0.08, 0.09), 0.1)
	var rubber := LowPoly.material(Color(0.04, 0.04, 0.05))
	var bore := LowPoly.material(Color(0.01, 0.01, 0.01))
	var brass := LowPoly.material(Color(0.85, 0.62, 0.22), 0.8)
	var olive := LowPoly.material(Color(0.24, 0.27, 0.17), 0.1)
	var dot := LowPoly.material(Color(1.0, 0.85, 0.35), 0.0, 3.0)
	var grip_basis := Basis(Vector3.RIGHT, GunModel.GRIP_TILT)
	# Punho, gatilho e guarda.
	LowPoly.part(self, LowPoly.box(GRIP_CENTER, Vector3(0.036, 0.12, 0.05), grip_basis), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.04, -0.07), Vector3(0.012, 0.006, 0.07)), poly)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.018, -0.052), Vector3(0.008, 0.028, 0.008), Basis(Vector3.RIGHT, 0.3)), steel)
	# Caixa da culatra, tampa com nervuras e a janela de ejeção à direita.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.05, -0.1), Vector3(0.07, 0.08, 0.36)), dark)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.094, -0.1), Vector3(0.06, 0.01, 0.34)), steel)
	for i in 6:
		LowPoly.part(self, LowPoly.box(Vector3(0, 0.1, 0.03 - i * 0.05), Vector3(0.062, 0.006, 0.012)), dark)
	LowPoly.part(self, LowPoly.box(Vector3(0.036, 0.06, -0.12), Vector3(0.003, 0.03, 0.08)), bore)
	_bolt = Node3D.new()
	add_child(_bolt)
	LowPoly.part(_bolt, LowPoly.box(Vector3(0.038, 0.06, -0.12), Vector3(0.006, 0.022, 0.06)), steel)
	LowPoly.part(_bolt, LowPoly.box(Vector3(0.05, 0.07, -0.05), Vector3(0.025, 0.012, 0.012)), steel)  # alavanca de armar
	# Coronha curta até o ombro.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.04, 0.16), Vector3(0.05, 0.07, 0.18)), poly)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.02, 0.26), Vector3(0.052, 0.11, 0.03)), rubber)
	# Cano: luva perfurada, cano exposto e freio de boca com fendas.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.05, -0.28), Vector3(0, 0.05, -0.62), 0.042, 0.042, 8), olive)
	for ring in 4:
		for k in 4:
			var a := -0.9 + k * 0.6
			var at := Vector3(sin(a) * 0.043, 0.05 + cos(a) * 0.043, -0.33 - ring * 0.075)
			LowPoly.part(self, LowPoly.box(at, Vector3(0.014, 0.014, 0.03), Basis(Vector3.FORWARD, -a)), bore)
	_heat_mat = LowPoly.material(Color(0.25, 0.25, 0.28), 0.8, 0.0)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.05, -0.62), Vector3(0, 0.05, -0.72), 0.018, 0.018, 8), _heat_mat)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0.05, -0.72), MUZZLE, 0.03, 0.03, 8), steel)
	for z: float in [-0.74, -0.765]:
		LowPoly.part(self, LowPoly.box(Vector3(0, 0.05, z), Vector3(0.064, 0.012, 0.008)), bore)
	LowPoly.part(self, LowPoly.frustum(MUZZLE, MUZZLE + Vector3(0, 0, -0.003), 0.012, 0.012, 8), bore)
	# Bipé dobrado embaixo do cano.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.02, 0.0, -0.5), Vector3(0.008, 0.008, 0.2)), steel)
	# Alça de transporte com mira: alça atrás, massa na frente, pontos luminosos.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.13, -0.1), Vector3(0.016, 0.012, 0.22)), steel)
	for z: float in [0.0, -0.2]:
		LowPoly.part(self, LowPoly.box(Vector3(0, 0.115, z), Vector3(0.014, 0.03, 0.014)), steel)
	# Mira holográfica (ADR-80): janela aberta em cima da alça; o ponto e o anel são da HUD.
	LowPoly.part(self, LowPoly.box(Vector3(0, SIGHT_Y - SIGHT_WINDOW.y - 0.006, -0.09), Vector3(SIGHT_WINDOW.x * 2.0 + 0.012, 0.012, 0.06)), poly)
	LowPoly.part(self, LowPoly.box(Vector3(0, SIGHT_Y + SIGHT_WINDOW.y + 0.002, -0.1), Vector3(SIGHT_WINDOW.x * 2.0 + 0.012, 0.004, 0.022)), dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * (SIGHT_WINDOW.x + 0.003), SIGHT_Y, -0.1), Vector3(0.006, SIGHT_WINDOW.y * 2.0, 0.022)), dark)
		LowPoly.part(self, LowPoly.box(Vector3(side * (SIGHT_WINDOW.x + 0.003), SIGHT_Y - SIGHT_WINDOW.y - 0.004, -0.0585), Vector3(0.005, 0.004, 0.002)), dot)
	LowPoly.part(self, LowPoly.box(Vector3(SIGHT_WINDOW.x + 0.01, SIGHT_Y - SIGHT_WINDOW.y, -0.09), Vector3(0.01, 0.012, 0.02)), steel)
	# Massa de ferro dobrada para não tapar a janela.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.1, -0.55), Vector3(0.01, 0.02, 0.02)), steel)
	# Tambor embaixo, com a faixa de balas entrando pela lateral.
	_drum = Node3D.new()
	add_child(_drum)
	LowPoly.part(_drum, LowPoly.frustum(Vector3(-0.045, -0.04, -0.2), Vector3(0.045, -0.04, -0.2), 0.07, 0.07, 10), olive)
	LowPoly.part(_drum, LowPoly.frustum(Vector3(-0.047, -0.04, -0.2), Vector3(-0.046, -0.04, -0.2), 0.05, 0.05, 10), steel)
	for i in 5:
		LowPoly.part(_drum, LowPoly.box(Vector3(0.0, 0.02 + i * 0.004, -0.15 + i * 0.012), Vector3(0.012, 0.01, 0.022)), brass)
	# Clarão: estrela girando e cone.
	_flash = Node3D.new()
	_flash.position = MUZZLE + Vector3(0, 0, -0.06)
	add_child(_flash)
	var hot := LowPoly.material(Color(1.0, 0.85, 0.45), 0.0, 8.0)
	for k in 4:
		LowPoly.part(_flash, LowPoly.box(Vector3.ZERO, Vector3(0.26, 0.03, 0.02), Basis(Vector3.FORWARD, k * PI / 4.0)), hot)
	LowPoly.part(_flash, LowPoly.frustum(Vector3(0, 0, 0.03), Vector3(0, 0, -0.3), 0.07, 0.0, 6), hot)
	_flash.visible = false


func kick() -> void:
	_flash_t = 0.045
	_bolt_t = 0.06
	_spin += 0.9


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_flash_t = maxf(0.0, _flash_t - real)
	_bolt_t = maxf(0.0, _bolt_t - real)
	if _flash == null:
		return
	_flash.visible = _flash_t > 0.0
	_flash.rotation.z = _spin
	_flash.scale = Vector3.ONE * (0.7 + 0.6 * fposmod(_spin * 3.1, 1.0))
	_bolt.position.z = 0.05 * _bolt_t / 0.06
	_heat_mat.emission_enabled = heat > 0.05
	_heat_mat.emission = Color(1.0, 0.35, 0.1)
	_heat_mat.emission_energy_multiplier = heat * heat * 3.0
	_heat_mat.albedo_color = Color(0.25, 0.25, 0.28).lerp(Color(0.8, 0.3, 0.12), heat * heat)
	if reload >= 0.0:
		# O tambor cai e um novo sobe: some entre 30% e 55% da recarga.
		var down := smoothstep(0.05, 0.3, reload) * (1.0 - smoothstep(0.55, 0.85, reload))
		_drum.position = Vector3(0.0, -0.35 * down, 0.05 * down)
		_drum.visible = down < 0.95
	else:
		_drum.position = Vector3.ZERO
		_drum.visible = true
