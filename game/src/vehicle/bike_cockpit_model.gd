extends Node3D
## Frente da moto vista pelo piloto (ADR-24): tanque, carenagem, para-brisa, painel, guidão
## e retrovisores. Paleta da Ren (Legado/ren.webp): vermelho, faixas brancas, vidro roxo.
## Coordenadas da moto: origem no chão, −Z à frente, +X à direita.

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
	var rubber := LowPoly.material(RUBBER)
	var steel := LowPoly.material(STEEL, 0.8)
	var steel_dark := LowPoly.material(STEEL_DARK, 0.6)
	_tank(red, stripe, steel)
	_fairing(red, red_dark, stripe)
	_cockpit(steel, steel_dark, rubber)
	_bars(rubber, steel, steel_dark)
	_mirrors(red, rubber, steel_dark)
	LowPoly.fuse(self)


func _tank(red: Material, stripe: Material, steel: Material) -> void:
	var points := PackedVector3Array([Vector3(0, 0.86, 0.18), Vector3(0, 0.94, 0.02), Vector3(0, 0.97, -0.24),
			Vector3(0, 0.96, -0.48), Vector3(0, 0.93, -0.62)])
	var radii := PackedVector2Array([Vector2(0.15, 0.06), Vector2(0.2, 0.1), Vector2(0.22, 0.11),
			Vector2(0.19, 0.1), Vector2(0.14, 0.08)])
	LowPoly.part(self, LowPoly.tube(points, radii, 12, 2.6), red, "Tank")
	# Faixas brancas duplas sobre o tanque, como na carenagem da Ren.
	for side: float in [-1.0, 1.0]:
		var stripe_points := PackedVector3Array()
		var stripe_radii := PackedVector2Array()
		for i in points.size():
			stripe_points.append(points[i] + Vector3(side * 0.055, radii[i].y * 0.97 + 0.004, 0))
			stripe_radii.append(Vector2(0.018, 0.006))
		LowPoly.part(self, LowPoly.tube(stripe_points, stripe_radii, 6, 3.0), stripe)
	# Tampa do combustível.
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 1.065, -0.36), Vector3(0, 1.085, -0.36), 0.045, 0.04, 8), steel)


func _fairing(red: Material, red_dark: Material, stripe: Material) -> void:
	var points := PackedVector3Array([Vector3(0, 0.92, -0.64), Vector3(0, 0.93, -0.84), Vector3(0, 0.88, -1.04),
			Vector3(0, 0.8, -1.16)])
	var radii := PackedVector2Array([Vector2(0.27, 0.12), Vector2(0.31, 0.14), Vector2(0.25, 0.12), Vector2(0.12, 0.07)])
	LowPoly.part(self, LowPoly.tube(points, radii, 12, 2.4), red, "Fairing")
	# Abas laterais escuras (entradas de ar) e friso branco no alto.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.3, 0.9, -0.86), Vector3(0.03, 0.05, 0.22)), red_dark)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.2, 1.045, -0.66), Vector3(side * 0.23, 1.06, -0.84),
				Vector3(side * 0.17, 0.99, -1.04)]), PackedVector2Array([Vector2(0.025, 0.006), Vector2(0.025, 0.006),
				Vector2(0.02, 0.006)]), 6, 3.0), stripe)
	# Para-brisa roxo translúcido, abaixo da linha dos olhos.
	var glass := LowPoly.material(GLASS)
	LowPoly.part(self, LowPoly.curved_panel(Vector3(0, 1.055, -0.74), Vector3(0, 1.17, -0.98), 0.25, 0.17, 0.07, 8), glass, "Windscreen")


func _cockpit(steel: Material, steel_dark: Material, rubber: Material) -> void:
	# Painel inclinado para o piloto, com conta-giros âmbar e barra de velocidade ciano.
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	LowPoly.part(self, LowPoly.box(Vector3(0, 1.06, -0.72), Vector3(0.26, 0.09, 0.05), tilt), rubber, "Dash")
	# Face do painel (ADR-27): barra âmbar = piloto, barra ciano = moto; LEDs vermelhos nas
	# bordas acendem quando o rival está fora da visão daquele lado. Sem texto.
	_face = Node3D.new()
	_face.name = "DashFace"
	_face.position = Vector3(0, 1.06, -0.72) + tilt * Vector3(0, 0, 0.026)
	_face.basis = tilt
	add_child(_face)
	_rider_meter = _meter(AMBER, 0.024)
	_energy_meter = _meter(ENERGY_GOLD, 0.0)
	_energy_meter.visible = false
	_bike_meter = _meter(CYAN, -0.024)
	_led_left = _led(-1.0)
	_led_right = _led(1.0)
	# Mesa superior e topo dos garfos.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.975, -0.64), Vector3(0.34, 0.03, 0.1)), steel_dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.frustum(Vector3(side * 0.13, 1.0, -0.64), Vector3(side * 0.13, 0.62, -0.84), 0.03, 0.03, 8), steel)
		LowPoly.part(self, LowPoly.frustum(Vector3(side * 0.13, 0.995, -0.64), Vector3(side * 0.13, 1.01, -0.64), 0.022, 0.018, 6), steel_dark)


func _bars(rubber: Material, steel: Material, steel_dark: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var clamp_point := Vector3(side * 0.13, 0.975, -0.64)
		var bar_end := Vector3(side * 0.3, 0.955, -0.58)
		var grip_end := Vector3(side * 0.42, 0.945, -0.555)
		LowPoly.part(self, LowPoly.frustum(clamp_point, bar_end, 0.017, 0.017, 6), steel_dark)
		LowPoly.part(self, LowPoly.frustum(bar_end, grip_end, 0.021, 0.021, 8), rubber)
		LowPoly.part(self, LowPoly.frustum(grip_end, grip_end + (grip_end - bar_end).normalized() * 0.02, 0.019, 0.016, 8), steel)
		# Manete (freio à direita, embreagem à esquerda) e reservatório.
		var lever_basis := Basis(Vector3.UP, side * deg_to_rad(-14.0))
		LowPoly.part(self, LowPoly.box(bar_end.lerp(grip_end, 0.55) + Vector3(0, 0.01, -0.045), Vector3(0.13, 0.012, 0.018), lever_basis), steel)
		LowPoly.part(self, LowPoly.box(bar_end + Vector3(-side * 0.02, 0.03, 0), Vector3(0.045, 0.03, 0.035)), steel_dark)


func _mirrors(red: Material, rubber: Material, steel_dark: Material) -> void:
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 0.27, 1.0, -0.84)
		var head := Vector3(side * 0.37, 1.09, -0.8)
		LowPoly.part(self, LowPoly.frustum(base, head, 0.01, 0.008, 5), steel_dark)
		var basis := Basis(Vector3.UP, side * deg_to_rad(-18.0))
		LowPoly.part(self, LowPoly.box(head + Vector3(side * 0.04, 0.01, 0), Vector3(0.13, 0.065, 0.03), basis), red)
		LowPoly.part(self, LowPoly.box(head + Vector3(side * 0.04, 0.01, 0.016), Vector3(0.11, 0.05, 0.004), basis), _mirror_glass())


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
