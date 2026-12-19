extends Node3D
## Moto do jogador em primeira pessoa (ADR-21, ADR-24, ADR-20).
## Avança a simulação pura (BikeSim) no tick de física e posiciona câmera e view model.
## O view model é um placeholder cinza: guidão, mão direita no guidão, lança na mão esquerda.

const CockpitModel := preload("res://src/vehicle/bike_cockpit_model.gd")
const RiderArmsModel := preload("res://src/characters/rider_arms_model.gd")
const LanceModel := preload("res://src/joust/lance_model.gd")
const ShieldAura := preload("res://src/fx/shield_aura.gd")
const LANCE_RAISED := deg_to_rad(20.0)  ## fora do ataque a lança fica erguida (ADR-17, ADR-19)

@export var stats: BikeStats

var sim: BikeSim
var intent_source: Node
var camera: Camera3D
var _visual_lean := 0.0
var _lance_pivot: Node3D
var _lance_rest := Basis.IDENTITY
var _sway := Vector2.ZERO  ## (arfagem, guinada) em rad
var _sway_velocity := Vector2.ZERO
var _sway_time := 0.0
var _last_heading := 0.0
var _last_speed := 0.0
var _lance: Node3D
var _aura: Node3D
var _aim := Vector2(LANCE_RAISED, 0.0)  ## (arfagem, guinada) da postura/mira, sem o balanço
var _aim_target := Vector2(LANCE_RAISED, 0.0)

const EYE_HEIGHT := 1.25
const EYE_FORWARD := 0.05  ## m: cabeça um pouco à frente do assento, sobre o tanque
const LANCE_SWAY_STIFFNESS := 90.0
const LANCE_SWAY_DAMPING := 11.0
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
	camera.position = Vector3(0.0, EYE_HEIGHT, EYE_FORWARD)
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
	_update_lance_sway(delta)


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


## View model (ADR-24, ADR-20): frente da moto, braços e lança presos à moto, não à câmera,
## para inclinarem com ela. A lança fica num pivô na mão esquerda e balança com inércia.
func _build_view_model() -> void:
	add_child(CockpitModel.new())
	var arms: Node3D = RiderArmsModel.new()
	add_child(arms)
	_lance_pivot = Node3D.new()
	_lance_pivot.name = "LancePivot"
	_lance_pivot.position = RiderArmsModel.LANCE_GRIP
	_lance_rest = Basis.looking_at(RiderArmsModel.LANCE_DIRECTION.normalized(), Vector3.UP)
	_lance_pivot.basis = _lance_rest
	add_child(_lance_pivot)
	_lance = LanceModel.new()
	_lance_pivot.add_child(_lance)
	_aura = ShieldAura.new()
	add_child(_aura)


## Postura de combate visível (ADR-17): ataque = lança baixada, vermelha e mirando o rival;
## escudo = aura ciano; nada = lança erguida. `aim_world`: peito do rival (ou null).
func show_combat(stance: int, aim_world: Variant) -> void:
	var attacking := stance == EncounterResolver.Stance.ATTACK
	_lance.call("set_attacking", attacking)
	_aura.call("set_active", stance == EncounterResolver.Stance.SHIELD)
	_aim_target = Vector2(LANCE_RAISED, 0.0)
	if attacking:
		_aim_target = Vector2(0.0, 0.0)
		if aim_world is Vector3:
			# Mira automática no rival que vem de frente, dentro de um cone (ADR-17).
			var local := _lance_rest.inverse() * (to_local(aim_world) - RiderArmsModel.LANCE_GRIP)
			var yaw := clampf(atan2(-local.x, -local.z), -0.3, 0.3)
			var pitch := clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.15, 0.15)
			_aim_target = Vector2(pitch, yaw)


## Balanço da lança: mola amortecida movida pela curva (guinada), aceleração (arfagem)
## e um tremor leve com a velocidade. A ponta atrasa um pouco em relação à moto.
func _update_lance_sway(dt: float) -> void:
	if _lance_pivot == null or sim == null or dt <= 0.0:
		return
	var yaw_rate := (sim.heading - _last_heading) / dt
	var accel := (sim.speed - _last_speed) / dt
	_last_heading = sim.heading
	_last_speed = sim.speed
	var ratio := clampf(sim.speed / sim.stats.max_speed, 0.0, 1.0)
	_sway_time += dt
	var target := Vector2(
		clampf(-accel * 0.004, -0.05, 0.05) + sin(_sway_time * 23.0) * 0.004 * ratio,
		clampf(yaw_rate * 0.05, -0.06, 0.06) + sin(_sway_time * 17.0 + 1.3) * 0.003 * ratio)
	var force := (target - _sway) * LANCE_SWAY_STIFFNESS - _sway_velocity * LANCE_SWAY_DAMPING
	_sway_velocity += force * dt
	_sway += _sway_velocity * dt
	_aim = _aim.lerp(_aim_target, 1.0 - exp(-8.0 * dt))
	var angles := _aim + _sway
	_lance_pivot.basis = _lance_rest * Basis.from_euler(Vector3(angles.x, angles.y, 0.0))
