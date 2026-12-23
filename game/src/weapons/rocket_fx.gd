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

const BazookaModel := preload("res://src/weapons/bazooka_model.gd")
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
	# A chama é o primeiro filho (tremula em _process): núcleo e labareda no mesmo material de clarão.
	var flame := Node3D.new()
	flame.position = Vector3(0, 0, 0.36)
	root.add_child(flame)
	for k in 2:
		var jet := MeshInstance3D.new()
		jet.mesh = ImpactFx.spark_mesh(0.16, 2.6, Color(1.0, 0.62, 0.25)) if k == 0 else ImpactFx.spark_mesh(0.07, 1.1, Color(1.0, 0.9, 0.7))
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.basis = Basis(Vector3.RIGHT, -PI * 0.5)  # a cabeça da faísca no bocal
		jet.position = Vector3(0, 0, 1.1 if k == 0 else 0.45)
		flame.add_child(jet)
	var body := Node3D.new()
	body.position = Vector3(0, 0, 0.36)
	root.add_child(body)
	BazookaModel.build_rocket(body, 1.2)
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
	if referee != null:
		radius = float(referee.get("last_blast_radius"))
	Sfx.play_at(parent, &"boom", point, 4.0)
	Sfx.play_at(parent, &"boom", point, -2.0, 0.6)  # o estrondo grave que sobra
	ImpactFx.light_flash(parent, point + Vector3.UP, Color(1.0, 0.65, 0.35), 18.0, radius * 4.5, 0.5)
	ImpactFx.light_flash(parent, point + Vector3.UP * 2.0, NEON_PINK, 8.0, radius * 3.0, 0.9)
	ImpactFx.star(parent, point + Vector3.UP * 0.8, Color(1.0, 0.75, 0.35), radius * 0.75, 0.13)
	ImpactFx.streaks(parent, point, GOLD, 60, 32.0, 0.6)
	ImpactFx.streaks(parent, point, NEON_CYAN, 24, 24.0, 0.5)
	ImpactFx.streaks(parent, point, NEON_PINK, 24, 20.0, 0.7)
	ImpactFx.burst(parent, point, Color(1.0, 0.55, 0.15), 60, 15.0, 0.07, 1.3)
	_fireball(point, radius)
	_shockwave(point, radius * 2.2)
	# Terra e cacos: coluna de detritos que recebe luz, e a fuligem que fica no asfalto.
	var dirt := ImpactFx.burst(parent, point, Color(0.2, 0.18, 0.18), 34, 17.0, 0.1, 1.5, 16.0, ImpactFx.shard_mesh(0.2, Color(0.24, 0.22, 0.23)))
	dirt.direction = Vector3.UP
	dirt.spread = 62.0
	dirt.particle_flag_rotate_y = true
	ImpactFx.stain(parent, point + Vector3.DOWN * 0.5, Color(0.03, 0.02, 0.03, 0.75), radius * 0.32, 9.0)
	for k in 20:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 1.0), randf_range(-1, 1)).normalized()
		_fire.emit(point + dir * randf_range(0.5, 2.0), dir * randf_range(10.0, 22.0), randf_range(0.4, 0.8),
				randf_range(0.7, 1.3), randf_range(1.6, 2.8), Color(1.0, 0.55, 0.15, 1.0), Color(0.9, 0.15, 0.2, 0.6), 3.0, 2.0)
	# Fumaça: a saia que corre rente ao chão e a coluna que sobe, acesa por dentro.
	for k in 18:
		var ring := Vector3.FORWARD.rotated(Vector3.UP, TAU * (k + randf()) / 18.0)
		_smoke.emit(point + ring * radius * 0.25 + Vector3.UP * 0.7, ring * randf_range(12.0, 17.0) + Vector3.UP * 0.6,
				randf_range(1.6, 2.4), 1.6, randf_range(4.0, 6.0), Color(0.78, 0.66, 0.6, 0.85), Color(0.5, 0.45, 0.48, 0.35), 2.6, 0.3)
	for k in 26:
		var ring := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized()
		var lift := randf_range(0.5, 4.5)
		_smoke.emit(point + ring * randf_range(0.3, radius * 0.35) + Vector3.UP * lift,
				ring * randf_range(0.6, 3.0) + Vector3.UP * randf_range(1.5, 6.0),
				randf_range(2.4, 3.8), randf_range(2.0, 3.0), randf_range(5.0, 8.0),
				Color(0.55, 0.32, 0.24, 0.95), Color(0.2, 0.17, 0.22, 0.6), 0.9, 1.5)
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


## Camadas da bola de fogo: punhados de baforadas de fogo (`puff.gdshader`), de fora para dentro, cada
## uma com tamanho, cor e vida próprios. As de fora duram mais: a borda rosa é a última a apagar.
func _fireball(point: Vector3, radius: float) -> void:
	var layers := [
		# [quantas, alcance (× raio), tamanho inicial, final, vida, cor]
		[12, 0.42, 3.0, 7.0, 0.95, Color(1.0, 0.3, 0.42, 0.95)],
		[18, 0.32, 3.2, 7.5, 0.85, Color(1.0, 0.42, 0.1, 1.0)],
		[12, 0.18, 3.0, 6.5, 0.6, Color(1.0, 0.72, 0.25, 1.0)],
	]
	for layer: Array in layers:
		for k in int(layer[0]):
			var dir := Vector3(randf_range(-1, 1), randf_range(0.05, 1.0), randf_range(-1, 1)).normalized()
			var reach := radius * float(layer[1])
			var c: Color = layer[5]
			_fire.emit(point + Vector3.UP * 1.2 + dir * reach * randf_range(0.2, 0.8), dir * reach * 3.4 + Vector3.UP * 2.0, float(layer[4]) * randf_range(0.75, 1.25),
					float(layer[2]), float(layer[3]) * randf_range(0.8, 1.2), c, Color(c.r * 0.8, c.g * 0.35, c.b * 0.5, 0.9), 3.4, 3.0)


## Onda de choque: anel ciano em pincelada, rente ao chão, que corre até `reach` m e some; e outro,
## em pé, menor e mais rápido.
func _shockwave(point: Vector3, reach: float) -> void:
	ImpactFx.ring(get_parent(), point + Vector3.UP * 0.25, Vector3.UP, NEON_CYAN, reach, 0.65)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		ImpactFx.ring(get_parent(), point + Vector3.UP * 1.5, (camera.global_position - point).normalized(), GOLD, reach * 0.45, 0.35)


## Pedaço em brasa que voa, gira e cai.
func _spawn_debris(point: Vector3) -> void:
	var chunk := MeshInstance3D.new()
	var hot := randf() < 0.5
	chunk.mesh = ImpactFx.shard_mesh(0.22, Color(1.0, 0.45, 0.15) if hot else Color(0.16, 0.15, 0.17))
	chunk.scale = Vector3.ONE * randf_range(0.5, 1.2)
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
