class_name WeaponShowcase
extends TextureRect
## A arma de verdade em 3D dentro de uma tela (ADR-101): o mesmo modelo que vai na mão, num mundinho
## próprio com duas luzes. Balança sozinha; `turn` gira com o dedo ou o mouse. `still` desenha um
## quadro só e para: serve de miniatura e não custa mais nada.

const FOV := 26.0
const MAX_SCALE := 3.0
const MAX_SCALE_TOUCH := 2.0
const SWING := 0.42  ## rad do balanço
const PITCH := 0.24
const RETURN_AFTER := 1.6  ## s parado até voltar a balançar sozinha

## id → modelo; `yaw`/`roll` de partida, `twist`: giro no próprio eixo, `zoom`, `box`: a caixa quando medir
## as peças não serve (o machado nasce apagado) e `set`: o que mudar no modelo antes de montar.
const MODELS := {
	&"lanca": {"path": "res://src/joust/lance_model.gd", "set": {"shaft_end": 1.3}, "yaw": 0.35, "roll": 0.42},
	&"bastao": {"path": "res://src/weapons/bat_model.gd", "set": {"length": 1.7}, "yaw": 0.35, "roll": 0.42},
	&"espada": {"path": "res://src/weapons/sword_model.gd", "set": {"length": 1.25}, "yaw": 0.35, "roll": 0.42},
	&"machado": {"path": "res://src/weapons/void_axe_model.gd", "set": {"lit": 0.02}, "yaw": 0.25, "roll": 0.34, "twist": 1.35, "zoom": 0.72, "box": AABB(Vector3(-0.1, -0.1, -3.2), Vector3(1.0, 0.2, 1.7))},
	&"escudo": {"path": "res://src/weapons/knuckle_model.gd", "set": {"demo": true}, "yaw": 0.75, "roll": 0.05},
	&"pistola": {"path": "res://src/weapons/gun_model.gd", "yaw": 0.4, "roll": 0.12, "zoom": 0.86},
	&"escopeta": {"path": "res://src/weapons/shotgun_model.gd", "yaw": 0.4, "roll": 0.16},
	&"rastro": {"path": "res://src/weapons/torch_model.gd", "yaw": 0.4, "roll": 0.12, "zoom": 0.9},
	&"metralhadora": {"path": "res://src/weapons/machine_gun_model.gd", "yaw": 0.4, "roll": 0.12, "zoom": 1.2},
	&"bazuca": {"path": "res://src/weapons/bazooka_model.gd", "yaw": 0.4, "roll": 0.16, "zoom": 0.92},
	&"nuke": {"path": "res://src/weapons/nuke_box_model.gd", "yaw": 0.7, "roll": 0.0, "pitch": 0.5},
	&"granada": {"path": "res://src/weapons/flash_model.gd", "set": {"flying": true}, "yaw": 0.6, "roll": 0.0, "pitch": 0.6},
	&"besta": {"path": "res://src/weapons/crossbow_model.gd", "set": {"pull": 1.0}, "yaw": 0.55, "roll": 0.12, "pitch": 0.55, "zoom": 1.2},
	&"drone": {"path": "res://src/weapons/drone_model.gd", "yaw": 4.0, "roll": 0.0, "pitch": 0.45, "zoom": 1.0},
}

var id: StringName
var still := false
var parts := 0  ## a evolução do drone que se quer mostrar (ADR-146)
var flash_kind := FlashKind.LIGHT  ## o tipo da granada (ADR-158)
var wait := 0  ## quadros até montar: várias na mesma tela entram uma por quadro, sem engasgo
var _view: SubViewport
var _pivot: Node3D
var _t := randf() * TAU
var _yaw := 0.0
var _pitch := 0.0
var _idle := RETURN_AFTER
var _last_usec := 0


static func make(weapon: StringName, p_still: bool = false) -> WeaponShowcase:
	var s := WeaponShowcase.new()
	s.id = weapon
	s.still = p_still
	return s


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	_last_usec = Time.get_ticks_usec()
	if wait <= 0:
		_open()


func _open() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X if still or not MobileMode.active() else Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_build()
	texture = _view.get_texture()
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _build() -> void:
	var data := _shape()
	var tint := _tint()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.95)
	env.ambient_light_energy = 1.3
	var world := WorldEnvironment.new()
	world.environment = env
	_view.add_child(world)
	# Luz creme de frente, por cima, e um contraluz na cor da arma que recorta a borda.
	for lamp: Array in [[Vector3(-0.5, 0.8, 1.0), TitleLogo.CREAM, 2.6], [Vector3(0.7, 0.35, -0.8), tint.lerp(Color.WHITE, 0.25), 4.0]]:
		var light := DirectionalLight3D.new()
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		_view.add_child(light)
		light.look_at_from_position(lamp[0], Vector3.ZERO)
	_pivot = Node3D.new()
	_view.add_child(_pivot)
	var model := _model()
	# A arma aponta para −Z: aqui ela deita de lado, com o cano para a direita.
	var frame := Node3D.new()
	frame.basis = Basis(Vector3.BACK, float(data.roll)) * Basis(Vector3.UP, -PI * 0.5)
	_pivot.add_child(frame)
	var twist := Node3D.new()  # gira no próprio cano: o machado mostra a meia-lua de frente
	twist.rotation.z = float(data.get("twist", 0.0))
	frame.add_child(twist)
	twist.add_child(model)
	var box: AABB = data.box if data.has("box") else bounds(model)
	model.position = -box.get_center()
	var camera := Camera3D.new()
	camera.fov = FOV
	camera.near = 0.01
	camera.far = 60.0
	_view.add_child(camera)
	camera.current = true
	camera.set_meta(&"box", box)
	_pose()


## O que muda para mostrar outra coisa que não uma arma (BikeShowcase).
func _shape() -> Dictionary:
	return MODELS[id]


func _tint() -> Color:
	return WeaponCatalog.color_of(id)


func _model() -> Node3D:
	var data := _shape()
	var model: Node3D = (load(data.path) as GDScript).new()
	for field: String in data.get("set", {}):
		model.set(field, data.set[field])
	if id == WeaponCatalog.DRONE:
		model.set("parts", parts)
	elif id == WeaponCatalog.FLASH:
		model.set("kind", flash_kind)
	return model


## A caixa das peças à vista, no espaço do modelo.
static func bounds(model: Node3D) -> AABB:
	var out := AABB()
	var any := false
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.top_level or not part.visible or part.mesh == null:
			continue
		var xf := part.transform
		var up := part.get_parent()
		var hidden := false
		while up != model:
			hidden = hidden or up is MuzzleFlash or (up is Node3D and not (up as Node3D).visible)
			if up is Node3D:
				xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var b := xf * part.get_aabb()
		if hidden or b.size.length() > 12.0:
			continue
		out = out.merge(b) if any else b
		any = true
	return out


## Tamanho em pixels de verdade, e a câmera na distância em que a arma cabe.
func _fit() -> void:
	if _view == null or size.x < 2.0 or size.y < 2.0:
		return
	var k := clampf(get_viewport().get_screen_transform().get_scale().x * get_global_transform().get_scale().x, 1.0, MAX_SCALE_TOUCH if MobileMode.active() else MAX_SCALE)
	_view.size = Vector2i((size * k).round())
	var camera := _view.get_camera_3d()
	var box: AABB = camera.get_meta(&"box")
	var roll := float(_shape().roll)
	var wide := absf(cos(roll)) * box.size.z + absf(sin(roll)) * box.size.y + box.size.x * 0.4
	var high := absf(sin(roll)) * box.size.z + absf(cos(roll)) * box.size.y + box.size.x * 0.3
	var tall := maxf(high, wide * size.y / size.x) * 0.98 / float(_shape().get("zoom", 1.0))
	if id == WeaponCatalog.DRONE:  # o tamanho conta: o micro ocupa menos do palco
		tall /= lerpf(0.62, 1.12, float(DroneForm.level(parts) - 1) / (DroneForm.TOP - 1))
	camera.position = Vector3(0, 0, tall * 0.5 / tan(deg_to_rad(FOV * 0.5)) + box.size.x * 0.5)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_WHEN_VISIBLE


## Arrasto: a arma acompanha.
func turn(by: Vector2) -> void:
	if _pivot == null:
		return
	_yaw += by.x * 0.02
	_pitch = clampf(_pitch + by.y * 0.014, -1.2, 1.2)
	_idle = 0.0
	_pose()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()  # a luta pode ter deixado o tempo devagar
	var dt := clampf((now - _last_usec) / 1e6, 0.0, 0.1)
	_last_usec = now
	if _view == null:
		wait -= 1
		if wait <= 0:
			_open()
		return
	if still:
		return
	_idle += dt
	if _idle > RETURN_AFTER:
		_t += dt * 0.9
		var ease_back := 1.0 - exp(-3.0 * dt)
		_yaw = lerpf(_yaw, roundf(_yaw / TAU) * TAU, ease_back)
		_pitch = lerpf(_pitch, 0.0, ease_back)
	_pose()


func _pose() -> void:
	var data := _shape()
	var sway := 0.0 if still else sin(_t) * SWING
	_pivot.basis = Basis(Vector3.RIGHT, float(data.get("pitch", PITCH)) + _pitch) * Basis(Vector3.UP, float(data.yaw) + sway + _yaw)
