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
var _flash: MuzzleFlash
var _back_blast: MuzzleFlash
var _led: MeshInstance3D
var _led_mat: StandardMaterial3D
var _lens_mat: StandardMaterial3D
var _time := 0.0
var back_blast := true  ## jato de fogo atrás no disparo (desligado na mão do jogador)
var hand_loading := false  ## o foguete da recarga vem na mão de quem segura (jogador, ADR-72)


func _ready() -> void:
	var olive := LowPoly.material(Color(0.3, 0.34, 0.2), 0.1)
	var olive_dark := LowPoly.material(Color(0.18, 0.2, 0.12), 0.1)
	var olive_light := LowPoly.material(Color(0.4, 0.44, 0.27), 0.1)
	var stripe := LowPoly.material(Color(0.95, 0.75, 0.15))
	var steel := LowPoly.material(Color(0.42, 0.43, 0.48), 0.9)
	var rubber := LowPoly.material(Color(0.05, 0.05, 0.06))
	var bore := LowPoly.material(Color(0.01, 0.01, 0.01))
	var red := LowPoly.material(Color(0.85, 0.12, 0.08), 0.2)
	var label := LowPoly.material(Color(0.92, 0.9, 0.82))
	var side_xf := Transform3D(LowPoly.SIDE, Vector3.ZERO)
	var axis := Vector3(0, TUBE_Y, 0)
	# Cabo, gatilho com guarda e caixa do disparador, com cabo elétrico até a culatra.
	WeaponParts.grip(self, GRIP_CENTER, GunModel.GRIP_TILT, rubber, rubber, steel)
	WeaponParts.trigger(self, olive_dark, steel)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.05, -0.004), Vector2(0.056, 0.034), Vector2(-0.092, 0.034), Vector2(-0.112, 0.01), Vector2(-0.1, -0.008)]), 0.046, 0.005, side_xf), olive_dark)
	for side: float in [-1.0, 1.0]:
		for z: float in [0.036, -0.03, -0.086]:
			LowPoly.part(self, LowPoly.bolt(Vector3(side * 0.023, 0.014, z), Vector3(side, 0, 0), 0.006, 0.003), steel)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0.02, 0.02, 0.05), Vector3(0.05, 0.03, 0.09), Vector3(0.062, 0.05, 0.14), Vector3(0.078, 0.075, 0.16)]),
			PackedVector2Array([Vector2.ONE * 0.006, Vector2.ONE * 0.006, Vector2.ONE * 0.006, Vector2.ONE * 0.006]), 6), rubber)
	# Punho dianteiro, para a outra mão, com anéis.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, TUBE_Y - 0.058, -0.393), Vector3(0, -1.0, -0.2), PackedVector2Array([Vector2(0, 0.021), Vector2(0.008, 0.021), Vector2(0.01, 0.017), Vector2(0.026, 0.018), Vector2(0.028, 0.0205), Vector2(0.034, 0.0205),
			Vector2(0.036, 0.018), Vector2(0.052, 0.018), Vector2(0.054, 0.0205), Vector2(0.06, 0.0205), Vector2(0.062, 0.018), Vector2(0.078, 0.018), Vector2(0.08, 0.0205), Vector2(0.086, 0.0205), Vector2(0.088, 0.018), Vector2(0.1, 0.019), Vector2(0.105, 0.015), Vector2(0.105, 0)]), 16), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y - 0.068, -0.4), Vector3(0.05, 0.018, 0.075)), steel)
	# Tubo com cintas, luva perfurada no meio, boca reforçada e sino de escape, tudo torneado.
	LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, 0.42), Vector3.FORWARD, PackedVector2Array([Vector2(0, TUBE_R), Vector2(0.09, TUBE_R), Vector2(0.092, TUBE_R + 0.004), Vector2(0.112, TUBE_R + 0.004), Vector2(0.114, TUBE_R), Vector2(0.395, TUBE_R),
			Vector2(0.75, TUBE_R), Vector2(0.752, TUBE_R + 0.005), Vector2(0.78, TUBE_R + 0.005), Vector2(0.782, TUBE_R), Vector2(1.1, TUBE_R)]), 28), olive)
	LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, -0.01), Vector3.FORWARD, PackedVector2Array([Vector2(0, TUBE_R), Vector2(0.004, TUBE_R + 0.014), Vector2(0.022, TUBE_R + 0.014), Vector2(0.026, TUBE_R + 0.01), Vector2(0.274, TUBE_R + 0.01), Vector2(0.278, TUBE_R + 0.014),
			Vector2(0.296, TUBE_R + 0.014), Vector2(0.3, TUBE_R)]), 28), olive_light)
	for ring in 4:
		for k in 7:
			var a := -1.35 + k * 0.45
			var out := Vector3(sin(a), cos(a), 0.0)
			var at := axis + out * (TUBE_R + 0.0105) + Vector3(0, 0, -0.055 - ring * 0.055 - 0.026 * (k % 2))
			LowPoly.part(self, LowPoly.tube(PackedVector3Array([at, at + Vector3(0, 0, -0.03)]), PackedVector2Array([Vector2(0.0085, 0.0016), Vector2(0.0085, 0.0016)]), 6, 2.6, out), bore)
	LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, -0.63), Vector3.FORWARD, PackedVector2Array([Vector2(0, TUBE_R), Vector2(0.008, TUBE_R + 0.016), Vector2(0.03, TUBE_R + 0.016), Vector2(0.034, TUBE_R + 0.011), Vector2(0.05, TUBE_R + 0.011), Vector2(0.054, TUBE_R + 0.018),
			Vector2(0.1, TUBE_R + 0.021), Vector2(0.11, TUBE_R + 0.016), Vector2(0.11, TUBE_R - 0.004), Vector2(0.09, TUBE_R - 0.008)]), 28), olive_dark)
	LowPoly.part(self, LowPoly.lathe(MUZZLE + Vector3(0, 0, 0.018), Vector3.FORWARD, PackedVector2Array([Vector2(0, TUBE_R - 0.007), Vector2(0, 0)]), 20), bore)
	LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, 0.58), Vector3.FORWARD, PackedVector2Array([Vector2(0.03, TUBE_R + 0.02), Vector2(0, TUBE_R + 0.034), Vector2(0.004, TUBE_R + 0.041), Vector2(0.02, TUBE_R + 0.036), Vector2(0.06, TUBE_R + 0.022), Vector2(0.11, TUBE_R + 0.008), Vector2(0.14, TUBE_R + 0.004), Vector2(0.142, TUBE_R + 0.01), Vector2(0.17, TUBE_R + 0.01), Vector2(0.174, TUBE_R)]), 28), olive_dark)
	LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, 0.55), Vector3.BACK, PackedVector2Array([Vector2(0, TUBE_R + 0.02), Vector2(0, 0)]), 20), bore)
	for z: float in [-0.5, 0.24]:
		LowPoly.part(self, LowPoly.lathe(axis + Vector3(0, 0, z), Vector3.FORWARD, PackedVector2Array([Vector2(0, TUBE_R), Vector2(0.0005, TUBE_R + 0.002), Vector2(0.04, TUBE_R + 0.002), Vector2(0.0405, TUBE_R)]), 28), stripe)
	# Rebites nas emendas.
	for z: float in [-0.64, 0.42]:
		for k in 10:
			var a := k * TAU / 10.0
			var out := Vector3(sin(a), cos(a), 0.0)
			LowPoly.part(self, LowPoly.bolt(axis + out * (TUBE_R + (0.0155 if z < 0.0 else 0.0095)) + Vector3(0, 0, z), out, 0.0055, 0.003), steel)
	# Etiqueta de perigo no lado de dentro (o que se vê no ombro): moldura, faixa e triângulo.
	LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.001, TUBE_Y, 0.06), Vector3(0.004, 0.044, 0.13)), label)
	LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.0035, TUBE_Y + 0.012, 0.06), Vector3(0.002, 0.011, 0.122)), red)
	for k in 5:
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.112 - k * 0.022, -0.018), Vector2(0.102 - k * 0.022, -0.018), Vector2(0.094 - k * 0.022, 0.002), Vector2(0.104 - k * 0.022, 0.002)]), 0.002, 0.0004,
				Transform3D(LowPoly.SIDE, Vector3(TUBE_R + 0.0035, TUBE_Y, 0))), bore)
	# Argolas da bandoleira.
	for z: float in [-0.55, 0.3]:
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(-TUBE_R, TUBE_Y - 0.005, z), Vector3(-TUBE_R - 0.022, TUBE_Y - 0.012, z), Vector3(-TUBE_R - 0.022, TUBE_Y - 0.042, z), Vector3(-TUBE_R + 0.006, TUBE_Y - 0.045, z)]),
				PackedVector2Array([Vector2.ONE * 0.0035, Vector2.ONE * 0.0035, Vector2.ONE * 0.0035, Vector2.ONE * 0.0035]), 6), steel)
	# Apoio de ombro estofado.
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.18, TUBE_Y - 0.064), Vector2(0.2, TUBE_Y - 0.098), Vector2(0.25, TUBE_Y - 0.092), Vector2(0.32, TUBE_Y - 0.1), Vector2(0.37, TUBE_Y - 0.12), Vector2(0.38, TUBE_Y - 0.064)]), 0.06, 0.012, side_xf), rubber)
	# Luneta à direita do tubo: corpo torneado, torres de ajuste, suportes e lente vermelha para o olho.
	var scope := Vector3(TUBE_R + 0.04, TUBE_Y + 0.08, 0)
	for z: float in [-0.1, -0.2]:
		LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.02, TUBE_Y + 0.052, z), Vector3(0.022, 0.024, 0.018)), steel)
		LowPoly.part(self, LowPoly.lathe(scope + Vector3(0, 0, z + 0.008), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.02), Vector2(0, 0.024), Vector2(0.016, 0.024), Vector2(0.016, 0.02)]), 16), steel)
	LowPoly.part(self, LowPoly.lathe(scope + Vector3(0, 0, -0.036), Vector3.FORWARD, PackedVector2Array([Vector2(0.004, 0.018), Vector2(0, 0.02), Vector2(0.002, 0.0235), Vector2(0.03, 0.0235), Vector2(0.036, 0.0185), Vector2(0.17, 0.0185), Vector2(0.19, 0.026), Vector2(0.224, 0.027), Vector2(0.226, 0.023), Vector2(0.216, 0.021), Vector2(0.216, 0)]), 20), olive_dark)
	for dir: Vector3 in [Vector3.UP, Vector3.RIGHT]:
		LowPoly.part(self, LowPoly.lathe(scope + Vector3(0, 0, -0.145) + dir * 0.017, dir, PackedVector2Array([Vector2(0, 0.0095), Vector2(0.009, 0.0095), Vector2(0.01, 0.008), Vector2(0.01, 0)]), 12), steel)
	_lens_mat = LowPoly.material(Color(1.0, 0.2, 0.25), 0.0, 4.0)
	LowPoly.part(self, LowPoly.lathe(scope + Vector3(0, 0, -0.0385), Vector3.BACK, PackedVector2Array([Vector2(0, 0.0178), Vector2(0.0025, 0)]), 16), _lens_mat, "Lens")
	LowPoly.part(self, LowPoly.box(Vector3(0, TUBE_Y + TUBE_R + 0.022, -0.6), Vector3(0.006, 0.028, 0.008)), steel)
	# Painel com a luz de estado, atrás da luneta.
	LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.016, TUBE_Y - 0.01, 0.17), Vector3(0.03, 0.05, 0.075)), olive_dark)
	for at: Vector2 in [Vector2(0.142, 0.009), Vector2(0.198, 0.009), Vector2(0.142, -0.029), Vector2(0.198, -0.029)]:
		LowPoly.part(self, LowPoly.bolt(Vector3(TUBE_R + 0.031, TUBE_Y + at.y, at.x), Vector3.RIGHT, 0.0035, 0.002), steel)
	_led_mat = LowPoly.material(LED_GREEN, 0.0, 5.0)
	_led = LowPoly.part(self, LowPoly.box(Vector3(TUBE_R + 0.0315, TUBE_Y - 0.004, 0.17), Vector3(0.004, 0.014, 0.034)), _led_mat)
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
	LowPoly.fuse(self, [_led], GunModel.INK)
	LowPoly.fuse(_warhead, [], GunModel.INK)
	LowPoly.fuse(_loose, [], GunModel.INK)
	# Clarão em estrela na boca e jato de trás no disparo.
	_flash = MuzzleFlash.new()
	_flash.size = 0.6
	_flash.position = MUZZLE + Vector3(0, 0, -0.15)
	add_child(_flash)
	_back_blast = MuzzleFlash.new()
	_back_blast.size = 0.55
	_back_blast.position = Vector3(0, TUBE_Y, 0.75)
	_back_blast.rotation.y = PI
	add_child(_back_blast)


static func _rocket_nose(parent: Node3D, muzzle: Vector3, red: Material, steel: Material) -> void:
	_warhead_shape(parent, muzzle + Vector3(0, 0, 0.02), 1.0, red, steel)


## Ogiva a partir de `at`, para −Z: colar de aço, bojo vermelho com friso e a espoleta na ponta.
static func _warhead_shape(parent: Node3D, at: Vector3, s: float, red: Material, steel: Material) -> void:
	var r := TUBE_R - 0.012
	var fit := func(profile: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p: Array in profile:
			out.append(Vector2(p[0], p[1]) * s)
		return out
	LowPoly.part(parent, LowPoly.lathe(at, Vector3.FORWARD, fit.call([[0, r], [0.016, r], [0.018, r + 0.003], [0.03, r + 0.003], [0.032, r]]), 24), steel)
	LowPoly.part(parent, LowPoly.lathe(at, Vector3.FORWARD, fit.call([[0.032, r], [0.05, r + 0.007], [0.11, r + 0.008], [0.14, r * 0.94], [0.17, r * 0.72], [0.196, r * 0.44], [0.21, r * 0.26]]), 24), red)
	LowPoly.part(parent, LowPoly.lathe(at, Vector3.FORWARD, fit.call([[0.206, r * 0.3], [0.21, r * 0.34], [0.218, r * 0.34], [0.222, r * 0.2], [0.24, r * 0.17], [0.25, 0.0]]), 12), steel)
	for k in 6:
		var out := Vector3(cos(k * TAU / 6.0), sin(k * TAU / 6.0), 0.0)
		LowPoly.part(parent, LowPoly.bolt(at + (Vector3(0, 0, -0.024) + out * (r + 0.0025)) * s, out, 0.004 * s, 0.002 * s), steel)


## Foguete inteiro solto (ADR-72): origem na cauda, apontando para −Z; corpo olivia com faixa,
## aletas e o nariz vermelho. `s` = escala.
static func build_rocket(parent: Node3D, s: float = 1.0) -> void:
	var olive := LowPoly.material(Color(0.3, 0.34, 0.2), 0.1)
	var stripe := LowPoly.material(Color(0.95, 0.75, 0.15))
	var red := LowPoly.material(Color(0.85, 0.12, 0.08), 0.2)
	var steel := LowPoly.material(Color(0.42, 0.43, 0.48), 0.9)
	var r := (TUBE_R - 0.012) * s
	LowPoly.part(parent, LowPoly.lathe(Vector3.ZERO, Vector3.FORWARD, PackedVector2Array([Vector2(0.03 * s, r * 0.45), Vector2(0, r * 0.62), Vector2(0.004 * s, r * 0.72), Vector2(0.03 * s, r * 0.72), Vector2(0.04 * s, r), Vector2(0.2 * s, r),
			Vector2(0.203 * s, r * 0.95), Vector2(0.21 * s, r * 0.95), Vector2(0.213 * s, r), Vector2(0.43 * s, r)]), 24), olive)
	for z: float in [0.08, 0.36]:
		LowPoly.part(parent, LowPoly.lathe(Vector3(0, 0, -z * s), Vector3.FORWARD, PackedVector2Array([Vector2(0, r), Vector2(0.001, r * 1.03), Vector2(0.026 * s, r * 1.03), Vector2(0.027 * s, r)]), 24), stripe)
	var fin := PackedVector2Array([Vector2(0.0, r * 0.7), Vector2(-0.085 * s, r * 0.8), Vector2(-0.05 * s, r + 0.034 * s), Vector2(0.004 * s, r + 0.034 * s)])
	for k in 4:
		var b := Basis(Vector3.FORWARD, k * PI / 2.0 + PI / 4.0)
		LowPoly.part(parent, LowPoly.plate(fin, 0.005 * s, 0.001 * s, Transform3D(b * LowPoly.SIDE, Vector3.ZERO)), steel)
	_warhead_shape(parent, Vector3(0, 0, -0.43 * s), s, red, steel)
	LowPoly.fuse(parent, [], GunModel.INK)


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
	if _flash != null:
		_flash.fire(0.14, 1.2)
		if back_blast:
			_back_blast.fire(0.14, 1.3)
	set_loaded(false)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_time += real
