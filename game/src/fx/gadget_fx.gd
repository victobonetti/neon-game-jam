class_name GadgetFx
extends Node3D
## Granadas de luz no ar, estouros, drones e os tiros deles (ADR-142), lidos do árbitro. Um nó de cada já
## nasce pronto, para o aquecimento desenhar antes do primeiro uso.

const FLASH_SIZE := 4.0  ## × a da mão: uma bola de 9 cm não se vê a 60 m
const MINE := Color(0.1, 0.85, 1.0)
const THEIRS := Color(1.0, 0.13, 0.1)
const SHOT_TIME := 0.09
const HUNTER_SIZE := 1.6  ## × o tamanho, só na tela de quem ele persegue (ADR-178)
const GLOW := 1.7  ## m de lado do clarão atrás dele

var referee: Node
var _cans: Array[FlashModel] = []
var _trails: Array[FlashTrail] = []  ## um por granada no ar
var _drones: Dictionary = {}  ## dono → os modelos dele, já na forma certa (ADR-146); −1 = só para o aquecimento
var _beams: Array[MeshInstance3D] = []  ## um por tiro no ar
var _beam_left: Array[float] = []
var _holes: Array[BlackHoleFx] = []
var _hops := {}  ## id da granada → batidas que já soaram
var _wrecks: Array[Dictionary] = []
var _dazed: Array[DazedFx] = []  ## um por lutador que já ficou cego; o primeiro nasce para o aquecimento
var _hum: Dictionary = {}  ## id do drone → s até o próximo zumbido
var _time := 0.0
var _beam_mat: ShaderMaterial
var _glows: Array[MeshInstance3D] = []  ## um por drone atrás de você


func _ready() -> void:
	top_level = true
	_beam_mat = ImpactFx.sprite_material(ImpactFx.Look.SPARK, THEIRS, false)
	_can()
	_drone(0, 0)
	_drone(-1, 0)
	_beam()
	_glow()
	_hole()
	_daze()
	if referee == null:
		return
	referee.connect("flash_burst", _on_burst)
	referee.connect("blinded", _on_blinded)
	referee.connect("hole_opened", _on_hole)
	referee.connect("perk_fired", _on_perk)
	referee.connect("drone_locked", _on_locked)
	referee.connect("drone_shot", _on_shot)
	referee.connect("drone_struck", _on_struck)
	referee.connect("drone_down", _on_down)


func _can() -> FlashModel:
	var node := FlashModel.new()
	node.flying = true
	node.scale = Vector3.ONE * FLASH_SIZE
	node.visible = false
	add_child(node)
	_cans.append(node)
	var trail := FlashTrail.new()
	trail.visible = false
	add_child(trail)
	_trails.append(trail)
	return node


func _hole() -> BlackHoleFx:
	var node := BlackHoleFx.new()
	node.visible = false
	add_child(node)
	_holes.append(node)
	return node


func _daze() -> DazedFx:
	var node := DazedFx.new()
	node.visible = false
	add_child(node)
	_dazed.append(node)
	return node


func _drone(owner: int, parts: int) -> DroneModel:
	var node := _new_drone(owner, parts)
	node.visible = false
	if not _drones.has(owner):
		_drones[owner] = []
	(_drones[owner] as Array).append(node)
	return node


func _new_drone(owner: int, parts: int) -> DroneModel:
	var node := DroneModel.new()
	node.eye = MINE if _is_mine(owner) else THEIRS
	node.parts = parts
	node.scale = Vector3.ONE * DroneForm.FLY_SIZE[DroneForm.level(parts) - 1]
	add_child(node)
	return node


## O clarão vermelho que recorta o drone do fundo, em qualquer mapa.
func _glow() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if _glows.is_empty():
		var fade := Gradient.new()
		fade.set_color(0, Color(THEIRS, 0.85))
		fade.set_color(1, Color(THEIRS, 0.0))
		fade.add_point(0.35, Color(THEIRS, 0.6))
		var disc := GradientTexture2D.new()
		disc.gradient = fade
		disc.width = 64
		disc.height = 64
		disc.fill = GradientTexture2D.FILL_RADIAL
		disc.fill_from = Vector2(0.5, 0.5)
		disc.fill_to = Vector2(1.0, 0.5)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.disable_fog = true
		mat.albedo_texture = disc
		var quad := QuadMesh.new()
		quad.size = Vector2(GLOW, GLOW)
		quad.material = mat
		node.mesh = quad
	else:
		node.mesh = _glows[0].mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	_glows.append(node)
	return node


func _is_mine(owner: int) -> bool:
	return owner == 0 or (owner > 0 and referee != null and referee.call("allied", 0, owner))


func _parts_of(owner: int) -> int:
	var fighter: Object = (referee.get("fighters") as Array)[owner]
	return (fighter.call("rules_for", WeaponCatalog.DRONE, referee.get("rules")) as JoustRules).drone_parts


func _flash_kind(owner: int) -> int:
	var fighter: Object = (referee.get("fighters") as Array)[owner]
	return (fighter.call("rules_for", WeaponCatalog.FLASH, referee.get("rules")) as JoustRules).flash_rest


func _beam() -> int:
	var m := MeshInstance3D.new()
	m.mesh = ImpactFx.spark_mesh(0.5, 1.0, THEIRS)
	m.material_override = _beam_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	_beams.append(m)
	_beam_left.append(0.0)
	return _beams.size() - 1


func _process(delta: float) -> void:
	_time += delta
	if referee == null:
		return
	var gadgets: Gadgets = referee.call("gadgets")
	if gadgets.flashes.is_empty():
		_hops.clear()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := camera.global_position if camera != null else Vector3.ZERO
	while _cans.size() < gadgets.flashes.size():
		_can()
	for i in _cans.size():
		_cans[i].visible = i < gadgets.flashes.size()
		_trails[i].visible = _cans[i].visible
		if not _cans[i].visible:
			_trails[i].clear()
		if _cans[i].visible:
			var g: Dictionary = gadgets.flashes[i]
			_cans[i].kind = _flash_kind(int(g.owner))
			_cans[i].dark = g.dark
			if int(g.hops) > int(_hops.get(g.id, 0)):  # o quique avisa que vai estourar
				Sfx.play_at(self, &"ricochet", g.pos, -3.0, 1.5)
				ImpactFx.streaks(self, g.pos, FlashKind.color_of(_cans[i].shown()), 8, 7.0, 0.15)
			_hops[g.id] = g.hops
			# Depois de bater ela incha e gira mais: vai estourar.
			var about := 1.0 + (0.35 + 0.15 * sin(_time * 70.0) if int(g.hops) > 0 else 0.0)
			_cans[i].global_transform = Transform3D(Basis.from_euler(Vector3(_time * 11.0 * about + i, _time * 5.0, 0.0)).scaled(Vector3.ONE * FLASH_SIZE * about), g.pos)
			_trails[i].step(g.pos, FlashKind.color_of(_cans[i].shown()), eye, delta)
	while _holes.size() < gadgets.holes.size():
		_hole()
	for i in _holes.size():
		var on := i < gadgets.holes.size()
		if on:
			var h: Dictionary = gadgets.holes[i]
			var track: RingTrack = (referee.get("fighters") as Array)[0].sim.track
			var q := track.project(h.pos)
			var growl := float(_hum.get(-1 - i, 0.0)) - delta if h.age > Gadgets.HOLE_WARN + 0.45 else 0.0
			if growl < 0.0:  # o ronco fica enquanto ele puxa
				growl = 0.45
				Sfx.play_at(self, &"hum", h.pos, 2.0, 0.4)
			_hum[-1 - i] = growl
			_holes[i].show_at(h.pos, track.surface_normal(q.x, clampf(q.y, -track.half_width, track.half_width)), h.age, gadgets.hole_power(int(h.owner)))
		elif _holes[i].visible:
			var at := _holes[i].global_position
			Sfx.play_at(self, &"hole_shut", at, 2.0)
			ImpactFx.star(self, at, FlashKind.color_of(FlashKind.DARK), 4.0, 0.2)
			ImpactFx.light_flash(self, at, FlashKind.color_of(FlashKind.DARK), 8.0, 16.0, 0.2)
		_holes[i].visible = on
	_show_dazed()
	var used := {}
	var lit := 0
	for d in gadgets.drones:
		var owner := int(d.owner)
		var pool: Array = _drones.get(owner, [])
		var k: int = used.get(owner, 0)
		used[owner] = k + 1
		var node: DroneModel = pool[k] if k < pool.size() else _drone(owner, _parts_of(owner))
		if not node.visible:
			node.parts = _parts_of(owner)
			node.visible = true
		node.scale = Vector3.ONE * _size_of(d, node.parts)
		_place(node, d)
		if int(d.target) == 0:
			var glow := _glows[lit] if lit < _glows.size() else _glow()
			lit += 1
			var at: Vector3 = d.pos
			glow.global_position = at + (at - eye).normalized() * 0.35  # atrás dele: o casco fica recortado na frente
			glow.scale = Vector3.ONE * (1.0 + 0.12 * sin(_time * 14.0))
			glow.visible = true
		_buzz(d, delta)
	for owner: int in _drones:
		for k in range(int(used.get(owner, 0)), (_drones[owner] as Array).size()):
			(_drones[owner][k] as Node3D).visible = false
	for i in range(lit, _glows.size()):
		_glows[i].visible = false
	for i in _beams.size():
		_beam_left[i] -= delta
		_beams[i].visible = _beam_left[i] > 0.0
	_step_wrecks(delta)


## O clarão fica na cabeça de quem não enxerga, até o fim da cegueira (ADR-156). Na sua não: você vê a tela branca.
func _show_dazed() -> void:
	var fighters: Array = referee.get("fighters")
	var clock: float = referee.get("clock")
	var k := 0
	for i in range(1, fighters.size()):
		var f: Object = fighters[i]
		var node: Node3D = f.get("node")
		if f.get("down") or not f.call("blinded", clock) or not is_instance_valid(node):
			continue
		if k >= _dazed.size():
			_daze()
		var model := node.get("model") as Node3D
		var at: Vector3
		if model != null and model.has_method("helmet_at"):
			at = model.call("helmet_at")
		else:
			at = (node.global_transform if node.is_inside_tree() else node.transform) * HitZones.HELMET_CENTER
		_dazed[k].show_at(at, clampf((float(f.get("blind_until")) - clock) / maxf(0.1, float(f.get("blind_total"))), 0.0, 1.0), _time)
		k += 1
	for j in range(k, _dazed.size()):
		_dazed[j].visible = false


func _size_of(d: Dictionary, parts: int) -> float:
	return DroneForm.FLY_SIZE[DroneForm.level(parts) - 1] * (HUNTER_SIZE if int(d.target) == 0 else 1.0)


## Inclina para onde vai e balança um pouco.
func _place(node: Node3D, d: Dictionary) -> void:
	var up: Vector3 = d.up
	var dir: Vector3 = d.dir
	if absf(dir.dot(up)) > 0.97:
		return
	var lean := -0.3 if int(d.target) < 0 else -0.05
	var sway := sin(_time * 5.0 + int(d.id)) * 0.08
	node.global_transform = Transform3D((Basis.looking_at(dir, up) * Basis.from_euler(Vector3(lean, 0.0, sway))).scaled_local(node.scale), d.pos)


## O zumbido dos rotores: só o de um drone que está em cima de você, ou o que você acabou de soltar.
func _buzz(d: Dictionary, delta: float) -> void:
	var left := float(_hum.get(d.id, 0.0)) - delta
	if left <= 0.0 and int(d.target) == 0:
		left = 0.75
		Sfx.play_at(self, &"drone_up", d.pos, -6.0, 1.7)
	_hum[d.id] = left


func _on_burst(owner: int, point: Vector3) -> void:
	Sfx.play_at(self, &"flash", point, 2.0)
	var dark := ViewMode.dark_flash
	var tint := Color(0.5, 0.45, 0.6) if dark else Color(1.0, 0.96, 0.82)
	if not dark:
		ImpactFx.light_flash(self, point, tint, 14.0, 45.0, 0.45)
		ImpactFx.star(self, point, tint, 6.0, 0.22)
	var kind := _flash_kind(owner)
	var own := tint if dark else FlashKind.color_of(kind)  # o rastro do estouro na cor das linhas dela
	ImpactFx.star(self, point, own, 3.4, 0.55)  # o miolo na cor dela fica um pouco mais: é o que se vê ao voltar a enxergar
	ImpactFx.ring(self, point, Vector3.UP, own, 7.0, 0.45)
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(point) > 0.5:
		ImpactFx.ring(self, point, (camera.global_position - point).normalized(), own, 5.0, 0.6)  # a onda de frente para quem olha
	ImpactFx.streaks(self, point, own, 26, 20.0, 0.4)
	ImpactFx.burst(self, point, own, 18, 6.0, 0.06, 0.9, 4.0)  # brasas que caem devagar
	if kind == FlashKind.BLAST:
		Sfx.play_at(self, &"boom", point, -2.0, 1.3)
		ImpactFx.star(self, point, own, 8.0, 0.25)
	elif kind == FlashKind.SHORT:
		Sfx.play_at(self, &"zap", point, 1.0, 0.9)


## O anel no chão mostra até onde ele puxa.
func _on_hole(owner: int, point: Vector3, _since: float) -> void:
	var tint := FlashKind.color_of(FlashKind.DARK)
	Sfx.play_at(self, &"hole", point, 5.0)
	ImpactFx.ring(self, point, Vector3.UP, tint, (referee.call("gadgets") as Gadgets).hole_reach(owner), Gadgets.HOLE_WARN)


## GRAVIDADE: o ar corre para dentro.
func _on_perk(id: StringName, point: Vector3) -> void:
	if id != &"poco":
		return
	Sfx.play_at(self, &"hole_shut", point, 1.0, 0.8)
	ImpactFx.star(self, point, FlashKind.color_of(FlashKind.GRAVITY), 3.0, 0.25)
	ImpactFx.ring(self, point, Vector3.UP, FlashKind.color_of(FlashKind.GRAVITY), Gadgets.WELL_REACH * 0.5, 0.3)


## Quem ficou cego solta faíscas claras em volta da cabeça: dá para ver que ele não vê.
func _on_blinded(index: int, _owner: int, _seconds: float) -> void:
	if index == 0:
		Sfx.play(self, &"flash", -9.0, 1.15)
		return
	var f: Object = referee.get("fighters")[index]
	ImpactFx.burst(self, (f.get("sim") as BikeSim).pose() * Vector3(0, 1.8, 0), Color(1.0, 0.95, 0.75), 16, 3.0)


func _on_locked(target: int, id: int) -> void:
	if target < 0:
		return
	for d: Dictionary in (referee.call("gadgets") as Gadgets).drones:
		if int(d.id) == id:
			Sfx.play_at(self, &"locked", d.pos, -2.0, 1.2)
	if target == 0:
		Sfx.play(self, &"lock", -6.0, 1.3)


func _on_shot(target: int, id: int, hit: bool) -> void:
	for d: Dictionary in (referee.call("gadgets") as Gadgets).drones:
		if int(d.id) != id:
			continue
		var pose := Transform3D(Basis.looking_at(d.dir, d.up) if absf((d.dir as Vector3).dot(d.up)) < 0.97 else Basis.IDENTITY, d.pos)
		var parts := _parts_of(int(d.owner))
		var from := pose * (DroneModel.muzzle(parts) * _size_of(d, parts))
		var to: Vector3 = referee.call("chest_of", target) + Vector3(sin(_time * 37.0), sin(_time * 53.0), 0.0) * 0.18
		_draw_beam(from, to)
		Sfx.play_at(self, &"drone_shot", from, -5.0 if target != 0 else 0.0, 0.95 + 0.1 * sin(_time * 91.0))
		ImpactFx.streaks(self, to, ImpactFx.SPARK if hit else ImpactFx.PARRY_CYAN, 6, 6.0, 0.16)
		return


func _draw_beam(from: Vector3, to: Vector3) -> void:
	var slot := -1
	for i in _beams.size():
		if _beam_left[i] <= 0.0:
			slot = i
			break
	if slot < 0:
		slot = _beam()
	var gap := from.distance_to(to)
	if gap < 0.3:
		return
	var dir := (to - from) / gap
	var basis := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, -PI * 0.5)
	_beams[slot].global_transform = Transform3D(basis.scaled_local(Vector3(0.16, gap, 0.16)), (from + to) * 0.5)
	_beam_left[slot] = SHOT_TIME


func _on_struck(_by: int, point: Vector3) -> void:
	Sfx.play_at(self, &"clang", point, -3.0, 1.5)
	ImpactFx.streaks(self, point, ImpactFx.SPARK, 14, 9.0, 0.25)


## Caiu: o casco despenca girando, solta faíscas e some no chão.
func _on_down(owner: int, id: int, point: Vector3, shot: bool) -> void:
	_hum.erase(id)
	Sfx.play_at(self, &"drone_down", point, 1.0 if shot else -5.0)
	ImpactFx.streaks(self, point, AkiraKit.CAPSULE.lightened(0.3), 22 if shot else 8, 9.0, 0.4)
	if shot:
		ImpactFx.light_flash(self, point, Color(1.0, 0.5, 0.25), 5.0, 9.0, 0.15)
		ImpactFx.burst(self, point, Color(1.0, 0.55, 0.25), 14, 5.0)
	var node := _new_drone(owner, _parts_of(owner))
	node.spinning = false
	node.global_position = point
	var up: Vector3 = (referee.get("fighters")[owner].get("sim") as BikeSim).world_up()
	_wrecks.append({"node": node, "vel": up * 2.0, "up": up, "left": 1.3})


func _step_wrecks(delta: float) -> void:
	for w: Dictionary in _wrecks.duplicate():
		w.left = float(w.left) - delta
		w.vel = (w.vel as Vector3) - (w.up as Vector3) * 16.0 * delta
		var node: Node3D = w.node
		node.global_position += (w.vel as Vector3) * delta
		node.rotate_object_local(Vector3(0.4, 0.2, 1.0).normalized(), delta * 9.0)
		if float(w.left) <= 0.0:
			node.queue_free()
			_wrecks.erase(w)
