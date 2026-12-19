extends Node3D
## Moto do jogador em primeira pessoa (ADR-21, ADR-24, ADR-20).
## Avança a simulação pura (BikeSim) no tick de física e posiciona câmera e view model.
## O view model é um placeholder cinza: guidão, mão direita no guidão, lança na mão esquerda.

@export var stats: BikeStats

var sim: BikeSim
var intent_source: Node
var camera: Camera3D
var _visual_lean := 0.0

const EYE_HEIGHT := 1.25
const VISUAL_LEAN_RATE := 10.0  ## 1/s: suavização extra só no visual (legado: visual_lean)
const CAMERA_LEAN_FOLLOW := 0.8  ## fração da inclinação da moto que a câmera acompanha (ADR-24 R-05, R-07)
const CAMERA_BANK_FACTOR := 0.5  ## a câmera acompanha só metade da inclinação da parede
const FOV_MIN := 72.0
const FOV_MAX := 95.0


func setup(track: RingTrack, source: Node, start_s: float, start_x: float) -> void:
	if stats == null:
		stats = BikeStats.new()
	sim = BikeSim.new(stats, track)
	sim.s = start_s
	sim.x = start_x
	intent_source = source
	_apply_transform()


func _ready() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	camera.near = 0.05
	camera.far = 600.0
	camera.fov = FOV_MIN
	add_child(camera)
	camera.make_current()
	_build_view_model()


func _physics_process(delta: float) -> void:
	if sim == null or intent_source == null:
		return
	var intent: BikeIntent = intent_source.call("get_intent")
	sim.step(intent, delta)
	sync_visuals(delta)


## Atualiza o visual; com dt ≤ 0 encaixa direto no estado da simulação.
func sync_visuals(dt: float) -> void:
	_visual_lean = sim.lean if dt <= 0.0 else lerpf(_visual_lean, sim.lean, 1.0 - exp(-VISUAL_LEAN_RATE * dt))
	_apply_transform()


func _apply_transform() -> void:
	if sim == null:
		return
	var forward := sim.forward_vector()
	var up := sim.track.surface_normal(sim.s, sim.x)
	var look := Basis.looking_at(forward, up)
	var lean := _visual_lean  # positivo em volta de forward baixa o lado direito
	global_transform = Transform3D(look.rotated(forward, lean), sim.track.to_world(sim.s, sim.x))
	if camera != null:
		# A câmera acompanha 80% da inclinação da moto (R-07) e metade da da parede (R-05).
		var bank_roll := Vector3.UP.signed_angle_to(up, forward)
		camera.rotation = Vector3(0.0, 0.0, lean * (1.0 - CAMERA_LEAN_FOLLOW) + bank_roll * (1.0 - CAMERA_BANK_FACTOR))
		camera.fov = lerpf(FOV_MIN, FOV_MAX, clampf(sim.speed / sim.stats.max_speed, 0.0, 1.2))


func _build_view_model() -> void:
	var dark := _material(Color(0.12, 0.12, 0.16))
	var glove := _material(Color(0.69, 0.13, 0.15))
	var metal := _material(Color(0.62, 0.6, 0.68))
	var tip := _material(Color(1.0, 0.96, 0.8))
	var fairing := _material(Color(0.55, 0.1, 0.12))
	# Carenagem e guidão (presos à câmera para ficarem sempre no quadro).
	_box(Vector3(0.0, -0.62, -0.75), Vector3(0.55, 0.18, 0.7), fairing)
	_box(Vector3(0.0, -0.42, -0.62), Vector3(0.78, 0.035, 0.035), dark)
	# Mão direita no guidão (ADR-20).
	_box(Vector3(0.33, -0.4, -0.6), Vector3(0.09, 0.08, 0.11), glove)
	# Braço esquerdo e lança apoiada sob o braço, apontando à frente e um pouco para o centro.
	_box(Vector3(-0.32, -0.38, -0.42), Vector3(0.09, 0.08, 0.3), glove)
	var lance := Node3D.new()
	lance.position = Vector3(-0.34, -0.36, -0.45)
	lance.rotation = Vector3(deg_to_rad(3.0), deg_to_rad(2.0), 0.0)
	camera.add_child(lance)
	_cylinder(lance, Vector3(0.0, 0.0, -2.2), 0.035, 4.4, metal)
	_cylinder(lance, Vector3(0.0, 0.0, -4.55), 0.05, 0.3, tip)
	_cylinder(lance, Vector3(0.0, 0.0, -0.35), 0.055, 0.12, dark)  # guarda da mão


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(node)


func _cylinder(parent: Node3D, at: Vector3, radius: float, height: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation.x = PI / 2.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
