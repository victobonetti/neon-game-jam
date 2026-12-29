extends Node3D
## A moto na primeira pessoa (ADR-24, ADR-187): a mesma `MechBike` que os outros veem, com o chassi e as cores do
## jogador, mais o painel que só o piloto lê. As peças têm uma conta só (`rig`), dividida com a moto da terceira pessoa.
## Coordenadas da moto: origem no chão, −Z à frente, +X à direita.

const RivalModel := preload("res://src/characters/rival_model.gd")
const AMBER := Color(1.0, 0.66, 0.24)
const CYAN := Color(0.3, 0.95, 0.9)
const DASH := Vector3(0, 1.158, -0.532)  ## a tela do painel da Véspera (ADR-188), que vira com o guidão
const DASH_TILT := -0.72  ## rad
const METER_WIDTH := 0.118
const METER_AT := -0.058
const DIGITS := preload("res://src/fx/dash_digits.gdshader")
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
var palette: Dictionary = RiderOutside.PALETTE
var mech: MechBike
var rig: BikeRig:  ## o que cada peça está fazendo
	get:
		return mech.rig
var _burner := 0.0
var _dash: Node3D  ## os mostradores, presos em borracha: tremem com a moto
var _digits: ShaderMaterial  ## km/h e giro


## 0 a 1: pós-combustor aceso (conta como turbo para as peças).
func set_afterburner(amount: float, dt: float) -> void:
	_burner = move_toward(_burner, amount, dt * 6.0)


func _ready() -> void:
	mech = _build()
	_dash = Node3D.new()
	add_child(_dash)
	_screen()


func _build() -> MechBike:
	var bike := RivalModel.build_bike(palette)
	add_child(bike)
	return bike


## Troca de chassi e de cores (no PvP, as do lugar na sala). As peças continuam de onde estavam.
func dress(colors: Dictionary) -> void:
	palette = colors
	if mech == null:
		return
	var old := mech
	mech = _build()
	mech.rig = old.rig
	mech.push()
	old.queue_free()


## A caixa do painel é da moto; aqui, só o que acende (ADR-27): barra âmbar = piloto, dourada = câmera lenta,
## ciano = moto; LEDs nas bordas acendem quando o rival está fora da visão daquele lado; à direita, km/h e giro.
func _screen() -> void:
	_face = Node3D.new()
	_face.name = "DashFace"
	_dash.add_child(_face)
	_rider_meter = _meter(AMBER, 0.022)
	_energy_meter = _meter(ENERGY_GOLD, 0.0)
	_energy_meter.visible = false
	_bike_meter = _meter(CYAN, -0.022)
	_led_left = _led(-1.0)
	_led_right = _led(1.0)
	var lit := LowPoly.Build.new()
	var tags := PackedVector2Array()
	_tile(lit, tags, Vector2.ZERO, Vector2(0.139, 0.054), Vector2(4, 0), 0.0)
	for place in 3:
		var x := 0.03 + 0.032 * place
		var h := 0.011  # meia altura de cada andar
		var at := [Vector2(x, 0.008 + h * 2.0), Vector2(x + 0.01, 0.008 + h), Vector2(x + 0.01, 0.008 - h), Vector2(x, 0.008 - h * 2.0), Vector2(x - 0.01, 0.008 - h), Vector2(x - 0.01, 0.008 + h), Vector2(x, 0.008)]
		for i in 7:
			var flat := i % 3 == 0
			_tile(lit, tags, at[i], Vector2(0.0075, 0.002) if flat else Vector2(0.002, 0.009), Vector2(place, i))
	for i in 8:
		_tile(lit, tags, Vector2(0.024 + 0.0108 * i, -0.029), Vector2(0.004, 0.0035), Vector2(3, i))
	var arrays := lit.commit().surface_get_arrays(0)
	arrays[Mesh.ARRAY_TEX_UV2] = tags
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_digits = ShaderMaterial.new()
	_digits.shader = DIGITS
	LowPoly.part(_face, mesh, _digits, "Mostrador")


static func _tile(b: LowPoly.Build, tags: PackedVector2Array, at: Vector2, half: Vector2, tag: Vector2, z: float = 0.002) -> void:
	var c := Vector3(at.x, at.y, z)
	b.flat_quad(c + Vector3(-half.x, -half.y, 0), c + Vector3(-half.x, half.y, 0), c + Vector3(half.x, half.y, 0), c + Vector3(half.x, -half.y, 0))
	for _i in 4:
		tags.append(tag)


## O que a moto está fazendo (as chaves de `BikeRig.step`): mexe as peças. Vale para as duas visões.
func react(dt: float, p: Dictionary) -> void:
	p.turbo = bool(p.get("turbo", false)) or _burner > 0.5
	rig.step(dt, p)
	if is_visible_in_tree():
		mech.push()
	var loose := rig.loose_of(BikeRig.VISOR)
	_dash.transform = rig.bars * Transform3D(Basis.from_euler(Vector3(DASH_TILT, 0, 0) + loose * 0.05), DASH)


## Suspensão e direção (ADR-112), mais contidas que na moto vista de fora: aqui é a cabeça do piloto que está
## no meio. Devolve quanto os punhos saíram do lugar.
func move(ride: BikeMotion) -> Transform3D:
	transform = ride.body(0.55)
	rig.bars = ride.bars(0.3)
	return transform * rig.bars


## `kmh`: a velocidade que o piloto lê; `rev`: giro, de 0 a 1.
func set_dials(kmh: int, rev: float) -> void:
	_digits.set_shader_parameter("number", clampi(kmh, 0, 999))
	_digits.set_shader_parameter("rev", rev)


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
	LowPoly.part(_face, LowPoly.box(Vector3(METER_AT, y, 0.0), Vector3(METER_WIDTH + 0.006, 0.016, 0.002)), LowPoly.material(Color(color * 0.18, 1.0)))
	var anchor := Node3D.new()
	anchor.position = Vector3(METER_AT - METER_WIDTH * 0.5, y, 0.003)
	_face.add_child(anchor)
	LowPoly.part(anchor, LowPoly.box(Vector3(METER_WIDTH * 0.5, 0, 0), Vector3(METER_WIDTH, 0.012, 0.003)), LowPoly.material(color, 0.0, 1.8))
	return anchor


func _led(side: float) -> MeshInstance3D:
	if _led_mat == null:
		_led_mat = LowPoly.material(Color(1.0, 0.2, 0.15), 0.0, 3.0)
	var led := LowPoly.part(_face, LowPoly.box(Vector3(side * 0.132, 0, 0.004), Vector3(0.01, 0.06, 0.006)), _led_mat)
	led.visible = false
	return led
