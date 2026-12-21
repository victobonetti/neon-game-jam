extends Node3D
## Foguetes e explosões da bazuca na tela (ADR-55). Lê o árbitro a cada quadro:
## - cada foguete é um corpo com aletas e chama atrás, deixando um rastro de fumaça cinza;
## - na explosão: bola de fogo que cresce e some, faíscas, clarão, estrondo e tranco na câmera
##   de quem estiver perto (mais forte se for você que voou).

const MAX_PUFFS := 240
const PUFF_LIFE := 1.6  ## s (tempo real)
const PUFF_EVERY := 0.025  ## s entre baforadas de cada foguete

var referee: Node
var player: Node3D  ## bike.gd (tranco na câmera)
var _rockets: Array[Node3D] = []
var _puffs: Array[Dictionary] = []  ## {pos, age, size}
var _mm: MultiMesh
var _puff_timer := 0.0


func _ready() -> void:
	top_level = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var smoke := StandardMaterial3D.new()
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke.vertex_color_use_as_albedo = true
	# Baforada redonda e macia (gradiente radial), não um quadrado.
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.55, Color(1, 1, 1, 0.75))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	smoke.albedo_texture = tex
	quad.material = smoke
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = quad
	_mm.instance_count = MAX_PUFFS
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 400.0
	add_child(mmi)
	if referee != null:
		referee.connect("exploded", _on_exploded)
		referee.connect("blasted", _on_blasted)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	if referee == null:
		return
	var rockets: Array = referee.get("rockets")
	while _rockets.size() < rockets.size():
		_rockets.append(_make_rocket())
	_puff_timer -= delta
	var puff := _puff_timer <= 0.0
	if puff:
		_puff_timer = PUFF_EVERY
	for i in _rockets.size():
		var node := _rockets[i]
		node.visible = i < rockets.size()
		if not node.visible:
			continue
		var r: Dictionary = rockets[i]
		var dir := (r.vel as Vector3).normalized()
		var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
		node.global_transform = Transform3D(Basis.looking_at(dir, up), r.pos)
		if puff and _puffs.size() < MAX_PUFFS and float(r.traveled) > 6.0:  # perto da boca a fumaça taparia a vista
			_puffs.append({"pos": (r.pos as Vector3) - dir * 0.6, "age": 0.0, "size": randf_range(0.35, 0.55)})
	var n := 0
	var alive: Array[Dictionary] = []
	for p: Dictionary in _puffs:
		p.age = float(p.age) + real
		if float(p.age) >= PUFF_LIFE:
			continue
		alive.append(p)
		var k: float = float(p.age) / PUFF_LIFE
		var size: float = float(p.size) * (1.0 + 2.5 * k)
		_mm.set_instance_transform(n, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), (p.pos as Vector3) + Vector3.UP * 0.6 * k))
		_mm.set_instance_color(n, Color(0.75, 0.73, 0.7, 0.55 * (1.0 - k)))
		n += 1
	_puffs = alive
	_mm.visible_instance_count = n


func _make_rocket() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var body := LowPoly.material(Color(0.3, 0.34, 0.2), 0.2)
	var red := LowPoly.material(Color(0.9, 0.15, 0.1), 0.2, 1.0)
	var glow := LowPoly.material(Color(1.0, 0.7, 0.3), 0.0, 6.0)
	LowPoly.part(root, LowPoly.frustum(Vector3(0, 0, 0.35), Vector3(0, 0, -0.2), 0.06, 0.06, 6), body)
	LowPoly.part(root, LowPoly.frustum(Vector3(0, 0, -0.2), Vector3(0, 0, -0.45), 0.06, 0.008, 6), red)
	for a in 4:
		var b := Basis(Vector3.FORWARD, a * PI / 2.0)
		LowPoly.part(root, LowPoly.box(b * Vector3(0, 0.08, 0.3), Vector3(0.006, 0.08, 0.12), b), body)
	LowPoly.part(root, LowPoly.frustum(Vector3(0, 0, 0.36), Vector3(0, 0, 0.9), 0.06, 0.0, 6), glow)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.65, 0.3)
	light.light_energy = 2.0
	light.omni_range = 5.0
	light.position = Vector3(0, 0, 0.5)
	root.add_child(light)
	return root


func _on_exploded(_owner: int, point: Vector3) -> void:
	var parent := get_parent()
	Sfx.play_at(parent, &"boom", point, 2.0)
	ImpactFx.light_flash(parent, point, Color(1.0, 0.6, 0.25), 10.0, 22.0, 0.35)
	ImpactFx.burst(parent, point, Color(1.0, 0.55, 0.15), 60, 14.0)
	ImpactFx.streaks(parent, point, Color(1.0, 0.85, 0.5), 50, 22.0, 0.5)
	_fireball(point)
	for i in 12:
		_puffs.append({"pos": point + Vector3(randf_range(-2, 2), randf_range(0.5, 3.0), randf_range(-2, 2)), "age": randf_range(0.0, 0.4), "size": randf_range(1.0, 1.8)})
	if player != null and player.is_inside_tree():
		var d := player.global_position.distance_to(point)
		if d < 35.0:
			player.call("feel_strike", 0.4 * (1.0 - d / 35.0))


func _on_blasted(_owner: int, target: int, strength: float, _point: Vector3) -> void:
	if target == 0 and player != null:
		player.call("feel_strike", clampf(0.4 + 0.3 * strength, 0.4, 0.7))


## Bola de fogo: esfera sem luz que cresce rápido e some.
func _fireball(point: Vector3) -> void:
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	ball.mesh = mesh
	var mat := LowPoly.material(Color(1.0, 0.6, 0.2), 0.0, 5.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	ball.global_position = point
	ball.scale = Vector3.ONE * 0.5
	var tween := ball.create_tween().set_parallel(true)
	tween.tween_property(ball, "scale", Vector3.ONE * 4.5, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mat, "albedo_color", Color(0.35, 0.1, 0.05, 0.0), 0.6)
	tween.chain().tween_callback(ball.queue_free)
