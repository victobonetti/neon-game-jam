extends Node3D
## NOVA MOBILIDADE TEST (ADR-179): um campo aberto para comparar jeitos de a moto andar. Separado do jogo: não há
## árbitro, rivais, cartas nem rede, e a moto é a `MobilitySim`, não a `BikeSim`. Do jogo vem só o desenho.

const RivalModel := preload("res://src/characters/rival_model.gd")
const TreinoArena := preload("res://src/tracks/treino_arena.gd")
const MENU := "res://src/boot/boot.tscn"
const SENSITIVITY := 0.0024  ## rad por pixel, a mesma do jogo
const PAD_LOOK := 2.6  ## rad/s
const SUBSTEP := 1.0 / 120.0
const FIRE_EVERY := 0.16
const EYE := 1.5  ## m: a câmera olha por cima daqui
const SHOULDER := 0.55
const SETTLE := 0.15  ## s: o navegador manda um salto falso logo depois de prender o mouse
const PATH_EVERY := 1.0 / 30.0
const PATH_LONG := 110

var tune := MobilityTune.stored()
var sim := MobilitySim.new(tune)
var field := MobilityField.new()
var hud := MobilityHud.new()
var touch := MobilityTouch.new()
var panel: MobilityPanel
var camera := Camera3D.new()
var look := Vector2(0.0, -0.08)  ## guinada (+ = direita) e arfagem da câmera
var _follow := 0.0  ## rumo da moto que a câmera acompanha na direção pelo guidão
var _body := Node3D.new()
var _model: Node3D
var _dummy: BikeSim  ## só leva a inclinação e a derrapagem para o desenho
var _ui := CanvasLayer.new()
var _trail := MeshInstance3D.new()
var _trail_mesh := ArrayMesh.new()
var _trail_points := PackedVector3Array()
var _trail_colors := PackedColorArray()
var _shots: Array[MeshInstance3D] = []
var _dash_now := false
var _fire_in := 0.0
var _path_in := 0.0
var _captured_at := -1.0
var _captured := false
var _entry := 0.0  ## m/s ao começar a manobra
var _started := -1.0  ## s desde que arrancou do zero (−1: não está medindo)


func _ready() -> void:
	Music.set("slow_wanted", false)
	TreinoArena.make_environment(self)
	add_child(RenderQuality.new())
	add_child(field)
	sim.walls = field.walls
	sim.bound = MobilityField.BOUND
	add_child(_body)
	_dummy = BikeSim.new(BikeStats.new(), RingTrack.new())
	_model = RivalModel.new()
	_model.set("palette", RiderOutside.PALETTE)
	_model.set("sim", _dummy)
	_body.add_child(_model)
	_trail.mesh = _trail_mesh
	_trail.material_override = MobilityField._flat(true)
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	camera.far = 1400.0
	add_child(camera)
	camera.make_current()
	add_child(_ui)
	hud.sim = sim
	_ui.add_child(hud)
	_ui.add_child(touch)
	var tuner := MenuPage.button("AJUSTES", 78.0, open_panel)
	tuner.focus_mode = Control.FOCUS_NONE
	tuner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tuner.offset_left = -86.0
	tuner.offset_right = -8.0
	tuner.offset_top = 8.0
	tuner.offset_bottom = 34.0
	_ui.add_child(tuner)
	restart()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func restart() -> void:
	sim.reset(Vector2.ZERO, 0.0)
	look = Vector2(0.0, -0.08)
	_follow = 0.0
	hud.path.clear()
	hud.bumps = 0
	hud.hits = 0
	_started = -1.0
	_place()


func use_profile(i: int) -> void:
	tune.use(i)
	tune.store()
	hud.say(MobilityTune.NAMES[i])


func open_panel() -> void:
	if is_instance_valid(panel):
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_captured = false
	touch.clear()
	panel = MobilityPanel.new(tune)
	panel.closed.connect(func() -> void:
		tune.store()
		touch.clear())
	panel.left.connect(func() -> void:
		tune.store()
		get_tree().change_scene_to_file(MENU))
	_ui.add_child(panel)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		open_panel()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(panel):
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		var by := (event as InputEventMouseMotion).relative
		if Time.get_ticks_msec() / 1000.0 - _captured_at > SETTLE and by.length() < 250.0:
			look += Vector2(by.x, -by.y) * SENSITIVITY
	elif event is InputEventMouseButton and event.pressed and not captured and event.device != InputEvent.DEVICE_ID_EMULATION:
		MobileMode.note_touch(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_captured_at = Time.get_ticks_msec() / 1000.0
		_fire_in = 0.25
	elif event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_X:
				_dash_now = true
			JOY_BUTTON_START:
				open_panel()
			JOY_BUTTON_BACK:
				restart()
	elif event is InputEventKey and event.pressed and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_Q:
				_dash_now = true
			KEY_R:
				restart()
			KEY_T:
				_trail.visible = not _trail.visible
			KEY_1, KEY_2, KEY_3:
				use_profile((event as InputEventKey).physical_keycode - KEY_1)
			KEY_ESCAPE:
				open_panel()
				get_viewport().set_input_as_handled()


## O que as mãos pedem agora: x = D menos A, y = W menos S.
func _stick() -> Vector2:
	var keys := Vector2(float(_key(KEY_D, KEY_RIGHT)) - float(_key(KEY_A, KEY_LEFT)), float(_key(KEY_W, KEY_UP)) - float(_key(KEY_S, KEY_DOWN)))
	if keys != Vector2.ZERO:
		return keys if tune.scheme == MobilityTune.BARS else keys.limit_length(1.0)
	if touch.stick != Vector2.ZERO:
		return touch.stick
	var pad := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	return pad if pad.length() > 0.2 else Vector2.ZERO


static func _key(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _captured and not captured and not is_instance_valid(panel):
		open_panel()  # no navegador, o Esc solta o mouse sem avisar o jogo
	_captured = captured
	hud.free = not captured and not MobileMode.active()
	if is_instance_valid(panel):
		return
	var turn := touch.take_look()
	look += Vector2(-turn.x, turn.y)
	var pad := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if pad.length() > 0.2:
		look += pad * PAD_LOOK * delta
	look.x = wrapf(look.x, -PI, PI)
	look.y = clampf(look.y, -0.9, 0.6)
	ride(_stick(), Input.is_physical_key_pressed(KEY_SPACE) or touch.holds(&"slide") or Input.is_joy_button_pressed(0, JOY_BUTTON_A), _dash_now or touch.take_tap(&"dash"), delta)
	_dash_now = false
	field.step(delta)
	_place()
	_fire_in -= delta
	var shoots := (captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or touch.holds(&"fire") or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.4
	if shoots and _fire_in <= 0.0:
		_fire()
	for s in _shots:
		s.visible = s.visible and s.get_meta(&"until") > Time.get_ticks_msec()


## Um quadro de pilotagem, em passos curtos e iguais.
func ride(stick: Vector2, slide: bool, dash: bool, delta: float) -> void:
	var n := maxi(1, ceili(delta / SUBSTEP - 0.01))
	for i in n:
		var was := sim.speed()
		sim.step(stick, look.x, slide, dash and i == 0, delta / n)
		_tell(was, delta / n)
	if tune.scheme == MobilityTune.BARS and sim.move != MobilitySim.Move.SLIDE:
		var goal := lerp_angle(_follow, sim.yaw, 1.0 - exp(-9.0 * delta))
		look.x += wrapf(goal - _follow, -PI, PI)
		_follow = goal
	elif tune.scheme == MobilityTune.CAMERA:
		_follow = sim.yaw
	_path_in -= delta
	if _path_in <= 0.0:
		_path_in = PATH_EVERY
		hud.path.append(Vector3(sim.pos.x, sim.pos.y, sim.yaw))
		if hud.path.size() > PATH_LONG:
			hud.path.pop_front()
		if _trail.visible:
			_draw_trail()


## Sons e medidas do que acabou de acontecer.
func _tell(was: float, dt: float) -> void:
	if was < 0.5 and sim.gas > 0.5 and _started < 0.0:
		_started = 0.0
	if _started >= 0.0:
		_started += dt
		if sim.gas < 0.5 or sim.move != MobilitySim.Move.NONE:
			_started = INF
		elif _started >= 1.0 and _started < INF:
			hud.say("ARRANCADA: %d km/h em 1 s" % roundi(sim.speed() * 3.6))
			_started = INF
		if _started == INF and sim.speed() < 0.5:
			_started = -1.0
	for e in sim.events:
		match e:
			&"dash":
				Sfx.play(self, &"whoosh", -6.0, 1.3)
				hud.say("IMPULSO")
			&"slide":
				_entry = was
				Sfx.play(self, &"skid", -8.0, 1.2)
			&"spin":
				Sfx.play(self, &"skid", -5.0, 0.9)
			&"move_end":
				if sim.ended != MobilitySim.Move.DASH:
					hud.say(("%s: %.2f s, sobrou %d%% da velocidade" % ["CAVALO DE PAU" if sim.ended == MobilitySim.Move.SPIN else "SLIDE", sim.move_t, roundi(sim.speed() / maxf(_entry, 0.1) * 100.0)]).replace(".", ","))
			&"wall":
				hud.bumps += 1
				Sfx.play(self, &"thud", -6.0)
			&"empty":
				hud.say("SEM ENERGIA")


func _place() -> void:
	var up := Basis(Vector3.UP, -sim.yaw)
	var tilt := up * Basis(Vector3.FORWARD, sim.lean)
	var rear := Vector3(0.0, 0.0, 0.72)
	var lift := Basis(Vector3.RIGHT, sim.pitch)
	_body.transform = Transform3D(tilt, Vector3(sim.pos.x, 0.0, sim.pos.y)) * Transform3D(lift, rear - lift * rear)
	_dummy.speed = sim.speed()
	_dummy.lean = sim.lean
	_dummy.slide = 1.0 if sim.move == MobilitySim.Move.SLIDE or sim.move == MobilitySim.Move.SPIN else clampf(absf(sim.slip()) - 0.25, 0.0, 1.0)
	var ratio := clampf(sim.speed() / sim.top(), 0.0, 1.0)
	var pivot := Vector3(sim.pos.x, EYE, sim.pos.y) + Basis(Vector3.UP, -look.x) * Vector3(SHOULDER, 0.0, 0.0)
	var way := _way()
	var at := pivot - way * (tune.num(&"cam_back") + tune.num(&"cam_pull") * ratio)
	at.y = maxf(at.y, 0.35)
	camera.look_at_from_position(at, at + way)
	camera.fov = tune.num(&"fov") + tune.num(&"fov_open") * ratio
	var aim: Vector3 = field.aim(at, way)[0]
	_model.call("show_gun", true, _body.global_basis.inverse() * (aim - _body.global_position - Vector3.UP * 1.2))
	_model.call("look_toward", aim)


func _way() -> Vector3:
	return Basis.from_euler(Vector3(look.y, -look.x, 0.0)) * Vector3.FORWARD


func _fire() -> void:
	_fire_in = FIRE_EVERY
	var seen := field.aim(camera.global_position, _way())
	var to: Vector3 = seen[0]
	var from := _body.global_transform * Vector3(-0.45, 1.25, -0.7)
	var beam: MeshInstance3D = null
	for s in _shots:
		if not s.visible:
			beam = s
	if beam == null:
		beam = MeshInstance3D.new()
		beam.mesh = BoxMesh.new()
		beam.material_override = MobilityField._flat(false, MobilityField.GOLD)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		_shots.append(beam)
	beam.look_at_from_position((from + to) * 0.5, to)
	beam.scale = Vector3(0.03, 0.03, from.distance_to(to))
	beam.visible = true
	beam.set_meta(&"until", Time.get_ticks_msec() + 60)
	_model.call("gun_kick")
	Sfx.play(self, &"shot", -10.0)
	if int(seen[1]) >= 0:
		field.light(seen[1])
		hud.hits += 1
		Sfx.play(self, &"clang", -12.0, 1.4)


## No chão: a faixa dourada por onde ela andou e riscos creme para onde o nariz apontava.
func _draw_trail() -> void:
	_trail_mesh.clear_surfaces()
	var path := hud.path
	if path.size() < 3:
		return
	_trail_points.clear()
	_trail_colors.clear()
	for i in path.size() - 1:
		var a := Vector2(path[i].x, path[i].y)
		var b := Vector2(path[i + 1].x, path[i + 1].y)
		if a.distance_to(b) > 0.02:
			_strip(a, b, 0.09, Color(MobilityField.GOLD.darkened(0.6 * (1.0 - float(i) / path.size()))))
		if i % 5 == 0:
			_strip(a, a + MobilitySim.dir(path[i].z) * 2.0, 0.05, MobilityField.CREAM.darkened(0.25))
	if _trail_points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _trail_points
	arrays[Mesh.ARRAY_COLOR] = _trail_colors
	_trail_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _strip(a: Vector2, b: Vector2, half: float, color: Color) -> void:
	var side := (b - a).normalized().orthogonal() * half
	for p: Vector2 in [a - side, a + side, b - side, b - side, a + side, b + side]:
		_trail_colors.append(color)
		_trail_points.append(Vector3(p.x, 0.04, p.y))
