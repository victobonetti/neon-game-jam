class_name FxWarmup
extends CanvasLayer
## Aquecimento (ADR-75). Na web, o navegador só compila um shader quando ele aparece pela primeira
## vez: o primeiro míssil congelava a tela. Aqui, atrás de uma capa curta no começo da luta e com o
## jogo pausado, tudo o que ainda vai aparecer é desenhado uma vez na frente da câmera:
## - uma cópia minúscula de cada material da sessão, mesmo os escondidos (armas guardadas, balas);
## - os efeitos de verdade (explosão, faíscas, sangue, queda, caixas e esferas);
## - tudo isso com e sem uma luz pontual por perto, porque o clarão dos tiros troca o shader até
##   do cenário.
## Os sons sintetizados que faltarem também são gerados aqui.

const RocketFx := preload("res://src/weapons/rocket_fx.gd")
const AmmoCrates := preload("res://src/pickups/ammo_crates.gd")
const CasingFx := preload("res://src/weapons/casing_fx.gd")
const BoostOrb := preload("res://src/pickups/boost_orb.gd")
const TURNS := 4  ## quadros olhando em volta no fim, um para cada lado do cenário
const BATCH := 16  ## cópias novas por quadro, no máximo: compilar tudo num quadro só congelava a tela (ADR-99)
const PIECES := 48  ## peças da sessão que aparecem por quadro, no máximo
const QUICK := 40000  ## µs: um quadro mais curto que isso aguenta o dobro
const COPY_SIZE := 0.05  ## m: tamanho das cópias

## Materiais dos efeitos passageiros. Sem ninguém os usando, o motor joga o shader fora e o
## próximo tiro compilaria tudo de novo.
static var _keep := {}
static var _warm := {}  ## o que já foi desenhado em outra luta: não precisa de novo

signal finished

var session: Node3D
var _cover: LoadCover
var _stage: Node3D
var _camera: Camera3D
var _seen := {}
var _count := 0
var _copies: Array[GeometryInstance3D] = []
var _hidden: Array = []  ## peças da sessão fora da vista: [nó, camadas dele]


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cover = LoadCover.new()
	add_child(_cover)
	var shapes := Control.new()  # as formas soltas da mira e dos avisos têm shader próprio
	shapes.draw.connect(func() -> void:
		var tri := PackedVector2Array([Vector2.ZERO, Vector2(3, 0), Vector2(0, 3)])
		shapes.draw_primitive(tri, PackedColorArray([Color.WHITE]), PackedVector2Array())
		shapes.draw_colored_polygon(tri, Color.WHITE)
		shapes.draw_line(Vector2.ZERO, Vector2(3, 3), Color.WHITE)
		shapes.draw_arc(Vector2(2, 2), 2.0, 0.0, TAU, 8, Color.WHITE, 1.0)
		shapes.draw_circle(Vector2(2, 2), 2.0, Color.WHITE))
	add_child(shapes)
	move_child(shapes, 0)
	_hide_session.call_deferred()  # antes do primeiro desenho, com a sessão já montada
	_run()


## Se a cena trocar no meio do aquecimento, o jogo não pode ficar pausado.
func _exit_tree() -> void:
	get_tree().paused = false
	Sfx.muted = false
	LoadCover.reset()


## Tira a sessão da vista (sem mexer no `visible`, que é dela): ela volta aos poucos.
func _hide_session() -> void:
	if session == null:
		return
	for node: GeometryInstance3D in session.find_children("*", "GeometryInstance3D", true, false):
		_hidden.append([node, node.layers])
		node.layers = 0


func _run() -> void:
	var tree := get_tree()
	tree.paused = true
	await tree.process_frame  # a sessão termina de montar e a capa aparece
	await tree.process_frame
	while Sfx.warm_next():
		await tree.process_frame
	var original := get_viewport().get_camera_3d()
	if original != null:
		Sfx.muted = true
		_build(original)
		for copy in _copies:
			copy.visible = false
		await tree.process_frame  # o céu e a sombra, sozinhos
		var total := _copies.size() * 2.0 + _hidden.size()
		var done := 0
		for lit: bool in [false, true]:
			if lit:
				_light_up()
			var size := 1
			var from := 0
			while from < _copies.size():
				for i in _copies.size():
					_copies[i].visible = i >= from and i < from + size
				done += mini(size, _copies.size() - from)
				from += size
				size = await _draw_part(done / total, size, BATCH)
		var pieces := 4
		while not _hidden.is_empty():
			for i in mini(pieces, _hidden.size()):
				_show(_hidden.pop_back())
				done += 1
			pieces = await _draw_part(done / total, pieces, PIECES)
		for i in TURNS:
			_camera.rotation.y = original.global_rotation.y + TAU * i / float(TURNS)
			await tree.process_frame
		original.make_current()
		_stage.queue_free()
		Sfx.muted = false
	while not _hidden.is_empty():
		_show(_hidden.pop_back())
	tree.paused = false
	finished.emit()
	queue_free()


## Desenha o que está à mostra e diz quantos cabem no próximo quadro: placa rápida leva mais de uma
## vez, e onde compilar é lento vai um por um, para a barra não parar.
func _draw_part(part: float, size: int, most: int) -> int:
	_cover.advance(lerpf(MatchLoader.SHARE, 1.0, part))
	var before := Time.get_ticks_usec()
	await get_tree().process_frame
	return clampi(size * 2 if Time.get_ticks_usec() - before < QUICK else size / 2, 1, most)


func _show(entry: Array) -> void:
	if is_instance_valid(entry[0]):
		(entry[0] as GeometryInstance3D).layers = entry[1]


func _build(original: Camera3D) -> void:
	_stage = Node3D.new()
	session.add_child(_stage)
	_stage.process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = Camera3D.new()
	_camera.fov = 100.0
	_camera.far = original.far
	_stage.add_child(_camera)
	_camera.global_position = original.global_position + Vector3.UP * 0.5
	_camera.make_current()
	var bullet_fx: Variant = session.get("bullet_fx")
	if bullet_fx != null:
		(bullet_fx as Node).call("_grow", (bullet_fx as Node).get("_tracers"), 1)
		(bullet_fx as Node).call("_grow", (bullet_fx as Node).get("_lasers"), 1)
	copy_materials(session)
	_spawn_effects()
	copy_materials(_stage)
	_remember(session)  # já: as faíscas se apagam (e levam o shader) antes do fim do aquecimento


## Os efeitos de verdade, criados uma vez para os materiais deles serem copiados. As luzes deles
## ficam apagadas: quem acende a luz, na hora certa, é `_light_up`.
func _spawn_effects() -> void:
	var at := _camera.global_position - _camera.global_basis.z * 8.0
	var rockets := RocketFx.new()
	_stage.add_child(rockets)
	rockets.call("_make_rocket")
	rockets.call("_on_exploded", 0, at)
	var nuke := NukeFx.new()
	_stage.add_child(nuke)
	nuke.warm(at)
	ImpactFx.streaks(_stage, at, ImpactFx.SPARK, 8)
	ImpactFx.splinters(_stage, at, ImpactFx.SPLINTER_RED)
	ImpactFx.blood(_stage, at, Vector3.FORWARD, 0.5, at.y - 1.0)
	ImpactFx.smoke(_stage, Vector3.ZERO)
	ImpactFx.sparks(_stage, Vector3.ZERO)
	ImpactFx.star(_stage, at, ImpactFx.SPARK)
	ImpactFx.ring(_stage, at, Vector3.UP, ImpactFx.PARRY_CYAN, 1.0)
	ImpactFx.stain(_stage, at, ImpactFx.BLOOD, 1.0, 1.0)
	WarpFx.fall(_stage, at)
	WarpFx.arrive(_stage, at)
	var crates := AmmoCrates.new()
	crates.set_physics_process(false)
	_stage.add_child(crates)
	for bullets: bool in [false, true]:
		crates.add_child(crates.call("_make_crate", bullets))
	_stage.add_child(BoostOrb.new())
	_stage.add_child(CasingFx.new())
	# Canos e pontas que acendem quando esquentam trocam de shader no meio da luta: todas as
	# combinações do material chapado, foscas ou metálicas, acesas ou não, opacas ou não.
	for metallic: float in [0.0, 0.8]:
		for emission: float in [0.0, 1.0]:
			for alpha: float in [1.0, 0.5]:
				LowPoly.part(_stage, BoxMesh.new(), LowPoly.material(Color(1, 1, 1, alpha), metallic, emission))
	LowPoly.part(_stage, BoxMesh.new(), LowPoly.ink_material(Color.BLACK))
	for light in _stage.find_children("*", "Light3D", true, false):
		(light as Light3D).visible = false


func _light_up() -> void:
	var light := OmniLight3D.new()
	light.omni_range = 600.0
	light.light_energy = 0.01
	light.shadow_enabled = false
	_camera.add_child(light)


## Desenha uma cópia pequena de cada combinação de material e tipo de malha debaixo de `node`.
func copy_materials(node: Node) -> void:
	if node == _camera or node == self:
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		_copy_mesh(node as MeshInstance3D)
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		_copy_multimesh(node as MultiMeshInstance3D)
	elif node is CPUParticles3D and (node as CPUParticles3D).mesh != null:
		_copy_particles(node as CPUParticles3D)
	elif node is CanvasItem and (node as CanvasItem).material != null:
		_copy_canvas(node as CanvasItem)
	for child in node.get_children():
		copy_materials(child)


func _is_new(key: String) -> bool:
	if _seen.has(key) or _warm.has(key):
		return false
	_seen[key] = true
	_warm[key] = true
	return true


## O que decide o shader de um material: dois do mesmo tipo compilam uma vez só.
static func _id(material: Material) -> String:
	if material == null:
		return "-"
	var key := str(material.get_instance_id())
	if material is StandardMaterial3D:
		key = _kind(material as StandardMaterial3D)
	elif material is ShaderMaterial and (material as ShaderMaterial).shader != null:
		key = "s%d" % (material as ShaderMaterial).shader.get_instance_id()
	_keep[key] = material
	return key + (">" + _id(material.next_pass) if material.next_pass != null else "")


func _copy_mesh(source: MeshInstance3D) -> void:
	var key := "%s%s,%s" % ["k" if source.skin != null else "m", _id(source.material_override), _id(source.material_overlay)]
	for i in source.mesh.get_surface_count():
		key += ",%s" % _id(source.get_active_material(i))
	if not _is_new(key):
		return
	var copy := MeshInstance3D.new()
	copy.mesh = source.mesh
	copy.material_override = source.material_override
	copy.material_overlay = source.material_overlay
	for i in source.get_surface_override_material_count():
		copy.set_surface_override_material(i, source.get_surface_override_material(i))
	_place(copy, source.mesh.get_aabb())


func _copy_multimesh(source: MultiMeshInstance3D) -> void:
	var mm := source.multimesh
	if mm.mesh == null or not _is_new("x%s,%s" % [_id(source.material_override), _id(mm.mesh.surface_get_material(0)) if mm.mesh.get_surface_count() > 0 else ""]):
		return
	var copy := MultiMeshInstance3D.new()
	copy.multimesh = _one_instance(mm.mesh, mm.use_colors, mm.use_custom_data)
	copy.material_override = source.material_override
	_place(copy, mm.mesh.get_aabb())


## Partículas de CPU são um MultiMesh com cor e dado próprio por partícula.
func _copy_particles(source: CPUParticles3D) -> void:
	var material := source.material_override
	if material == null and source.mesh.get_surface_count() > 0:
		material = source.mesh.surface_get_material(0)
	if not _is_new("p%s" % _id(material)):
		return
	var copy := MultiMeshInstance3D.new()
	copy.multimesh = _one_instance(source.mesh, true, true)
	copy.material_override = source.material_override
	_place(copy, source.mesh.get_aabb())


static func _one_instance(mesh: Mesh, colors: bool, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	if colors:
		mm.set_instance_color(0, Color.WHITE)
	return mm


## Fila de miudezas na frente da câmera, presas a ela.
func _place(copy: GeometryInstance3D, box: AABB) -> void:
	_camera.add_child(copy)
	_copies.append(copy)
	var column := _count % 24
	var row := (_count / 24) % 14
	copy.scale = Vector3.ONE * (COPY_SIZE / maxf(box.get_longest_axis_size(), 0.001))
	copy.position = Vector3((column - 11.5) * 0.12, (row - 6.5) * 0.12, -2.0) - box.get_center() * copy.scale.x
	_count += 1


## Telas de efeito (boost, vinheta, clarão): um quadradinho com o mesmo material, por baixo da capa.
func _copy_canvas(source: CanvasItem) -> void:
	if not _is_new("c%s" % _id(source.material)):
		return
	var rect := ColorRect.new()
	rect.material = source.material
	rect.size = Vector2(4, 4)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	move_child(rect, 0)


## Guarda um material de cada tipo da sessão e dos efeitos para o shader não ser descartado.
func _remember(node: Node) -> void:
	var materials: Array[Material] = []
	if node is GeometryInstance3D:
		materials.append((node as GeometryInstance3D).material_override)
		materials.append((node as GeometryInstance3D).material_overlay)
	var mesh: Mesh = null
	if node is MultiMeshInstance3D:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh
	elif node is MeshInstance3D or node is CPUParticles3D:
		mesh = node.get("mesh")
	if mesh != null:
		for i in mesh.get_surface_count():
			materials.append(mesh.surface_get_material(i))
	for m in materials:
		if m is StandardMaterial3D:
			_keep[_kind(m as StandardMaterial3D)] = m
	for child in node.get_children():
		_remember(child)


## O que decide o shader de um StandardMaterial3D neste jogo (cor e brilho não contam).
static func _kind(m: StandardMaterial3D) -> String:
	return str([m.shading_mode, m.transparency, m.blend_mode, m.billboard_mode, m.cull_mode, m.depth_draw_mode, m.diffuse_mode,
			m.specular_mode, m.emission_enabled, m.vertex_color_use_as_albedo, m.albedo_texture != null, m.no_depth_test,
			m.billboard_keep_scale, m.disable_receive_shadows, m.disable_fog, m.rim_enabled, m.texture_filter, m.grow])
