class_name TitleStage
extends Node3D
## O 3D da tela de início (ADR-96): o piloto em pé ao lado da moto, no Brejo, contra a lua cheia. O mapa
## é o da corrida, montado uma parte por quadro para o menu responder desde o começo.

signal ready_to_show

const BrejoArena := preload("res://src/tracks/brejo_arena.gd")
const RivalModel := preload("res://src/characters/rival_model.gd")
const LanceModel := preload("res://src/joust/lance_model.gd")
const RiderArms := preload("res://src/characters/rider_arms_model.gd")

const SPOT := 14.0 / 24.0  ## fração da volta: lanternas, sobrados com placas e a cidade contra a lua
const SPOT_X := 2.0
const RIDER_AT := Transform3D(Basis(Vector3(0, 1, 0), 0.5), Vector3(-0.8, 0.0, 0.02))
var camera_at := Vector3(-2.2, 0.35, -4.6)  ## no espaço da moto: baixa, pela frente
const AIM_AT := Vector3(-0.3, 1.32, 0.0)
const FOV := 40.0

var view_x := 0.73  ## onde o par fica na largura da tela (o painel cobre a esquerda)
var shown := false
var _steps: Array[Callable] = []
var _arena: Node3D
var _bike: Node3D
var _body: RiderBody
var _camera: Camera3D
var _sky: ShaderMaterial
var _t := 0.0
var _sway := Vector2.ZERO


func _ready() -> void:
	var track := BrejoTrack.new()
	_arena = BrejoArena.new()
	add_child(_arena)
	_arena.set_process(false)
	_steps = _arena.call("build_steps", track)
	_steps.append(_place_pair.bind(track))
	_steps.append(_finish)
	add_child(RenderQuality.new())


func _process(delta: float) -> void:
	if not _steps.is_empty():
		(_steps.pop_front() as Callable).call()
		return
	_t += delta
	_pose()
	_frame(delta)


func _place_pair(track: BrejoTrack) -> void:
	var sim := BikeSim.new(BikeStats.new(), track)
	sim.s = track.length() * SPOT
	sim.x = SPOT_X
	_bike = RivalModel.new()
	_bike.set("palette", RiderOutside.PALETTE)
	add_child(_bike)
	_bike.global_transform = sim.pose()
	(_bike.get("rider_pivot") as Node3D).visible = false
	(_bike.get("aura") as Node3D).visible = false
	_body = RiderBody.new()
	_bike.add_child(_body)
	_body.transform = RIDER_AT
	_body.setup(&"rider", RiderOutside.PALETTE, Color(0.02, 0.015, 0.03))
	var lance: Node3D = LanceModel.new()
	lance.name = "Lance"
	_body.add_child(lance)
	lance.transform = _lance_pose()
	_pose()


## A lança em pé, com o contrapeso no chão.
static func _lance_pose() -> Transform3D:
	var up := Vector3(-0.1, 1.0, 0.03).normalized()
	var side := Vector3(0.75, 0.0, -0.65)
	side = (side - up * side.dot(up)).normalized()
	return Transform3D(Basis(side, (-up).cross(side), -up), Vector3(-0.42, 0.0, -0.06) + up * 0.82)


func _pose() -> void:
	# A direita descansa no tanque; a esquerda segura a lança.
	var rest := _body.transform.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(-0.17, 1.02, -0.1))
	rest.basis = _body.skin.rest(_body.skin.skeleton.find_bone("hand_r")).basis
	_body.stand(_t, 0.35 + 0.1 * sin(_t * 0.35), _lance_pose() * RiderArms.lance_hand_frame(), rest)


func _finish() -> void:
	(_arena.get_node("Stars") as Node3D).visible = false  # em duas tintas viram ruído
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.far = 1500.0
	add_child(_camera)
	_frame(1.0)
	_camera.make_current()
	var sky := Sky.new()
	_sky = SceneLook.sky({"top": Color(0.62, 0.62, 0.62), "middle": Color(0.66, 0.66, 0.66), "horizon": Color(0.7, 0.7, 0.7),
			"ground": Color(0.3, 0.3, 0.3), "disc": Color(1.0, 1.0, 1.0), "disc_dir": _moon_dir(), "disc_size": 0.19, "halo": 0.0,
			"cloud": Color(0.6, 0.6, 0.6), "clouds": 0.9, "city": Color(0, 0, 0), "city_height": 0.1})
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.ambient_light_energy = 0.14
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.62, 0.62)
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	# Contraluz: recorta os dois pelas bordas. E uma luz fraca de frente, para ler as formas.
	for lamp: Array in [[Vector3(0.9, -0.55, -0.75), 3.0], [Vector3(-0.8, -0.35, 0.8), 0.45]]:
		var light := DirectionalLight3D.new()
		light.light_energy = lamp[1]
		add_child(light)
		var from := _camera.global_basis * Vector3(lamp[0].x, 0.0, -lamp[0].z)
		light.look_at_from_position(Vector3.ZERO, from.normalized() + Vector3.UP * float(lamp[0].y))
	# O navegador compila cada material na primeira vez que ele aparece. Todos juntos travavam o menu por
	# segundos: as peças entram uma por quadro, por trás do vermelho liso.
	for piece: Node in _arena.get_children() + _bike.get_children():
		if piece is VisualInstance3D or piece is Node3D and piece.get_child_count() > 0:
			if (piece as Node3D).visible:
				(piece as Node3D).visible = false
				_steps.append((piece as Node3D).set_visible.bind(true))
	_steps.append(func() -> void:
		shown = true
		ready_to_show.emit())


## A lua fica atrás do par, um pouco acima.
func _moon_dir() -> Vector3:
	var at := _bike.global_transform * Vector3(0.45, 2.35, 0.0)
	return (at - _camera.global_position).normalized()


## Enquadra o par em `view_x`, com um balanço lento e um pouco do mouse.
func _frame(delta: float) -> void:
	var screen := get_viewport().get_visible_rect().size
	var mouse := (get_viewport().get_mouse_position() / screen - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	if MobileMode.active():
		mouse = Vector2.ZERO
	_sway = _sway.lerp(mouse, 1.0 - exp(-3.0 * delta))
	var from := camera_at + Vector3(-_sway.x * 0.5 + 0.12 * sin(_t * 0.22), -_sway.y * 0.2 + 0.03 * sin(_t * 0.31), 0.0)
	var base := _bike.global_transform
	var at := base * from
	var aim := base * AIM_AT
	var turn := atan(tan(deg_to_rad(FOV * 0.5)) * screen.x / screen.y * (view_x * 2.0 - 1.0))
	var look := Basis.looking_at(aim - at, Vector3.UP)
	_camera.global_transform = Transform3D(look * Basis(Vector3.UP, turn), at)
