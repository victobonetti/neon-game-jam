extends Node3D
## Frente da moto vista pelo piloto (ADR-24): tanque, carenagem, para-brisa, painel, guidão
## e retrovisores. Paleta da Ren (Legado/ren.webp): vermelho, faixas brancas, vidro roxo.
## Coordenadas da moto: origem no chão, −Z à frente, +X à direita.

const LIVERY := preload("res://src/vehicle/livery/top_lion.png")
const INK := Color(0.02, 0.015, 0.03)
const RED := Color(0.72, 0.06, 0.09)
const RED_DARK := Color(0.42, 0.04, 0.07)
const STRIPE := Color(0.91, 0.86, 0.76)
const RUBBER := Color(0.07, 0.07, 0.09)
const STEEL := Color(0.62, 0.64, 0.7)
const STEEL_DARK := Color(0.3, 0.31, 0.36)
const GLASS := Color(0.42, 0.3, 0.62, 0.38)
const AMBER := Color(1.0, 0.66, 0.24)
const CYAN := Color(0.3, 0.95, 0.9)
const GOLD := Color(0.86, 0.68, 0.28)
const METER_WIDTH := 0.21
const ENERGY_GOLD := Color(1.0, 0.85, 0.3)

var _face: Node3D
var _rider_meter: Node3D
var _bike_meter: Node3D
var _energy_meter: Node3D  ## câmera lenta (ADR-29); só na justa
var _energy := -1.0
var _led_left: MeshInstance3D
var _led_right: MeshInstance3D
var _led_mat: StandardMaterial3D
var _rider_ratio := 1.0
var _bike_ratio := 1.0
var _leds := Vector2.ZERO  ## (esquerda, direita) ligados
var _time := 0.0
var _glass: ShaderMaterial
var _burner := 0.0
var _steer: Node3D  ## mesa, guidão, garfo e cabos: viram com a direção (ADR-112)
var _needles: Array[Node3D] = []  ## velocidade e giro


## Vidro dos retrovisores (ADR-72): escuro; com o pós-combustor aceso, mostra o fogo que vai
## para trás, tremulando de baixo para cima.
func _mirror_glass() -> ShaderMaterial:
	if _glass == null:
		var sh := ShaderCache.from_code("""shader_type spatial;
render_mode unshaded;
uniform float burn = 0.0;
void fragment() {
	vec3 dark = vec3(0.05, 0.05, 0.07) + vec3(0.06, 0.05, 0.1) * (1.0 - UV.y);
	float n = sin(UV.x * 23.0 + TIME * 19.0) * 0.5 + sin(UV.x * 41.0 - TIME * 27.0) * 0.3;
	float flame = smoothstep(0.15, 0.85, 1.0 - abs(UV.y - 0.62 + n * 0.12) * 2.2);
	vec3 fire = mix(vec3(1.0, 0.3, 0.05), vec3(1.0, 0.85, 0.4), flame * flame);
	ALBEDO = mix(dark, fire * (0.6 + flame), burn * (0.35 + 0.65 * flame));
}
""")
		_glass = ShaderMaterial.new()
		_glass.shader = sh
	return _glass


## 0 a 1: pós-combustor aceso (os retrovisores acendem e apagam suave).
func set_afterburner(amount: float, dt: float) -> void:
	_burner = move_toward(_burner, amount, dt * 6.0)
	if _glass != null:
		_glass.set_shader_parameter("burn", _burner)


func _ready() -> void:
	var red := LowPoly.material(RED)
	var red_dark := LowPoly.material(RED_DARK)
	var stripe := LowPoly.material(STRIPE)
	var rubber := LowPoly.material(RUBBER, 0.0, 0.0, LowPoly.Finish.RUBBER)
	var steel := LowPoly.material(STEEL, 0.9)
	var steel_dark := LowPoly.material(STEEL_DARK, 0.6)
	var gold := LowPoly.material(GOLD, 0.8)
	_steer = Node3D.new()
	add_child(_steer)
	_tank(red, rubber, steel, gold)
	_fairing(red, red_dark, stripe, rubber, steel)
	_cockpit(steel, steel_dark, rubber, gold)
	_bars(rubber, steel, steel_dark, gold)
	_mirrors(red, rubber, steel_dark)
	LowPoly.fuse(_steer, [], INK)
	LowPoly.fuse(self, [], INK, {"livery": 2, "livery_tex": LIVERY, "emblem": GOLD, "team": RED, "pale": STRIPE})


## Tanque com o leão da Ren e as faixas brancas pintados (ADR-85), tampa aparafusada, joelheiras.
func _tank(red: Material, rubber: Material, steel: Material, gold: Material) -> void:
	LowPoly.painted(LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.86, 0.18), Vector3(0, 0.94, 0.02), Vector3(0, 0.97, -0.24),
			Vector3(0, 0.96, -0.48), Vector3(0, 0.93, -0.62)]), PackedVector2Array([Vector2(0.15, 0.06), Vector2(0.2, 0.1), Vector2(0.22, 0.11),
			Vector2(0.19, 0.1), Vector2(0.14, 0.08)]), 16, 2.6), red, "Tank"))
	var cap := Vector3(0, 1.066, -0.36)
	LowPoly.part(self, LowPoly.lathe(cap, Vector3.UP, PackedVector2Array([Vector2(0, 0.054), Vector2(0.007, 0.054), Vector2(0.01, 0.05), Vector2(0.01, 0.042), Vector2(0.006, 0.041), Vector2(0.006, 0.037), Vector2(0.016, 0.035), Vector2(0.018, 0.031), Vector2(0.018, 0)]), 28), steel)
	LowPoly.part(self, LowPoly.box(cap + Vector3(0.0, 0.019, 0.012), Vector3(0.018, 0.004, 0.03)), rubber)  # fechadura
	for k in 8:
		var a := TAU * k / 8.0
		LowPoly.part(self, LowPoly.bolt(cap + Vector3(cos(a) * 0.0465, 0.009, sin(a) * 0.0465), Vector3.UP, 0.0038, 0.003), gold)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.06, 0.9), Vector2(-0.06, 0.98), Vector2(-0.3, 0.99), Vector2(-0.36, 0.92), Vector2(-0.2, 0.86), Vector2(0.03, 0.85)]), 0.018, 0.006,
				Transform3D(LowPoly.SIDE, Vector3(side * 0.219, 0, 0))), rubber)


func _fairing(red: Material, red_dark: Material, stripe: Material, rubber: Material, steel: Material) -> void:
	LowPoly.painted(LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.92, -0.64), Vector3(0, 0.93, -0.84), Vector3(0, 0.88, -1.04),
			Vector3(0, 0.8, -1.16)]), PackedVector2Array([Vector2(0.27, 0.12), Vector2(0.31, 0.14), Vector2(0.25, 0.12), Vector2(0.12, 0.07)]), 16, 2.6), red, "Fairing"))
	# Entradas de ar com aletas, borda do painel e os parafusos que prendem o para-brisa.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(-0.99, 0.9), Vector2(-0.94, 0.945), Vector2(-0.76, 0.95), Vector2(-0.72, 0.9), Vector2(-0.78, 0.87), Vector2(-0.95, 0.87)]), 0.03, 0.008,
				Transform3D(LowPoly.SIDE, Vector3(side * 0.302, 0, 0))), red_dark)
		for k in 4:
			LowPoly.part(self, LowPoly.box(Vector3(side * 0.32, 0.91, -0.78 - k * 0.045), Vector3(0.008, 0.05, 0.01), Basis(Vector3.RIGHT, 0.5)), rubber)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.235, 1.03, -0.65), Vector3(side * 0.262, 1.034, -0.78), Vector3(side * 0.25, 1.02, -0.9)]),
				PackedVector2Array([Vector2(0.012, 0.007), Vector2(0.014, 0.008), Vector2(0.01, 0.006)]), 6, 2.4), stripe)
	var bottom := Vector3(0, 1.055, -0.74)
	var top := Vector3(0, 1.17, -0.98)
	LowPoly.part(self, LowPoly.curved_panel(bottom, top, 0.25, 0.17, 0.07, 8), LowPoly.material(GLASS), "Windscreen")
	# Borracha em volta do vidro e os parafusos que o prendem.
	var edge := PackedVector3Array()
	for i in 9:
		var u := i / 8.0 * 2.0 - 1.0
		edge.append(top + Vector3(u * 0.17, 0, -0.07 * (1.0 - u * u)))
	var thin := PackedVector2Array()
	thin.resize(9)
	thin.fill(Vector2.ONE * 0.0042)
	LowPoly.part(self, LowPoly.tube(edge, thin, 6), rubber)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([bottom + Vector3(side * 0.25, 0, 0), top + Vector3(side * 0.17, 0, 0)]), PackedVector2Array([Vector2.ONE * 0.0045, Vector2.ONE * 0.0045]), 6), rubber)
		for t: float in [0.12, 0.5, 0.85]:
			var at := (bottom + Vector3(side * 0.245, 0, 0)).lerp(top + Vector3(side * 0.165, 0, 0), t)
			LowPoly.part(self, LowPoly.bolt(at + Vector3(0, 0.002, 0.004), Vector3(0, 0.45, 0.9), 0.0065, 0.004), steel)


func _cockpit(steel: Material, steel_dark: Material, rubber: Material, gold: Material) -> void:
	# Painel inclinado para o piloto: caixa com moldura parafusada, viseira e, dos lados, um
	# conta-giros e um termômetro de ponteiro.
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	var center := Vector3(0, 1.06, -0.72)
	LowPoly.part(self, LowPoly.box(center, Vector3(0.262, 0.092, 0.05), tilt), rubber, "Dash")
	for y: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(center + tilt * Vector3(0, y * 0.046, 0.024), Vector3(0.276, 0.009, 0.014), tilt), steel_dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(center + tilt * Vector3(side * 0.1345, 0, 0.024), Vector3(0.009, 0.1, 0.014), tilt), steel_dark)
		for y: float in [-1.0, 1.0]:
			LowPoly.part(self, LowPoly.bolt(center + tilt * Vector3(side * 0.1335, y * 0.0455, 0.031), tilt.z, 0.0042, 0.003), gold)
		_gauge(center + tilt * Vector3(side * 0.182, -0.004, 0.0), tilt, 0.034, steel, rubber)
	LowPoly.part(self, LowPoly.box(center + tilt * Vector3(0, 0.056, 0.03), Vector3(0.29, 0.006, 0.05), tilt * Basis(Vector3.RIGHT, 0.25)), rubber)
	# Face do painel (ADR-27): barra âmbar = piloto, barra ciano = moto; LEDs vermelhos nas
	# bordas acendem quando o rival está fora da visão daquele lado. Sem texto.
	_face = Node3D.new()
	_face.name = "DashFace"
	_face.position = center + tilt * Vector3(0, 0, 0.026)
	_face.basis = tilt
	add_child(_face)
	_rider_meter = _meter(AMBER, 0.024)
	_energy_meter = _meter(ENERGY_GOLD, 0.0)
	_energy_meter.visible = false
	_bike_meter = _meter(CYAN, -0.024)
	_led_left = _led(-1.0)
	_led_right = _led(1.0)
	# Mesa superior usinada, porca da direção, tampas do garfo com regulagem dourada e a chave.
	LowPoly.part(_steer, LowPoly.plate(PackedVector2Array([Vector2(-0.175, -0.02), Vector2(-0.16, 0.036), Vector2(-0.1, 0.04), Vector2(-0.05, 0.02), Vector2(0.05, 0.02), Vector2(0.1, 0.04), Vector2(0.16, 0.036), Vector2(0.175, -0.02), Vector2(0.12, -0.05), Vector2(0.04, -0.062), Vector2(-0.04, -0.062), Vector2(-0.12, -0.05)]), 0.03, 0.006,
			Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0, 0.975, -0.64))), steel_dark)
	LowPoly.part(_steer, LowPoly.bolt(Vector3(0, 0.99, -0.655), Vector3.UP, 0.022, 0.012), steel)
	LowPoly.part(_steer, LowPoly.lathe(Vector3(0, 0.99, -0.612), Vector3.UP, PackedVector2Array([Vector2(0, 0.013), Vector2(0.006, 0.013), Vector2(0.007, 0.0)]), 14), steel)
	LowPoly.part(_steer, LowPoly.box(Vector3(0, 1.006, -0.612), Vector3(0.004, 0.022, 0.02)), rubber)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_steer, LowPoly.frustum(Vector3(side * 0.13, 1.0, -0.64), Vector3(side * 0.13, 0.62, -0.84), 0.03, 0.03, 12), steel)
		LowPoly.part(_steer, LowPoly.lathe(Vector3(side * 0.13, 0.99, -0.64), Vector3.UP, PackedVector2Array([Vector2(0, 0.031), Vector2(0.008, 0.031), Vector2(0.011, 0.028), Vector2(0.011, 0.018), Vector2(0.022, 0.016), Vector2(0.024, 0.013), Vector2(0.024, 0.006), Vector2(0.03, 0.005), Vector2(0.03, 0)]), 16), gold)


## Mostrador de ponteiro: aro cromado, fundo preto, riscos e o ponteiro vermelho aceso.
func _gauge(at: Vector3, tilt: Basis, r: float, steel: Material, rubber: Material) -> void:
	LowPoly.part(self, LowPoly.lathe(at, tilt.z, PackedVector2Array([Vector2(-0.03, 0), Vector2(-0.03, r * 0.8), Vector2(0.004, r * 0.96)]), 18), rubber)
	LowPoly.part(self, LowPoly.lathe(at, tilt.z, PackedVector2Array([Vector2(0.002, r * 0.98), Vector2(0.008, r), Vector2(0.012, r * 0.95), Vector2(0.011, r * 0.88), Vector2(0.005, r * 0.86)]), 24), steel)
	LowPoly.part(self, LowPoly.lathe(at, tilt.z, PackedVector2Array([Vector2(0.005, r * 0.88), Vector2(0.005, 0)]), 20), LowPoly.material(Color(0.012, 0.012, 0.016)))
	var mark := LowPoly.material(STRIPE, 0.0, 0.7)
	for k in 9:
		var spin := tilt * Basis(Vector3.BACK, lerpf(2.2, -2.2, k / 8.0))
		LowPoly.part(self, LowPoly.box(at + spin * Vector3(0, r * 0.72, 0.006), Vector3(0.0018, 0.006 if k % 2 else 0.009, 0.001), spin), mark)
	var hand := Node3D.new()
	hand.transform = Transform3D(tilt, at)
	hand.set_meta(&"tilt", tilt)
	add_child(hand)
	_needles.append(hand)
	LowPoly.part(hand, LowPoly.box(Vector3(0, r * 0.3, 0.0075), Vector3(0.0022, r * 0.75, 0.0014)), LowPoly.material(Color(1.0, 0.2, 0.12), 0.0, 2.0))
	LowPoly.part(self, LowPoly.bolt(at + tilt.z * 0.006, tilt.z, 0.004, 0.003), steel)


func _bars(rubber: Material, steel: Material, steel_dark: Material, gold: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var clamp_point := Vector3(side * 0.13, 0.975, -0.64)
		var bar_end := Vector3(side * 0.3, 0.955, -0.58)
		var grip_end := Vector3(side * 0.42, 0.945, -0.555)
		var dir := (grip_end - bar_end).normalized()
		LowPoly.part(_steer, LowPoly.lathe(clamp_point, bar_end - clamp_point, PackedVector2Array([Vector2(0.0, 0.026), Vector2(0.024, 0.026), Vector2(0.028, 0.0155), Vector2(0.19, 0.0155)]), 14), steel_dark)
		# Punho de borracha com sulcos, flange e contrapeso.
		var grip := PackedVector2Array([Vector2(-0.006, 0.018), Vector2(-0.006, 0.028), Vector2(0.0, 0.028), Vector2(0.002, 0.021)])
		for k in 8:
			var z := 0.008 + k * 0.0135
			grip.append_array([Vector2(z, 0.0213), Vector2(z + 0.0085, 0.0213), Vector2(z + 0.01, 0.0192), Vector2(z + 0.012, 0.0192)])
		grip.append(Vector2(0.1235, 0.0225))
		LowPoly.part(_steer, LowPoly.lathe(bar_end, dir, grip, 14), rubber)
		LowPoly.part(_steer, LowPoly.lathe(grip_end, dir, PackedVector2Array([Vector2(0, 0.0195), Vector2(0.004, 0.021), Vector2(0.018, 0.0205), Vector2(0.024, 0.015), Vector2(0.024, 0.006), Vector2(0.02, 0.0)]), 16), steel)
		# Manete em curva com o parafuso do pivô, bomba e reservatório de tampa parafusada.
		var pivot := bar_end + Vector3(-side * 0.012, 0.008, -0.034)
		var reach := grip_end + Vector3(-side * 0.004, 0.006, -0.05)
		LowPoly.part(_steer, LowPoly.tube(PackedVector3Array([pivot, pivot.lerp(reach, 0.3) + Vector3(0, 0, -0.012), pivot.lerp(reach, 0.75) + Vector3(0, 0, -0.004), reach]),
				PackedVector2Array([Vector2(0.01, 0.006), Vector2(0.0085, 0.005), Vector2(0.0075, 0.0045), Vector2(0.008, 0.006)]), 8), steel)
		LowPoly.part(_steer, LowPoly.bolt(pivot + Vector3(0, 0.005, 0), Vector3.UP, 0.007, 0.004), gold)
		LowPoly.part(_steer, LowPoly.box(bar_end + Vector3(-side * 0.03, 0.004, -0.018), Vector3(0.05, 0.028, 0.04), Basis(Vector3.UP, side * -0.2)), steel_dark)
		var pot := bar_end + Vector3(-side * 0.045, 0.022, -0.03)
		LowPoly.part(_steer, LowPoly.lathe(pot, Vector3.UP, PackedVector2Array([Vector2(-0.008, 0.014), Vector2(0, 0.018), Vector2(0.026, 0.0185), Vector2(0.027, 0.0215), Vector2(0.034, 0.0215), Vector2(0.036, 0.019), Vector2(0.036, 0)]), 16), steel_dark)
		for k in 3:
			var a := TAU * k / 3.0
			LowPoly.part(_steer, LowPoly.bolt(pot + Vector3(cos(a) * 0.0145, 0.036, sin(a) * 0.0145), Vector3.UP, 0.0028, 0.002), steel)
		# Punho de comandos com botões e os cabos que somem por baixo do painel.
		LowPoly.part(_steer, LowPoly.box(bar_end + dir * -0.017, Vector3(0.026, 0.042, 0.044), Basis(Vector3.UP, side * -0.2)), rubber)
		LowPoly.part(_steer, LowPoly.box(bar_end + dir * -0.017 + Vector3(0, 0.022, 0.008), Vector3(0.012, 0.005, 0.012)), LowPoly.material(Color(0.8, 0.1, 0.08) if side > 0.0 else Color(0.85, 0.65, 0.15)))
		var cable := LowPoly.material(Color(0.04, 0.04, 0.05), 0.0, 0.0, LowPoly.Finish.RUBBER)
		for k in 2:
			var from := bar_end + Vector3(-side * (0.03 + k * 0.02), 0.012 - k * 0.012, -0.034)
			LowPoly.part(_steer, LowPoly.tube(PackedVector3Array([from, from + Vector3(-side * 0.02, 0.035 - 0.02 * k, -0.05), Vector3(side * (0.15 - k * 0.03), 1.0 - k * 0.02, -0.73), Vector3(side * 0.1, 0.93, -0.76)]),
					PackedVector2Array([Vector2.ONE * 0.0045, Vector2.ONE * 0.005, Vector2.ONE * 0.005, Vector2.ONE * 0.005]), 6), cable)


func _mirrors(red: Material, rubber: Material, steel_dark: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 0.27, 1.0, -0.84)
		var head := Vector3(side * 0.37, 1.09, -0.8)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([base, base.lerp(head, 0.6) + Vector3(0, 0.02, 0), head]), PackedVector2Array([Vector2(0.013, 0.01), Vector2(0.009, 0.007), Vector2(0.008, 0.008)]), 8), steel_dark)
		LowPoly.part(self, LowPoly.lathe(base + Vector3(0, -0.006, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0.022), Vector2(0.008, 0.02), Vector2(0.014, 0.012)]), 12), rubber)
		var basis := Basis(Vector3.UP, side * deg_to_rad(-18.0))
		var shell := PackedVector2Array([Vector2(-0.066, -0.016), Vector2(-0.056, 0.03), Vector2(0.044, 0.036), Vector2(0.068, 0.012), Vector2(0.06, -0.026), Vector2(-0.044, -0.034)])
		var glass := PackedVector2Array()
		for p in shell:
			glass.append(p * Vector2(side * 0.86, 0.8))
		for i in shell.size():
			shell[i].x *= side
		var at := head + Vector3(side * 0.04, 0.01, 0)
		LowPoly.part(self, LowPoly.plate(shell, 0.034, 0.011, Transform3D(basis, at)), red)
		LowPoly.part(self, LowPoly.box(at + basis * Vector3(0, 0, 0.0165), Vector3(0.108, 0.05, 0.004), basis), rubber)
		LowPoly.part(self, LowPoly.box(at + basis * Vector3(0, 0, 0.0185), Vector3(0.1, 0.043, 0.003), basis), _mirror_glass())


## Suspensão e direção (ADR-112), mais contidas que na moto vista de fora: aqui é a cabeça do piloto que está
## no meio. Devolve quanto os punhos saíram do lugar.
func move(ride: BikeMotion) -> Transform3D:
	transform = ride.body(0.55)
	var axis := Vector3(0, 0.885, 0.466)
	_steer.transform = LimbIk.about(Vector3(0, 0.975, -0.64), Basis(axis, clampf(ride.steer, -0.3, 0.3)))
	return transform * _steer.transform


## Ponteiros: `speed` e `rev` de 0 a 1.
func set_dials(speed: float, rev: float) -> void:
	for i in _needles.size():
		var at := clampf([speed, rev][i], 0.0, 1.05)
		_needles[i].basis = (_needles[i].get_meta(&"tilt") as Basis) * Basis(Vector3.BACK, lerpf(2.2, -2.2, at))


## Vida (0 a 1): barras esvaziam da direita para a esquerda; abaixo de 25% piscam.
func set_meters(rider_ratio: float, bike_ratio: float) -> void:
	_rider_ratio = clampf(rider_ratio, 0.0, 1.0)
	_bike_ratio = clampf(bike_ratio, 0.0, 1.0)


## Energia da câmera lenta (0 a 1); negativa esconde a barra.
func set_energy(ratio: float) -> void:
	_energy = ratio


func set_leds(left: bool, right: bool, color: Color) -> void:
	_leds = Vector2(1.0 if left else 0.0, 1.0 if right else 0.0)
	if _led_mat != null:
		_led_mat.albedo_color = color
		_led_mat.emission = color


func _process(delta: float) -> void:
	if _face == null:
		return
	_time += delta
	var blink := sin(_time * 14.0) > 0.0
	_rider_meter.scale.x = maxf(0.001, _rider_ratio)
	_bike_meter.scale.x = maxf(0.001, _bike_ratio)
	_rider_meter.visible = _rider_ratio > 0.25 or blink
	_bike_meter.visible = _bike_ratio > 0.25 or blink
	_energy_meter.visible = _energy >= 0.0
	_energy_meter.scale.x = maxf(0.001, _energy)
	var led_blink := sin(_time * 20.0) > -0.3
	_led_left.visible = _leds.x > 0.0 and led_blink
	_led_right.visible = _leds.y > 0.0 and led_blink


## Barra ancorada na borda esquerda da face, com fundo apagado.
func _meter(color: Color, y: float) -> Node3D:
	LowPoly.part(_face, LowPoly.box(Vector3(0, y, 0.001), Vector3(METER_WIDTH + 0.01, 0.018, 0.002)), LowPoly.material(Color(color * 0.18, 1.0)))
	var anchor := Node3D.new()
	anchor.position = Vector3(-METER_WIDTH * 0.5, y, 0.003)
	_face.add_child(anchor)
	LowPoly.part(anchor, LowPoly.box(Vector3(METER_WIDTH * 0.5, 0, 0), Vector3(METER_WIDTH, 0.012, 0.003)), LowPoly.material(color, 0.0, 1.8))
	return anchor


func _led(side: float) -> MeshInstance3D:
	if _led_mat == null:
		_led_mat = LowPoly.material(Color(1.0, 0.2, 0.15), 0.0, 3.0)
	var led := LowPoly.part(_face, LowPoly.box(Vector3(side * 0.122, 0, 0.004), Vector3(0.012, 0.05, 0.006)), _led_mat)
	led.visible = false
	return led
