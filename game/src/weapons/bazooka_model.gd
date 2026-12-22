extends Node3D
## Bazuca lo-fi (ADR-55, detalhada no ADR-59): tubo verde-oliva com faixas amarelas, luva
## perfurada de proteção, boca reforçada com o nariz vermelho do foguete quando carregada, sino
## de escape atrás, apoio de ombro, cabo de pistola (a mesma pega da pistola), punho dianteiro,
## luneta com lente vermelha acesa, painel com luz de estado, rebites, argolas e etiqueta de perigo.
## Origem = mão (empunhadura); aponta para −Z.
## - `kick()`: disparo (clarão em estrela na boca, o foguete some).
## - `set_state(loaded, reload, reserve)`: luz verde (pronta), vermelha piscando (recarregando),
##   apagada (sem foguete); na recarga um foguete novo sobe e entra pela boca.

const GunModel := preload("res://src/weapons/gun_model.gd")
const GRIP_CENTER := GunModel.GRIP_CENTER
const TUBE_Y := 0.1  ## altura do eixo do tubo acima da mão
const MUZZLE := Vector3(0.0, TUBE_Y, -0.74)
const TUBE_R := 0.07
const LOAD_START := 0.35  ## fração da recarga em que o foguete novo aparece
const LOAD_END := 0.8  ## fração em que ele termina de entrar
const LED_GREEN := Color(0.3, 1.0, 0.4)
const LED_RED := Color(1.0, 0.2, 0.15)
## Ocular da luneta (lente virada para o olho), antes da escala: mirando, fica na frente do olho (ADR-72).
const SCOPE_EYE := Vector3(TUBE_R + 0.04, TUBE_Y + 0.08, -0.04)

var _warhead: Node3D
var _loose: Node3D  ## foguete novo na mão durante a recarga
var _flash: Node3D
var _back_blast: MeshInstance3D
var _led: MeshInstance3D
var _led_mat: StandardMaterial3D
var _lens_mat: StandardMaterial3D
var _flash_t := 0.0
var _time := 0.0
var back_blast := true  ## jato de fogo atrás no disparo (desligado na mão do jogador)
var hand_loading := false  ## o foguete da recarga vem na mão de quem segura (jogador, ADR-72)


func _ready() -> void:
	var olive := LowPoly.material(Color(0.3, 0.34, 0.2), 0.1)
	var olive_dark := LowPoly.material(Color(0.18, 0.2, 0.12), 0.1)
	var olive_light := LowPoly.material(Color(0.4, 0.44, 0.27), 0.1)
	var stripe := LowPoly.material(Color(0.95, 0.75, 0.15), 0.0, 0.6)
	var steel := LowPoly.material(Color(0.32, 0.33, 0.37), 0.9)
	var rubber := LowPoly.material(Color(0.05, 0.05, 0.06))
	var bore := LowPoly.material(Color(0.01, 0.01, 0.01))
	var red := LowPoly.material(Color(0.9, 0.15, 0.1), 0.2, 0.8)
	var label := LowPoly.material(Color(0.92, 0.9, 0.82))
	var grip_basis := Basis(Vector3.RIGHT, GunModel.GRIP_TILT)
	# Cabo, gatilho com guarda e caixa do disparador.
	LowPoly.part(self, LowPoly.box(GRIP_CENTER, Vector3(0.036, 0.12, 0.05), grip_basis), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.02, -0.02), Vector3(0.05, 0.06, 0.13)), olive_dark)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.018, -0.052), Vector3(0.008, 0.028, 0.008), Basis(Vector3.RIGHT, 0.3)), steel)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.04, -0.06), Vector3(0.012, 0.006, 0.06)), steel)
	# Punho dianteiro, para a outra mão.
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y - 0.11, -0.4), Vector3(0.034, 0.11, 0.04), Basis(Vector3.RIGHT, -0.2)), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y - 0.06, -0.4), Vector3(0.05, 0.02, 0.07)), steel)
	# Tubo, luva perfurada no meio, boca reforçada e sino de escape.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, 0.42), Vector3(0, TUBE_Y, -0.7), TUBE_R, TUBE_R, 10), olive)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, -0.02), Vector3(0, TUBE_Y, -0.3), TUBE_R + 0.012, TUBE_R + 0.012, 10), olive_light)
	for ring in 3:
		for k in 5:
			var a := -0.9 + k * 0.45
			var z := -0.07 - ring * 0.09
			var at := Vector3(sin(a) * (TUBE_R + 0.013), TUBE_Y + cos(a) * (TUBE_R + 0.013), z)
			LowPoly.part(self, LowPoly.box(at, Vector3(0.016, 0.016, 0.03), Basis(Vector3.FORWARD, -a)), bore)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, -0.64), MUZZLE, TUBE_R + 0.016, TUBE_R + 0.02, 10), olive_dark)
	LowPoly.part(self, LowPoly.frustum(MUZZLE, MUZZLE + Vector3(0, 0, -0.003), TUBE_R - 0.008, TUBE_R - 0.008, 10), bore)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, 0.42), Vector3(0, TUBE_Y, 0.58), TUBE_R, TUBE_R + 0.04, 10), olive_dark)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, 0.577), Vector3(0, TUBE_Y, 0.58), TUBE_R + 0.025, TUBE_R + 0.025, 10), bore)
	for z: float in [-0.5, 0.24]:
		LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, z), Vector3(0, TUBE_Y, z - 0.04), TUBE_R + 0.003, TUBE_R + 0.003, 10), stripe)
	# Rebites nas emendas.
	for z: float in [-0.62, 0.4]:
		for k in 6:
			var a := k * TAU / 6.0
			LowPoly.part(self, LowPoly.box(Vector3(sin(a) * (TUBE_R + 0.004), TUBE_Y + cos(a) * (TUBE_R + 0.004), z),
					Vector3(0.008, 0.008, 0.008)), steel)
	# Etiqueta de perigo no lado de dentro (o que se vê no ombro).
	LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.002, TUBE_Y, 0.08), Vector3(0.003, 0.05, 0.12)), label)
	LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.004, TUBE_Y, 0.08), Vector3(0.003, 0.014, 0.12)), red)
	# Argolas da bandoleira.
	for z: float in [-0.55, 0.3]:
		LowPoly.part(self, LowPoly.box(Vector3(-TUBE_R - 0.012, TUBE_Y - 0.02, z), Vector3(0.008, 0.03, 0.03)), steel)
	# Apoio de ombro.
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y - 0.08, 0.28), Vector3(0.05, 0.05, 0.16)), rubber)
	# Luneta à direita do tubo, com lente vermelha acesa virada para o olho.
	LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.02, TUBE_Y + 0.05, -0.16), Vector3(0.02, 0.02, 0.05)), steel)
	LowPoly.part(self, LowPoly.frustum(Vector3(TUBE_R + 0.04, TUBE_Y + 0.08, -0.04), Vector3(TUBE_R + 0.04, TUBE_Y + 0.08, -0.26), 0.022, 0.026, 8), olive_dark)
	_lens_mat = LowPoly.material(Color(1.0, 0.2, 0.25), 0.0, 4.0)
	LowPoly.part(self, LowPoly.frustum(Vector3(TUBE_R + 0.04, TUBE_Y + 0.08, -0.039), Vector3(TUBE_R + 0.04, TUBE_Y + 0.08, -0.036), 0.017, 0.017, 8), _lens_mat)
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y + TUBE_R + 0.015, -0.6), Vector3(0.008, 0.03, 0.008)), steel)
	# Painel com a luz de estado, atrás da luneta.
	LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.018, TUBE_Y - 0.01, 0.16), Vector3(0.03, 0.045, 0.07)), olive_dark)
	_led_mat = LowPoly.material(LED_GREEN, 0.0, 5.0)
	_led = LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.034, TUBE_Y, 0.16), Vector3(0.004, 0.016, 0.03)), _led_mat)
	# Foguete na boca: nariz vermelho com ponta de aço.
	_warhead = Node3D.new()
	add_child(_warhead)
	_rocket_nose(_warhead, MUZZLE, red, steel)
	# Foguete novo da recarga: o corpo inteiro com faixa, para ver entrando.
	_loose = Node3D.new()
	add_child(_loose)
	LowPoly.part(_loose, LowPoly.frustum(Vector3(0, TUBE_Y, -0.64), MUZZLE + Vector3(0, 0, 0.02), TUBE_R - 0.012, TUBE_R - 0.012, 8), olive)
	LowPoly.part(_loose, LowPoly.frustum(Vector3(0, TUBE_Y, -0.66), Vector3(0, TUBE_Y, -0.69), TUBE_R - 0.01, TUBE_R - 0.01, 8), stripe)
	_rocket_nose(_loose, MUZZLE, red, steel)
	_loose.visible = false
	# Clarão em estrela na boca (três lâminas cruzadas) e jato de trás no disparo.
	_flash = Node3D.new()
	_flash.position = MUZZLE + Vector3(0, 0, -0.1)
	add_child(_flash)
	var hot := LowPoly.material(Color(1.0, 0.85, 0.45), 0.0, 8.0)
	for k in 3:
		var b := Basis(Vector3.FORWARD, k * PI / 3.0)
		LowPoly.part(_flash, LowPoly.box(Vector3.ZERO, Vector3(0.6, 0.06, 0.04), b), hot)
	LowPoly.part(_flash, LowPoly.frustum(Vector3(0, 0, 0.05), Vector3(0, 0, -0.5), 0.12, 0.0, 6), hot)
	_flash.visible = false
	_back_blast = LowPoly.part(self, LowPoly.frustum(Vector3(0, TUBE_Y, 0.58), Vector3(0, TUBE_Y, 1.3), 0.08, 0.32, 6), LowPoly.material(Color(1.0, 0.85, 0.6), 0.0, 4.0))
	_back_blast.visible = false


static func _rocket_nose(parent: Node3D, muzzle: Vector3, red: Material, steel: Material) -> void:
	LowPoly.part(parent, LowPoly.frustum(muzzle + Vector3(0, 0, 0.02), muzzle + Vector3(0, 0, -0.1), TUBE_R - 0.012, TUBE_R - 0.004, 8), red)
	LowPoly.part(parent, LowPoly.frustum(muzzle + Vector3(0, 0, -0.1), muzzle + Vector3(0, 0, -0.2), TUBE_R - 0.004, 0.01, 8), red)
	LowPoly.part(parent, LowPoly.frustum(muzzle + Vector3(0, 0, -0.2), muzzle + Vector3(0, 0, -0.23), 0.012, 0.004, 6), steel)


## Foguete inteiro solto (ADR-72): origem na cauda, apontando para −Z; corpo olivia com faixa,
## aletas e o nariz vermelho. `s` = escala.
static func build_rocket(parent: Node3D, s: float = 1.0) -> void:
	var olive := LowPoly.material(Color(0.3, 0.34, 0.2), 0.1)
	var stripe := LowPoly.material(Color(0.95, 0.75, 0.15), 0.0, 0.6)
	var red := LowPoly.material(Color(0.9, 0.15, 0.1), 0.2, 0.8)
	var steel := LowPoly.material(Color(0.32, 0.33, 0.37), 0.9)
	var r := (TUBE_R - 0.012) * s
	LowPoly.part(parent, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0, -0.45 * s), r, r, 8), olive)
	LowPoly.part(parent, LowPoly.frustum(Vector3(0, 0, -0.08 * s), Vector3(0, 0, -0.11 * s), r * 1.05, r * 1.05, 8), stripe)
	for k in 4:
		LowPoly.part(parent, LowPoly.box(Vector3(0, 0, -0.04 * s), Vector3(0.11 * s, 0.006 * s, 0.07 * s), Basis(Vector3.FORWARD, k * PI / 4.0)), steel)
	LowPoly.part(parent, LowPoly.frustum(Vector3(0, 0, -0.43 * s), Vector3(0, 0, -0.55 * s), r, (TUBE_R - 0.004) * s, 8), red)
	LowPoly.part(parent, LowPoly.frustum(Vector3(0, 0, -0.55 * s), Vector3(0, 0, -0.65 * s), (TUBE_R - 0.004) * s, 0.01 * s, 8), red)
	LowPoly.part(parent, LowPoly.frustum(Vector3(0, 0, -0.65 * s), Vector3(0, 0, -0.68 * s), 0.012 * s, 0.004 * s, 6), steel)


## Onde a mão direita fecha no foguete solto (no espaço dele): perto do nariz, dorso para cima.
static func rocket_grip(s: float = 1.0) -> Transform3D:
	var RiderArms := load("res://src/characters/rider_arms_model.gd")
	return RiderArms.grip_frame(Vector3(0, 0, -0.38 * s), Vector3.FORWARD, Vector3(0.6, 1.0, 0.0), (TUBE_R - 0.012) * s)


func set_loaded(on: bool) -> void:
	if _warhead != null:
		_warhead.visible = on


## Estado para o desenho: carregada, progresso da recarga (0 a 1) e foguetes de reserva.
func set_state(loaded: bool, reload: float, reserve: int) -> void:
	if _warhead == null:
		return
	var inserting := not loaded and reload >= LOAD_START and reload < LOAD_END
	set_loaded(loaded or reload >= LOAD_END)
	_loose.visible = inserting and not hand_loading
	if inserting:
		# Sobe de baixo e da frente, encosta na boca e desliza para dentro.
		var k := (reload - LOAD_START) / (LOAD_END - LOAD_START)
		var approach := smoothstep(0.0, 0.5, k)
		var slide := smoothstep(0.5, 1.0, k)
		_loose.position = Vector3(0.0, -0.22 * (1.0 - approach), -0.35 * (1.0 - approach) + 0.6 * slide)
		_loose.rotation = Vector3(0.6 * (1.0 - approach), 0.0, 0.0)
	var color := LED_GREEN
	var glow := 5.0
	if not (loaded or reload >= LOAD_END):
		var blink := fmod(_time * 4.0, 1.0) < 0.5
		color = LED_RED if reserve > 0 or reload > 0.0 else Color(0.25, 0.05, 0.05)
		glow = 5.0 if blink or reserve <= 0 else 0.6
	_led_mat.albedo_color = color
	_led_mat.emission = color
	_led_mat.emission_energy_multiplier = glow
	_lens_mat.emission_energy_multiplier = 4.0 if loaded else 1.2


func kick() -> void:
	_flash_t = 0.14
	set_loaded(false)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_time += real
	_flash_t = maxf(0.0, _flash_t - real)
	if _flash != null:
		_flash.visible = _flash_t > 0.0
		if _flash.visible:
			var k := _flash_t / 0.14
			_flash.scale = Vector3.ONE * (0.6 + 1.2 * (1.0 - k))
			_flash.rotation.z = _time * 20.0
		_back_blast.visible = _flash_t > 0.0 and back_blast
