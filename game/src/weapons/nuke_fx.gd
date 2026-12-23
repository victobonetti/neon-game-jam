class_name NukeFx
extends Node3D
## A NUKE na tela (ADR-92): o círculo da mira no chão, o círculo vermelho de cada bomba a caminho,
## a bomba caindo e o cogumelo. Lê o árbitro e a moto do jogador a cada quadro.
## O círculo é uma fita com cortina baixa: numa câmera a 1,4 m do chão, um anel deitado sumiria.

const SEGMENTS := 56
const FALL_HEIGHT := 105.0  ## m de onde ela aparece
const CURTAIN := 2.2  ## m de altura da cortina
const YELLOW := Color(1.0, 0.86, 0.15)
const RED := Color(1.0, 0.16, 0.08)

var referee: Node
var bike: Node3D
var _aim: MeshInstance3D
var _calls: Array[Dictionary] = []  ## um por bomba: {ring, bomb, at}
var _mat: StandardMaterial3D
var _smoke: PuffCloud
var _fire: PuffCloud
var _flash: ColorRect
var _warning: Label
var _columns: Array[Dictionary] = []  ## cogumelos crescendo: {at, t, size}
var _puff := 0.0
var _t := 0.0


func _ready() -> void:
	top_level = true
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.disable_fog = true
	_aim = _ring_node()
	_smoke = PuffCloud.new()
	_smoke.max_puffs = 260
	add_child(_smoke)
	_fire = PuffCloud.new()
	_fire.additive = true
	_fire.max_puffs = 160
	add_child(_fire)
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.visible = false
	layer.add_child(_flash)
	_warning = Label.new()
	_warning.text = "BOMBA CAINDO! SAIA DO CÍRCULO"
	_warning.add_theme_font_size_override("font_size", 18)
	_warning.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2))
	_warning.add_theme_color_override("font_outline_color", Color.BLACK)
	_warning.add_theme_constant_override("outline_size", 6)
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_warning.offset_top = 92.0
	_warning.offset_bottom = 120.0
	_warning.visible = false
	layer.add_child(_warning)
	if referee != null:
		referee.connect("nuke_called", _on_called)
		referee.connect("nuked", _on_nuked)


func _ring_node() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = ImmediateMesh.new()
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 200.0
	add_child(node)
	return node


## Desenha o círculo em volta de `center` acompanhando o chão da arena. `spin`: rad; `fill`: 0 a 1,
## anel de dentro que fecha (tempo até o impacto), < 0 = sem ele.
func _draw_ring(node: MeshInstance3D, track: RingTrack, center: Vector3, radius: float, color: Color, spin: float, fill: float = -1.0) -> void:
	var mesh := node.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var sky := NukeState.up(track, center)
	var ground := PackedVector3Array()
	for k in SEGMENTS + 1:
		var a := TAU * k / SEGMENTS
		ground.append(NukeState.around(track, center, a, radius) + sky * 0.12)
	var middle := center + sky * 0.12
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var clear := Color(color, 0.0)
	for k in SEGMENTS:
		var a := ground[k]
		var b := ground[k + 1]
		var lit := 0.55 + 0.45 * sin((TAU * k / SEGMENTS) * 8.0 + spin)
		var edge := Color(color, 0.95)
		var up := sky * CURTAIN
		_quad(mesh, a, b, b + up, a + up, Color(color, 0.3 + 0.35 * lit), clear)  # cortina
		_quad(mesh, a, b, b.lerp(middle, 0.045), a.lerp(middle, 0.045), edge, edge)  # faixa
		_quad(mesh, a.lerp(middle, 0.045), b.lerp(middle, 0.045), b.lerp(middle, 0.4), a.lerp(middle, 0.4), Color(color, 0.3), Color(color, 0.08))
		if fill >= 0.0:
			var r := clampf(1.0 - fill, 0.02, 0.96)
			_quad(mesh, a.lerp(middle, r), b.lerp(middle, r), b.lerp(middle, minf(r + 0.05, 1.0)), a.lerp(middle, minf(r + 0.05, 1.0)), edge, edge)
	for k in 4:  # cruz no centro
		var d := Vector3(cos(PI * 0.5 * k), 0, sin(PI * 0.5 * k))
		var side := Vector3(-d.z, 0, d.x) * 0.18
		if track.twisted:
			var turn := turn_to(sky)
			d = turn * d
			side = turn * side
		_quad(mesh, middle + d * 0.6 - side, middle + d * 0.6 + side, middle + d * radius * 0.2 + side, middle + d * radius * 0.2 - side, Color(color, 0.9), Color(color, 0.5))
	mesh.surface_end()


static func _quad(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3, low: Color, high: Color) -> void:
	for v: Array in [[a, low], [b, low], [c, high], [a, low], [c, high], [d, high]]:
		mesh.surface_set_color(v[1])
		mesh.surface_add_vertex(v[0])


func _process(delta: float) -> void:
	_t += delta
	if referee == null or (referee.get("fighters") as Array).is_empty():
		return
	var fighters: Array = referee.get("fighters")
	var track: RingTrack = fighters[0].sim.track
	var loadout: Loadout = bike.get("loadout") if bike != null else null
	_aim.visible = loadout != null and loadout.holding(WeaponCatalog.NUKE) and not bool(bike.get("boosting")) and not fighters[0].down \
			and (bike.get("nuke") as NukeState).charges > 0
	if _aim.visible:
		var own: JoustRules = bike.call("rules_of", WeaponCatalog.NUKE)
		var point: Vector3 = bike.call("nuke_point")
		var caught := false
		for i in range(1, fighters.size()):
			if not fighters[i].down and not referee.call("allied", 0, i) and (fighters[i].sim.world_position() as Vector3).distance_to(point) < own.blast_radius:
				caught = true
		var color := Color(1.0, 0.4, 0.05) if caught else YELLOW
		_draw_ring(_aim, track, point, own.blast_radius, color, _t * 5.0)
	_step_calls(delta, fighters, track)
	_step_columns(delta)


func _step_calls(delta: float, fighters: Array, track: RingTrack) -> void:
	var nukes: Array = referee.get("nukes")
	while _calls.size() < nukes.size():
		var bomb := make_bomb()
		bomb.scale = Vector3.ONE * 1.5
		add_child(bomb)
		_calls.append({"ring": _ring_node(), "bomb": bomb})
	_puff -= delta
	var puff := _puff <= 0.0
	if puff:
		_puff = 0.02
	var danger := false
	for i in _calls.size():
		var ring: MeshInstance3D = _calls[i].ring
		var bomb: Node3D = _calls[i].bomb
		ring.visible = i < nukes.size()
		bomb.visible = i < nukes.size() and float(nukes[i].left) > 0.0
		if not ring.visible:
			continue
		var n: Dictionary = nukes[i]
		var radius: float = fighters[int(n.owner)].rules_for(WeaponCatalog.NUKE, referee.get("rules")).blast_radius
		var k := clampf(1.0 - float(n.left) / float(n.delay), 0.0, 1.0)
		_draw_ring(ring, track, n.point, radius, RED, _t * 18.0, k)
		if not referee.call("allied", 0, int(n.owner)) and not fighters[0].down and (fighters[0].sim.world_position() as Vector3).distance_to(n.point) < radius:
			danger = true
		if not bomb.visible:
			continue
		# A ponta para baixo, girando devagar. Queda quase constante: acelerando, ela só apareceria no último instante.
		var high := FALL_HEIGHT * (1.0 - k) * (1.0 + 0.3 * k)
		var turn := turn_to(NukeState.up(track, n.point))
		bomb.global_position = (n.point as Vector3) + turn.y * (high + 3.6)
		bomb.basis = (turn * Basis.from_euler(Vector3(0.0, _t * 1.4, 0.08 * sin(_t * 6.0)))).scaled_local(bomb.scale)
		if puff:
			_smoke.emit(bomb.global_position + turn.y * 4.0, turn * Vector3(randf_range(-1, 1), 4.0, randf_range(-1, 1)), 1.1, 1.0, 3.2, Color(0.9, 0.85, 0.8, 0.5), Color(0.6, 0.55, 0.6, 0.0), 1.0)
	_warning.visible = danger and fmod(_t, 0.3) < 0.2


## Deixa uma caixa ou esfera em pé no asfalto da fita torcida (o facho dela aponta para longe do piso).
static func stand(node: Node3D, track: RingTrack, s: float) -> void:
	if track.twisted:
		node.basis = turn_to(track.up_at(s)).scaled_local(node.scale)


## Gira o que foi desenhado em pé para o "para cima" do asfalto (ADR-103).
static func turn_to(up: Vector3) -> Basis:
	if up.y > 0.9999:
		return Basis.IDENTITY
	return Basis(Quaternion(Vector3.UP, up)) if up.y > -0.999 else Basis(Vector3.RIGHT, PI)


## A bomba gorda de desenho animado: 5 m, nariz para baixo, aletas quadradas.
static func make_bomb() -> Node3D:
	var root := Node3D.new()
	var body := LowPoly.material(Color(0.27, 0.3, 0.24), 0.35)
	var dark := LowPoly.material(Color(0.1, 0.1, 0.11), 0.4)
	var yellow := LowPoly.material(Color(1.0, 0.8, 0.1), 0.0, 0.6)
	var red := LowPoly.material(Color(0.95, 0.12, 0.08), 0.0, 1.2)
	LowPoly.part(root, LowPoly.lathe(Vector3(0, -2.4, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(0.12, 0.45), Vector2(0.5, 0.95), Vector2(1.1, 1.25), Vector2(1.9, 1.3),
			Vector2(2.9, 1.05), Vector2(3.8, 0.6), Vector2(4.4, 0.42), Vector2(4.9, 0.42), Vector2(4.9, 0)]), 28), body)
	LowPoly.part(root, LowPoly.lathe(Vector3(0, -2.5, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(0.05, 0.3), Vector2(0.28, 0.62), Vector2(0.3, 0.5)]), 20), red)
	LowPoly.part(root, LowPoly.lathe(Vector3(0, -0.85, 0), Vector3.UP, PackedVector2Array([Vector2(0, 1.28), Vector2(0.02, 1.33), Vector2(0.36, 1.33), Vector2(0.38, 1.28)]), 28), yellow)
	for k in 10:  # faixas de perigo
		var a := TAU * k / 10.0
		LowPoly.part(root, LowPoly.box(Vector3(cos(a) * 1.33, -0.66, sin(a) * 1.33), Vector3(0.02, 0.36, 0.36), Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.5)), dark)
	for k in 4:
		var turn := Transform3D(Basis(Vector3.UP, PI * 0.5 * k + 0.4), Vector3.ZERO)
		LowPoly.part(root, LowPoly.plate(PackedVector2Array([Vector2(0.4, 1.3), Vector2(1.35, 1.9), Vector2(1.35, 2.9), Vector2(0.35, 2.5)]), 0.07, 0.02, turn), dark)
		LowPoly.part(root, LowPoly.box(turn * Vector3(0.0, 2.6, 1.0), Vector3(1.9, 0.5, 0.06), turn.basis), dark)
	LowPoly.fuse(root, [], Color(0.02, 0.015, 0.03))
	return root


func _on_called(_owner: int, point: Vector3) -> void:
	Sfx.play_at(get_parent(), &"siren", point + Vector3.UP * 6.0, 2.0)
	Sfx.play_at(get_parent(), &"bomb_fall", point + Vector3.UP * 20.0, 2.0)


func _on_nuked(_owner: int, point: Vector3) -> void:
	var parent := get_parent()
	Sfx.play_at(parent, &"nuke", point, 6.0)
	Sfx.play(self, &"nuke", -8.0, 0.8)
	_flash_screen(point)
	ImpactFx.light_flash(parent, point + Vector3.UP * 14.0, Color(1.0, 0.8, 0.5), 26.0, 130.0, 1.6)
	ImpactFx.ring(parent, point + Vector3.UP * 0.6, Vector3.UP, Color(1.0, 0.95, 0.8), 70.0, 1.1)
	ImpactFx.ring(parent, point + Vector3.UP * 13.0, Vector3.UP, Color(1.0, 0.7, 0.4), 24.0, 1.3)
	ImpactFx.stain(parent, point + Vector3.DOWN * 0.3, Color(0.03, 0.02, 0.03, 0.85), 9.0, 14.0)
	var turn := turn_to(NukeState.up(referee.get("fighters")[0].sim.track, point)) if referee != null and not (referee.get("fighters") as Array).is_empty() else Basis.IDENTITY
	_columns.append({"at": point, "turn": turn, "t": 0.0, "next": 0.0})
	# A saia de poeira, rente ao chão.
	for k in 22:
		var out := turn * Vector3.FORWARD.rotated(Vector3.UP, TAU * (k + randf() * 0.6) / 22.0)
		_smoke.emit(point + out * 4.0 + turn.y, out * randf_range(22.0, 30.0) + turn.y, randf_range(2.6, 3.6), 3.0, randf_range(9.0, 12.0),
				Color(0.85, 0.68, 0.52, 0.8), Color(0.4, 0.36, 0.4, 0.0), 1.5, 0.5)
	if bike != null and bike.is_inside_tree() and bike.has_method("quake"):
		bike.call("quake", clampf(1.3 - bike.global_position.distance_to(point) / 160.0, 0.35, 1.2))


func _flash_screen(point: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var strength := 0.35
	if camera != null:
		var to := point + Vector3.UP * 6.0 - camera.global_position
		strength = clampf(1.15 - to.length() / 220.0, 0.25, 1.0) * (1.0 if to.normalized().dot(-camera.global_basis.z) > 0.2 else 0.5)
	_flash.visible = true
	_flash.color = Color(1.0, 0.98, 0.9, strength)
	var tween := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_flash, "color", Color(1.0, 0.75, 0.45, 0.0), 0.8)
	tween.tween_callback(func() -> void: _flash.visible = false)


## O cogumelo: o caule sobe por 1,4 s e a copa se enrola em volta do topo.
func _step_columns(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for c in _columns:
		c.t = float(c.t) + delta
		c.next = float(c.next) - delta
		if float(c.t) < 1.7:
			alive.append(c)
		if float(c.next) > 0.0:
			continue
		c.next = 0.045
		var k := clampf(float(c.t) / 1.4, 0.0, 1.0)
		var top := 3.0 + 13.5 * (1.0 - pow(1.0 - k, 2.0))
		var at: Vector3 = c.at
		var turn: Basis = c.turn
		var hot := Color(1.0, 0.55, 0.2, 0.95).lerp(Color(0.62, 0.36, 0.28, 0.95), k)
		var stem := Vector3(randf_range(-1.0, 1.0), randf_range(0.1, 0.8) * top, randf_range(-1.0, 1.0))
		_smoke.emit(at + turn * stem, turn.y * 2.0, randf_range(2.2, 3.0), 2.2, 3.2, hot, Color(0.3, 0.26, 0.3, 0.0), 0.8, 1.0)
		for j in 3:
			var out := turn * Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
			_smoke.emit(at + turn.y * top + out * lerpf(1.0, 8.0, k) * randf_range(0.15, 1.0), out * lerpf(4.0, 7.0, k) + turn.y * randf_range(0.0, 1.5), randf_range(2.8, 4.2), 3.5, randf_range(6.0, 8.0),
					hot.lerp(Color(0.95, 0.8, 0.6, 0.95), 0.3 * randf()), Color(0.32, 0.26, 0.32, 0.0), 1.2, 0.6)
		if k < 0.75:
			var out := turn * Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 3.0
			_fire.emit(at + turn.y * top + out, out * 1.6 + turn.y * 5.0, 0.9, 4.0, 8.0, Color(1.0, 0.7, 0.3, 0.9), Color(1.0, 0.25, 0.1, 0.0), 1.0, 1.0)
	_columns = alive


## Aquecimento (ADR-75): tudo desenhado uma vez.
func warm(at: Vector3) -> void:
	var bomb := make_bomb()
	add_child(bomb)
	bomb.global_position = at
	_draw_ring(_aim, RingTrack.new(), at, 3.0, YELLOW, 0.0, 0.5)
	_smoke.emit(at, Vector3.ZERO, 5.0, 1.0, 1.0, Color.WHITE, Color.WHITE)
	_fire.emit(at, Vector3.ZERO, 5.0, 1.0, 1.0, Color.WHITE, Color.WHITE)
