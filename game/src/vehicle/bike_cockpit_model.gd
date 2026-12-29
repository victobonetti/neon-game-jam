extends Node3D
## A moto na primeira pessoa (ADR-24, ADR-187): a mesma `MechBike` que os outros veem, com o chassi e as cores do
## jogador, mais o painel que só o piloto lê. As peças têm uma conta só (`rig`), dividida com a moto da terceira pessoa.
## Coordenadas da moto: origem no chão, −Z à frente, +X à direita.

const RivalModel := preload("res://src/characters/rival_model.gd")
const INK := Color(0.02, 0.015, 0.03)
const STRIPE := Color(0.91, 0.86, 0.76)
const RUBBER := Color(0.07, 0.07, 0.09)
const STEEL := Color(0.62, 0.64, 0.7)
const STEEL_DARK := Color(0.3, 0.31, 0.36)
const AMBER := Color(1.0, 0.66, 0.24)
const CYAN := Color(0.3, 0.95, 0.9)
const GOLD := Color(0.86, 0.68, 0.28)
const DASH := Vector3(0, 1.035, -0.585)  ## entre o guidão e o para-brisa
const DASH_SIZE := 0.82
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
var palette: Dictionary = RiderOutside.PALETTE
var mech: MechBike
var rig: BikeRig:  ## o que cada peça está fazendo
	get:
		return mech.rig
var _burner := 0.0
var _dash: Node3D  ## o painel, preso em borracha: treme com a moto
var _needles: Array[Node3D] = []  ## velocidade e giro


## 0 a 1: pós-combustor aceso (conta como turbo para as peças).
func set_afterburner(amount: float, dt: float) -> void:
	_burner = move_toward(_burner, amount, dt * 6.0)


func _ready() -> void:
	mech = _build()
	_dash = Node3D.new()
	_dash.transform = Transform3D(Basis.from_scale(Vector3.ONE * DASH_SIZE), DASH)
	add_child(_dash)
	_cockpit(LowPoly.material(STEEL, 0.9), LowPoly.material(STEEL_DARK, 0.6), LowPoly.material(RUBBER, 0.0, 0.0, LowPoly.Finish.RUBBER), LowPoly.material(GOLD, 0.8))
	LowPoly.fuse(_dash, [], INK)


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


func _cockpit(steel: Material, steel_dark: Material, rubber: Material, gold: Material) -> void:
	# Painel inclinado para o piloto: caixa com moldura parafusada, viseira e, dos lados, um
	# conta-giros e um termômetro de ponteiro.
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	var center := Vector3.ZERO
	LowPoly.part(_dash, LowPoly.box(center, Vector3(0.262, 0.092, 0.05), tilt), rubber, "Dash")
	for y: float in [-1.0, 1.0]:
		LowPoly.part(_dash, LowPoly.box(center + tilt * Vector3(0, y * 0.046, 0.024), Vector3(0.276, 0.009, 0.014), tilt), steel_dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_dash, LowPoly.box(center + tilt * Vector3(side * 0.1345, 0, 0.024), Vector3(0.009, 0.1, 0.014), tilt), steel_dark)
		for y: float in [-1.0, 1.0]:
			LowPoly.part(_dash, LowPoly.bolt(center + tilt * Vector3(side * 0.1335, y * 0.0455, 0.031), tilt.z, 0.0042, 0.003), gold)
		_gauge(center + tilt * Vector3(side * 0.172, -0.004, 0.0), tilt, 0.034, steel, rubber)
	LowPoly.part(_dash, LowPoly.box(center + tilt * Vector3(0, 0.056, 0.03), Vector3(0.29, 0.006, 0.05), tilt * Basis(Vector3.RIGHT, 0.25)), rubber)
	# Face do painel (ADR-27): barra âmbar = piloto, barra ciano = moto; LEDs vermelhos nas
	# bordas acendem quando o rival está fora da visão daquele lado. Sem texto.
	_face = Node3D.new()
	_face.name = "DashFace"
	_face.position = center + tilt * Vector3(0, 0, 0.026)
	_face.basis = tilt
	_dash.add_child(_face)
	_rider_meter = _meter(AMBER, 0.024)
	_energy_meter = _meter(ENERGY_GOLD, 0.0)
	_energy_meter.visible = false
	_bike_meter = _meter(CYAN, -0.024)
	_led_left = _led(-1.0)
	_led_right = _led(1.0)


## Mostrador de ponteiro: aro cromado, fundo preto, riscos e o ponteiro vermelho aceso.
func _gauge(at: Vector3, tilt: Basis, r: float, steel: Material, rubber: Material) -> void:
	LowPoly.part(_dash, LowPoly.lathe(at, tilt.z, PackedVector2Array([Vector2(-0.03, 0), Vector2(-0.03, r * 0.8), Vector2(0.004, r * 0.96)]), 18), rubber)
	LowPoly.part(_dash, LowPoly.lathe(at, tilt.z, PackedVector2Array([Vector2(0.002, r * 0.98), Vector2(0.008, r), Vector2(0.012, r * 0.95), Vector2(0.011, r * 0.88), Vector2(0.005, r * 0.86)]), 24), steel)
	LowPoly.part(_dash, LowPoly.lathe(at, tilt.z, PackedVector2Array([Vector2(0.005, r * 0.88), Vector2(0.005, 0)]), 20), LowPoly.material(Color(0.012, 0.012, 0.016)))
	var mark := LowPoly.material(STRIPE, 0.0, 0.7)
	for k in 9:
		var spin := tilt * Basis(Vector3.BACK, lerpf(2.2, -2.2, k / 8.0))
		LowPoly.part(_dash, LowPoly.box(at + spin * Vector3(0, r * 0.72, 0.006), Vector3(0.0018, 0.006 if k % 2 else 0.009, 0.001), spin), mark)
	var hand := Node3D.new()
	hand.transform = Transform3D(tilt, at)
	hand.set_meta(&"tilt", tilt)
	_dash.add_child(hand)
	_needles.append(hand)
	LowPoly.part(hand, LowPoly.box(Vector3(0, r * 0.3, 0.0075), Vector3(0.0022, r * 0.75, 0.0014)), LowPoly.material(Color(1.0, 0.2, 0.12), 0.0, 2.0))
	LowPoly.part(_dash, LowPoly.bolt(at + tilt.z * 0.006, tilt.z, 0.004, 0.003), steel)


## O que a moto está fazendo (as chaves de `BikeRig.step`): mexe as peças. Vale para as duas visões.
func react(dt: float, p: Dictionary) -> void:
	p.turbo = bool(p.get("turbo", false)) or _burner > 0.5
	rig.step(dt, p)
	if is_visible_in_tree():
		mech.push()
	var loose := rig.loose_of(BikeRig.VISOR)
	_dash.transform = Transform3D(Basis.from_euler(loose * 0.3).scaled(Vector3.ONE * DASH_SIZE), DASH + Vector3(0, -absf(loose.x) * 0.04, 0))


## Suspensão e direção (ADR-112), mais contidas que na moto vista de fora: aqui é a cabeça do piloto que está
## no meio. Devolve quanto os punhos saíram do lugar.
func move(ride: BikeMotion) -> Transform3D:
	transform = ride.body(0.55)
	rig.bars = ride.bars(0.3)
	return transform * rig.bars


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
