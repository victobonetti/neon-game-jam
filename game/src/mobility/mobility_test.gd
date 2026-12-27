extends Node3D
## NOVA MOBILIDADE TEST (ADR-179): um campo aberto para comparar jeitos de a moto andar. Separado do jogo: não há
## árbitro, rivais, cartas nem rede, e a moto é a `MobilitySim`, não a `BikeSim`. Do jogo vem só o desenho.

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
var panel: Control  ## a página aberta por cima: ajustes ou PvP
var net := MobilityNet.new()
var camera := Camera3D.new()
var look := Vector2(0.0, -0.08)  ## guinada (+ = direita) e arfagem da câmera
var _follow := 0.0  ## rumo da moto que a câmera acompanha na direção pelo guidão
var _body := MobilityBike.new()
var _others := {}  ## lugar na sala → MobilityBike
var _mine := ""  ## o seu ajuste, guardado enquanto vale o da sala
var _down := false
var _tuner: Button
var _pvp: Button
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
	add_child(net)
	_wire()
	add_child(_body)
	_use_field(false)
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
	hud.net = net
	_tuner = _corner("AJUSTES", -86.0, open_panel)
	_pvp = _corner("PVP", -152.0, open_lobby)
	restart()


func _corner(text: String, x: float, action: Callable) -> Button:
	var b := MenuPage.button(text, 78.0 if x > -100.0 else 60.0, action)
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = x
	b.offset_right = x + b.custom_minimum_size.x
	b.offset_top = 8.0
	b.offset_bottom = 34.0
	_ui.add_child(b)
	return b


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
	if net.in_room() or i >= MobilityTune.NAMES.size():
		return
	tune.use(i)
	tune.store()
	hud.say(MobilityTune.NAMES[i])


func open_panel() -> void:
	if is_instance_valid(panel):
		return
	if net.in_room():
		open_lobby()  # na sala, a moto é a de todos
		return
	var page := MobilityPanel.new(tune)
	page.closed.connect(func() -> void:
		tune.store()
		touch.clear())
	page.left.connect(func() -> void:
		tune.store()
		get_tree().change_scene_to_file(MENU))
	_show_page(page)


func open_lobby() -> void:
	if is_instance_valid(panel):
		return
	var page := MobilityLobby.new(net, tune)
	page.closed.connect(touch.clear)
	page.left.connect(_leave_room)
	page.menu.connect(func() -> void: get_tree().change_scene_to_file(MENU))
	_show_page(page)


func _show_page(page: Control) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_captured = false
	touch.clear()
	panel = page
	_ui.add_child(page)


# --- PvP (ADR-181) -----------------------------------------------------------------------------------

## Troca o campo aberto pela arena, ou de volta.
func _use_field(arena: bool) -> void:
	if field.is_inside_tree():
		field.queue_free()
		remove_child(field)
	if field.arena != arena:
		field = MobilityField.new(arena)
	add_child(field)
	sim.walls = field.walls
	sim.bound = field.bound


func _wire() -> void:
	net.joined.connect(func() -> void:
		_mine = tune.code()
		tune.read(net.tune)
		if is_instance_valid(panel):
			panel.queue_free()
			panel = null
		_use_field(true)
		_tuner.visible = false
		restart()
		hud.say("SALA %s" % net.code))
	net.failed.connect(func(why: String) -> void:
		if _mine != "":
			_leave_room()
			hud.say(why))
	net.changed.connect(_seat_others)
	net.moved.connect(func(i: int, v: PackedFloat32Array) -> void:
		if _others.has(i):
			(_others[i] as MobilityBike).see(v, _now()))
	net.spawned.connect(func(i: int, at: Array) -> void:
		if i == net.you:
			_down = false
			sim.reset(Vector2(at[0], at[1]), at[2])
			look = Vector2(at[2], -0.08)
			_follow = at[2]
			hud.path.clear()
		elif _others.has(i):
			(_others[i] as MobilityBike).forget())
	net.hit.connect(func(i: int, by: int, _hp: int) -> void:
		if i == net.you:
			hud.hurt = 1.0
			Sfx.play(self, &"thud", -4.0, 1.2)
		elif by == net.you:
			hud.landed = 1.0
			Sfx.play(self, &"clang", -12.0, 1.4)
		if _others.has(i):
			(_others[i] as MobilityBike).model.call("flash", Color.WHITE))
	net.killed.connect(func(i: int, by: int) -> void:
		hud.tell("%s DERRUBOU %s" % [_nick(by), _nick(i)])
		var bike: MobilityBike = _body if i == net.you else _others.get(i)
		if bike != null:
			ImpactFx.burst(self, bike.center(), MobilityField.GOLD, 40, 11.0, 0.08, 0.9)
			Sfx.play_at(self, &"thud", bike.center(), 4.0, 0.7)
			bike.forget()
		if i == net.you:
			_down = true
			hud.say("VOCÊ CAIU"))
	net.ended.connect(func(winner: int) -> void:
		_down = true
		hud.say("VOCÊ VENCEU" if winner == net.you else "%s VENCEU" % _nick(winner)))
	net.shot.connect(func(i: int, to: Vector3) -> void:
		if _others.has(i) and (_others[i] as MobilityBike).visible:
			_beam((_others[i] as MobilityBike).muzzle(), to)
			(_others[i] as MobilityBike).model.call("gun_kick")
			Sfx.play_at(self, &"shot", (_others[i] as MobilityBike).center(), -4.0))


static func _now() -> float:
	return Time.get_ticks_usec() / 1e6


func _nick(i: int) -> String:
	return "VOCÊ" if i == net.you else str(net.players.get(i, {}).get("nick", "ALGUÉM"))


## Uma moto para cada um da sala, na cor do lugar.
func _seat_others() -> void:
	for i: int in _others.keys():
		if not net.players.has(i) or i == net.you:
			(_others[i] as Node).queue_free()
			_others.erase(i)
	for i: int in net.players:
		if i == net.you:
			continue
		if not _others.has(i):
			var bike := MobilityBike.new()
			add_child(bike)
			bike.build(tune.scheme == MobilityTune.HOVER, i)
			bike.name_tag.visible = true
			bike.visible = false
			_others[i] = bike
		(_others[i] as MobilityBike).name_tag.text = net.players[i].nick


func _leave_room() -> void:
	net.say({"m": "lab_leave"})
	net.drop()
	_seat_others()
	tune.read(_mine)
	_mine = ""
	_down = false
	_tuner.visible = true
	_use_field(false)
	restart()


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
				if not net.in_room():
					restart()
	elif event is InputEventKey and event.pressed and not event.is_echo():
		match (event as InputEventKey).physical_keycode:
			KEY_Q:
				_dash_now = true
			KEY_R:
				if not net.in_room():
					restart()
			KEY_P:
				open_lobby()
			KEY_T:
				_trail.visible = not _trail.visible
			KEY_1, KEY_2, KEY_3, KEY_4:
				use_profile((event as InputEventKey).physical_keycode - KEY_1)
			KEY_ESCAPE:
				open_panel()
				get_viewport().set_input_as_handled()


## O que as mãos pedem agora: x = D menos A, y = W menos S.
func _stick() -> Vector2:
	var keys := Vector2(float(_key(KEY_D, KEY_RIGHT)) - float(_key(KEY_A, KEY_LEFT)), float(_key(KEY_W, KEY_UP)) - float(_key(KEY_S, KEY_DOWN)))
	if keys != Vector2.ZERO:
		return keys if tune.scheme != MobilityTune.CAMERA else keys.limit_length(1.0)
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
	var idle := is_instance_valid(panel)
	if idle and not net.in_room():
		return  # sozinho, o campo para enquanto a página está aberta
	touch.hover = tune.scheme == MobilityTune.HOVER
	var turn := touch.take_look()
	look += Vector2(-turn.x, turn.y)
	var pad := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if pad.length() > 0.2 and not idle:
		look += pad * PAD_LOOK * delta
	look.x = wrapf(look.x, -PI, PI)
	look.y = clampf(look.y, -0.9, 0.6)
	var dash := _dash_now or touch.take_tap(&"dash")
	_dash_now = false
	if not _down:
		var slide := Input.is_physical_key_pressed(KEY_SPACE) or touch.holds(&"slide") or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
		ride(Vector2.ZERO if idle else _stick(), slide and not idle, dash and not idle, delta)
	field.step(delta)
	for i: int in _others:
		var bike: MobilityBike = _others[i]
		bike.visible = int(net.players[i].hp) > 0 and bike.follow(_now())
	_place()
	if net.in_room() and not _down:
		net.send_state(PackedFloat32Array([sim.pos.x, sim.pos.y, sim.yaw, sim.lean, sim.pitch, sim.vel.x, sim.vel.y, look.x, look.y]), delta)
	_fire_in -= delta
	var shoots := (captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or touch.holds(&"fire") or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.4
	if shoots and _fire_in <= 0.0 and not _down and not idle:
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
	elif tune.scheme != MobilityTune.BARS:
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
	_body.build(tune.scheme == MobilityTune.HOVER, maxi(0, net.you))
	_body.visible = not _down
	var sliding := sim.move == MobilitySim.Move.SLIDE or sim.move == MobilitySim.Move.SPIN
	_body.place(sim.pos, sim.yaw, sim.lean, sim.pitch, sim.speed(), 1.0 if sliding else clampf(absf(sim.slip()) - 0.25, 0.0, 1.0))
	var ratio := clampf(sim.speed() / sim.top(), 0.0, 1.0)
	var pivot := Vector3(sim.pos.x, EYE, sim.pos.y) + Basis(Vector3.UP, -look.x) * Vector3(SHOULDER, 0.0, 0.0)
	var way := _way()
	var back := tune.num(&"cam_back") + tune.num(&"cam_pull") * ratio
	if field.arena:
		back = maxf(1.2, field.clear(pivot, -way, back + 0.4) - 0.4)  # não entra nos blocos
	var at := pivot - way * back
	at.y = maxf(at.y, 0.35)
	camera.look_at_from_position(at, at + way)
	camera.fov = tune.num(&"fov") + tune.num(&"fov_open") * ratio
	_body.aim(_seen()[0])


func _way() -> Vector3:
	return Basis.from_euler(Vector3(look.y, -look.x, 0.0)) * Vector3.FORWARD


## O que a mira pega agora: [ponto, índice do alvo ou lugar do rival, ou −1].
func _seen() -> Array:
	var from := camera.global_position
	var skip := from.distance_to(_body.center()) + 0.3
	if not net.in_room():
		return field.aim(from, _way(), field.spots(), skip)
	var who: Array[int] = []
	var bodies: Array[Vector3] = []
	for i: int in _others:
		if (_others[i] as Node3D).visible:
			who.append(i)
			bodies.append((_others[i] as MobilityBike).center())
	var out := field.aim(from, _way(), bodies, skip)
	return [out[0], who[out[1]] if int(out[1]) >= 0 else -1]


func _fire() -> void:
	_fire_in = FIRE_EVERY
	var seen := _seen()
	var to: Vector3 = seen[0]
	_beam(_body.muzzle(), to)
	_body.model.call("gun_kick")
	Sfx.play(self, &"shot", -10.0)
	if net.in_room():
		net.fire(to, seen[1])
	elif int(seen[1]) >= 0:
		field.light(seen[1])
		hud.hits += 1
		hud.landed = 1.0
		Sfx.play(self, &"clang", -12.0, 1.4)


func _beam(from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) < 0.1:
		return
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
