extends Node3D
## Foguetes e explosões da bazuca na tela (ADR-55, refeitos no ADR-59). Lê o árbitro a cada quadro.
## - Foguete: corpo verde-oliva com faixas, nariz vermelho, aletas, chama que tremula e um rastro
##   de brasa (que esfria para fumaça lilás) mais um risco de luz atrás.
## - Explosão, em camadas, colorida no neon da arena:
##   1. clarão branco no centro;
##   2. bolas de fogo amarela, laranja e magenta que crescem uma depois da outra;
##   3. onda de choque: anel ciano no chão que corre até longe;
##   4. faíscas douradas, ciano e rosa, e pedaços em brasa que voam e caem;
##   5. coluna de fumaça que sobe, acesa por baixo;
##   6. tremor forte na câmera de quem estiver perto (sobe e desce, dura quase 1 s).

const PUFF_EVERY := 0.01  ## s entre baforadas de cada foguete
const QUAKE_RANGE := 75.0  ## m: até aqui a câmera do jogador treme
const NEON_PINK := Color(1.0, 0.25, 0.75)
const NEON_CYAN := Color(0.3, 1.0, 0.95)
const GOLD := Color(1.0, 0.82, 0.3)

var referee: Node
var player: Node3D  ## bike.gd (tremor na câmera)
var _rockets: Array[Node3D] = []
var _smoke: PuffCloud
var _fire: PuffCloud
var _puff_timer := 0.0
var _debris: Array = []  ## [node, vel, spin, age, chão]
var _time := 0.0


func _ready() -> void:
	top_level = true
	_smoke = PuffCloud.new()
	_smoke.max_puffs = 520
	add_child(_smoke)
	_fire = PuffCloud.new()
	_fire.additive = true
	_fire.max_puffs = 600
	add_child(_fire)
	if referee != null:
		referee.connect("exploded", _on_exploded)
		referee.connect("blasted", _on_blasted)


func _process(delta: float) -> void:
	_time += delta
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
		node.global_transform = Transform3D(Basis.looking_at(dir, up).rotated(dir, _time * 9.0), r.pos)
		var flame: Node3D = node.get_child(0)
		var f := 0.8 + 0.4 * absf(sin(_time * 61.0 + i))
		flame.scale = Vector3(f, f, 0.7 + 0.6 * f)
		if puff and float(r.traveled) > 5.0:  # perto da boca a fumaça taparia a vista
			var back := (r.pos as Vector3) - dir * 0.7
			var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.6
			_fire.emit(back, -dir * 8.0 + jitter, 0.22, 0.35, 0.7, Color(1.0, 0.75, 0.3, 0.9), Color(1.0, 0.2, 0.4, 0.0), 6.0)
			_smoke.emit(back, jitter * 0.5, randf_range(1.6, 2.2), 0.4, randf_range(1.6, 2.4),
					Color(0.9, 0.7, 0.55, 0.6), Color(0.5, 0.45, 0.6, 0.0), 1.0, 0.6)
	_step_debris(delta)


func _make_rocket() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var body := LowPoly.material(Color(0.3, 0.34, 0.2), 0.2)
	var stripe := LowPoly.material(Color(0.95, 0.75, 0.15), 0.0, 0.8)
	var red := LowPoly.material(Color(0.9, 0.15, 0.1), 0.2, 1.0)
	var steel := LowPoly.material(Color(0.4, 0.4, 0.45), 0.9)
	var glow := LowPoly.material(Color(1.0, 0.7, 0.3), 0.0, 8.0)
	var core := LowPoly.material(Color(1.0, 0.95, 0.8), 0.0, 10.0)
	# A chama é o primeiro filho (tremula em _process).
	var flame := Node3D.new()
	flame.position = Vector3(0, 0, 0.36)
	root.add_child(flame)
	LowPoly.part(flame, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0, 0.8), 0.07, 0.0, 6), glow)
	LowPoly.part(flame, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0, 0.4), 0.04, 0.0, 6), core)
	LowPoly.part(flame, LowPoly.frustum(Vector3(0, 0, 0.2), Vector3(0, 0, 3.2), 0.015, 0.0, 4), glow)  # risco de luz
	LowPoly.part(root, LowPoly.frustum(Vector3(0, 0, 0.36), Vector3(0, 0, -0.2), 0.065, 0.065, 8), body)
	LowPoly.part(root, LowPoly.frustum(Vector3(0, 0, 0.36), Vector3(0, 0, 0.3), 0.072, 0.072, 8), steel)
	for z: float in [0.1, -0.12]:
		LowPoly.part(root, LowPoly.frustum(Vector3(0, 0, z), Vector3(0, 0, z - 0.035), 0.068, 0.068, 8), stripe)
	LowPoly.part(root, LowPoly.frustum(Vector3(0, 0, -0.2), Vector3(0, 0, -0.42), 0.065, 0.02, 8), red)
	LowPoly.part(root, LowPoly.frustum(Vector3(0, 0, -0.42), Vector3(0, 0, -0.48), 0.02, 0.004, 6), steel)
	for a in 4:
		var b := Basis(Vector3.FORWARD, a * PI / 2.0 + PI / 4.0)
		LowPoly.part(root, LowPoly.box(b * Vector3(0, 0.1, 0.27), Vector3(0.008, 0.1, 0.16), b), body)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.3)
	light.light_energy = 3.0
	light.omni_range = 7.0
	light.position = Vector3(0, 0, 0.6)
	root.add_child(light)
	return root


func _on_exploded(_owner: int, point: Vector3) -> void:
	var parent := get_parent()
	var radius := 10.0
	if referee != null and referee.get("rules") != null:
		radius = (referee.get("rules") as JoustRules).blast_radius
	Sfx.play_at(parent, &"boom", point, 4.0)
	Sfx.play_at(parent, &"boom", point, -2.0, 0.6)  # o estrondo grave que sobra
	ImpactFx.light_flash(parent, point + Vector3.UP, Color(1.0, 0.65, 0.35), 18.0, radius * 4.5, 0.5)
	ImpactFx.light_flash(parent, point + Vector3.UP * 2.0, NEON_PINK, 8.0, radius * 3.0, 0.9)
	ImpactFx.streaks(parent, point, GOLD, 70, 30.0, 0.6)
	ImpactFx.streaks(parent, point, NEON_CYAN, 40, 24.0, 0.5)
	ImpactFx.streaks(parent, point, NEON_PINK, 40, 20.0, 0.7)
	ImpactFx.burst(parent, point, Color(1.0, 0.55, 0.15), 60, 16.0, 0.07, 1.0)
	# Bola de fogo em camadas macias: núcleo branco, amarelo, laranja e a borda magenta.
	_ball(point, Color(1.0, 0.97, 0.85), radius * 0.2, 0.1, 0.0)
	_fireball(point, radius)
	_shockwave(point, radius * 2.2)
	for k in 20:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 1.0), randf_range(-1, 1)).normalized()
		var hot := Color(1.0, 0.85, 0.4, 1.0).lerp(Color(1.0, 0.3, 0.6, 1.0), randf())
		hot.a = 0.7
		_fire.emit(point + dir * randf_range(0.5, 2.0), dir * randf_range(6.0, 16.0), randf_range(0.5, 0.9),
				randf_range(1.0, 1.6), randf_range(2.4, 4.0), hot, Color(0.9, 0.15, 0.3, 0.0), 3.0, 2.0)
	for k in 36:
		var ring := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized()
		var lift := randf_range(0.5, 4.5)
		_smoke.emit(point + ring * randf_range(0.5, radius * 0.5) + Vector3.UP * lift,
				ring * randf_range(1.0, 5.0) + Vector3.UP * randf_range(1.0, 5.0),
				randf_range(2.6, 3.8), randf_range(2.0, 3.0), randf_range(5.0, 8.0),
				Color(1.0, 0.55, 0.3, 0.75), Color(0.22, 0.17, 0.28, 0.0), 0.8, 1.4)
	for k in 14:
		_spawn_debris(point)
	_quake_player(point)


func _on_blasted(_owner: int, target: int, strength: float, _point: Vector3) -> void:
	if target == 0 and player != null:
		player.call("feel_strike", clampf(0.4 + 0.3 * strength, 0.4, 0.7))
		if player.has_method("quake"):
			player.call("quake", 1.2)


## Quanto a câmera do jogador treme a `distance` m da explosão (0 a 1).
static func quake_at(distance: float) -> float:
	var k := 1.0 - clampf(distance / QUAKE_RANGE, 0.0, 1.0)
	return k * k


func _quake_player(point: Vector3) -> void:
	if player == null or not player.is_inside_tree():
		return
	var q := quake_at(player.global_position.distance_to(point))
	if q <= 0.0:
		return
	if player.has_method("quake"):
		player.call("quake", q)
	player.call("feel_strike", 0.5 * q)


## Bola de fogo sem luz que cresce e some, começando depois de `delay` s.
func _ball(point: Vector3, color: Color, radius: float, grow_time: float, delay: float) -> void:
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	ball.mesh = mesh
	var mat := LowPoly.material(Color(color, 0.6), 0.0, 3.0)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	ball.global_position = point
	ball.scale = Vector3.ONE * 0.01
	var tween := ball.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(ball, "scale", Vector3.ONE * radius, grow_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(mat, "albedo_color", Color(color.darkened(0.6), 0.0), grow_time * 2.2)
	tween.tween_callback(ball.queue_free)


## Camadas da bola de fogo: cada uma é um punhado de baforadas que brilham (soma de luz), com
## tamanho, cor e vida próprios; as de fora duram mais, então a borda magenta é a última a sumir.
func _fireball(point: Vector3, radius: float) -> void:
	var layers := [
		# [quantas, alcance (× raio), tamanho inicial, final, vida, cor]
		[12, 0.15, 3.0, 7.0, 0.3, Color(1.0, 0.98, 0.85, 1.0)],
		[22, 0.3, 3.5, 9.0, 0.55, Color(1.0, 0.85, 0.3, 1.0)],
		[26, 0.45, 4.0, 11.0, 0.8, Color(1.0, 0.5, 0.12, 0.95)],
		[24, 0.6, 4.0, 12.0, 1.0, Color(NEON_PINK, 0.85)],
	]
	for layer: Array in layers:
		for k in int(layer[0]):
			var dir := Vector3(randf_range(-1, 1), randf_range(0.0, 1.0), randf_range(-1, 1)).normalized()
			var at := point + Vector3.UP * 0.8 + dir * radius * float(layer[1]) * randf_range(0.3, 1.0)
			var c: Color = layer[5]
			_fire.emit(at, dir * radius * float(layer[1]) * 2.5 + Vector3.UP * 2.0, float(layer[4]) * randf_range(0.8, 1.2),
					float(layer[2]), float(layer[3]) * randf_range(0.8, 1.2), c, Color(c.r, c.g * 0.4, c.b * 0.6, 0.0), 3.0, 3.0)


## Onda de choque: anel ciano rente ao chão que corre até `reach` m e some.
func _shockwave(point: Vector3, reach: float) -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.93
	mesh.outer_radius = 1.0
	mesh.rings = 32
	mesh.ring_segments = 4
	ring.mesh = mesh
	var mat := LowPoly.material(Color(NEON_CYAN, 0.9), 0.0, 6.0)
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = point + Vector3.UP * 0.2
	ring.scale = Vector3(1.0, 0.6, 1.0)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(reach, 0.6, reach), 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	tween.tween_property(mat, "albedo_color", Color(NEON_CYAN, 0.0), 0.6)
	tween.chain().tween_callback(ring.queue_free)


## Pedaço em brasa que voa, gira e cai.
func _spawn_debris(point: Vector3) -> void:
	var chunk := MeshInstance3D.new()
	var size := Vector3(randf_range(0.06, 0.2), randf_range(0.05, 0.14), randf_range(0.06, 0.2))
	chunk.mesh = LowPoly.box(Vector3.ZERO, size)
	var hot := randf() < 0.5
	chunk.material_override = LowPoly.material(Color(1.0, 0.45, 0.15) if hot else Color(0.12, 0.11, 0.13), 0.0, 2.0 if hot else 0.0)
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chunk)
	chunk.global_position = point + Vector3.UP * 0.6
	var dir := Vector3(randf_range(-1, 1), randf_range(0.6, 1.6), randf_range(-1, 1)).normalized()
	_debris.append([chunk, dir * randf_range(8.0, 18.0), Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), 0.0, point.y - 1.0])


func _step_debris(delta: float) -> void:
	var alive: Array = []
	for d: Array in _debris:
		var node: MeshInstance3D = d[0]
		d[3] = float(d[3]) + delta
		if float(d[3]) > 2.2:
			node.queue_free()
			continue
		var vel: Vector3 = d[1]
		vel.y -= 18.0 * delta
		var pos := node.global_position + vel * delta
		if pos.y < float(d[4]) + 0.1 and vel.y < 0.0:
			pos.y = float(d[4]) + 0.1
			vel = Vector3(vel.x * 0.5, -vel.y * 0.3, vel.z * 0.5)  # quica e perde força
		d[1] = vel
		node.global_position = pos
		node.rotation += (d[2] as Vector3) * delta
		if randf() < 0.35:
			_smoke.emit(pos, Vector3.ZERO, 0.8, 0.15, 0.6, Color(0.4, 0.35, 0.4, 0.5), Color(0.2, 0.2, 0.25, 0.0), 1.0, 0.5)
		alive.append(d)
	_debris = alive
