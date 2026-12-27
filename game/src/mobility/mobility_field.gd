class_name MobilityField
extends Node3D
## O campo de provas (ADR-179): um plano aberto de 1 km com um slalom, as larguras reais do Anel e da LINHA ZERO
## para comparar, e alvos para atirar andando. Coordenadas em (x, z) do mundo; a largada olha para −Z.
## Com `arena`, é a do PvP (ADR-181): uma roda de 150 m com blocos para se esconder.

const BOUND := 500.0
const WALL := 1.1
const RING_AT := Vector2(250.0, 0.0)
const RING_R := 90.0  ## o raio e a meia largura do Anel
const RING_HALF := 14.0
const RING_PARTS := 64
const LANE_HALF := 6.0  ## a meia largura da LINHA ZERO
const LANE: Array[Vector2] = [Vector2(-90, 60), Vector2(-90, -70), Vector2(-120, -160), Vector2(-120, -250), Vector2(-75, -330), Vector2(-75, -430)]
const TARGET_AT := Vector2(0.0, -330.0)
const TARGET_R := 1.1  ## m em volta do meio que o tiro pega
const ARENA_R := 75.0
const COVER_HIGH := 3.2
const RED := Color(0.95, 0.12, 0.18)
const CREAM := Color(0.93, 0.87, 0.8)
const GOLD := Color(1.0, 0.82, 0.32)

var arena := false
var high := WALL
var bound := BOUND
var walls: Array[PackedVector2Array] = []
var targets: Array[Node3D] = []
var _lit: Array[float] = []
var _t := 0.0


func _init(p_arena := false) -> void:
	arena = p_arena
	if arena:
		high = COVER_HIGH
		bound = ARENA_R + 5.0
		walls = _arena_walls()
	else:
		walls = _ring_walls() + _lane_walls()


## Os blocos da arena: [meio, meio tamanho, giro]. Igual para os quatro lados.
static func covers() -> Array:
	var out := [[Vector2.ZERO, Vector2(5.0, 5.0), PI / 4.0]]
	for i in 4:
		var a := TAU * i / 4.0
		out.append([Vector2.from_angle(a) * 27.0, Vector2(1.2, 6.0), a])
		out.append([Vector2.from_angle(a + PI / 4.0) * 46.0, Vector2(3.5, 3.5), a])
		out.append([Vector2.from_angle(a) * 54.0, Vector2(4.5, 1.2), a])
	return out


static func _arena_walls() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for i in RING_PARTS:
		out.append(PackedVector2Array([Vector2.from_angle(TAU * i / RING_PARTS) * ARENA_R, Vector2.from_angle(TAU * (i + 1) / RING_PARTS) * ARENA_R]))
	for c: Array in covers():
		var half: Vector2 = c[1]
		var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
		for i in 4:
			out.append(PackedVector2Array([c[0] + (corners[i] as Vector2).rotated(c[2]), c[0] + (corners[(i + 1) % 4] as Vector2).rotated(c[2])]))
	return out


## Os dois muros do Anel, com uma entrada de frente para a largada.
static func _ring_walls() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for r: float in [RING_R - RING_HALF, RING_R + RING_HALF]:
		for i in RING_PARTS:
			var a := TAU * i / RING_PARTS
			var b := TAU * (i + 1) / RING_PARTS
			if r > RING_R and absf(wrapf((a + b) * 0.5 - PI, -PI, PI)) < 0.2:
				continue
			out.append(PackedVector2Array([RING_AT + Vector2.from_angle(a) * r, RING_AT + Vector2.from_angle(b) * r]))
	return out


static func _lane_walls() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for side: float in [-1.0, 1.0]:
		var line: Array[Vector2] = []
		for i in LANE.size():
			var into := (LANE[i] - LANE[maxi(0, i - 1)]).normalized() if i > 0 else (LANE[1] - LANE[0]).normalized()
			var away := (LANE[i + 1] - LANE[i]).normalized() if i < LANE.size() - 1 else into
			var mid := (into + away).normalized()
			line.append(LANE[i] + mid.orthogonal() * side * LANE_HALF / mid.dot(into))
		for i in line.size() - 1:
			out.append(PackedVector2Array([line[i], line[i + 1]]))
	return out


func _ready() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE * 2400.0
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://src/mobility/mobility_floor.gdshader")
	_show(floor_mesh, ground)
	var edge := walls.duplicate()
	var c := BOUND + 1.0
	for w: Array in [] if arena else [[-c, -c, c, -c], [c, -c, c, c], [c, c, -c, c], [-c, c, -c, -c]]:
		edge.append(PackedVector2Array([Vector2(w[0], w[1]), Vector2(w[2], w[3])]))
	_show(_wall_mesh(edge), _flat(true))
	_blocks()
	if arena:
		for cover: Array in covers():
			var lid := BoxMesh.new()
			lid.size = Vector3(cover[1].x * 2.0, 0.1, cover[1].y * 2.0)
			var top := _show(lid, _flat(false, Color(0.2, 0.15, 0.27)))
			top.transform = Transform3D(Basis(Vector3.UP, -float(cover[2])), Vector3(cover[0].x, high - 0.06, cover[0].y))
		return
	_posts()
	for spec: Array in [["ANEL  •  28 m", Vector2(125.0, 0.0), RED], ["LINHA ZERO  •  12 m", Vector2(-90.0, 66.0), RED], ["SLALOM", Vector2(0.0, -46.0), CREAM], ["ALVOS", Vector2(0.0, -272.0), GOLD]]:
		var sign := Label3D.new()
		sign.text = spec[0]
		sign.font_size = 96
		sign.pixel_size = 0.03
		sign.modulate = spec[2]
		sign.outline_size = 18
		sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sign.position = Vector3(spec[1].x, 6.0, spec[1].y)
		add_child(sign)
	for i in 8:
		_target()


static func _flat(vertex := false, color := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = vertex
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _show(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _wall_mesh(list: Array[PackedVector2Array]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for w in list:
		for band: Array in [[0.0, high - 0.16, RED.darkened(0.8)], [high - 0.16, high, RED]]:
			for k: int in [0, 1, 2, 2, 1, 3]:
				var p := w[k % 2]
				st.set_color(band[2])
				st.add_vertex(Vector3(p.x, band[k / 2], p.y))
	return st.commit()


## O slalom: postes em linha, 25 m um do outro. Não seguram a moto.
func _posts() -> void:
	var post := CylinderMesh.new()
	post.top_radius = 0.09
	post.bottom_radius = 0.16
	post.height = 2.2
	post.radial_segments = 6
	post.rings = 0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = post
	mm.instance_count = 8
	for i in 8:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.1, -60.0 - 25.0 * i)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _flat(false, CREAM)
	add_child(node)


## Torres ao longe: sem elas não dá para sentir a velocidade nem o giro.
func _blocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 179
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = 120
	for i in 120:
		var a := TAU * i / 120.0
		var ray := Vector2.from_angle(a)
		var at := ray * (((110.0 if arena else BOUND) + rng.randf_range(20.0, 120.0)) / maxf(absf(ray.x), absf(ray.y)))
		var h := rng.randf_range(12.0, 70.0)
		var w := rng.randf_range(10.0, 26.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a).scaled_local(Vector3(w, h, w)), Vector3(at.x, h * 0.5, at.y)))
		mm.set_instance_color(i, RED if i % 15 == 4 else (CREAM.darkened(0.45) if i % 11 == 5 else Color(0.2, 0.15, 0.27)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _flat(true)
	add_child(node)


func _target() -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.45
	body.height = 2.0
	body.radial_segments = 10
	body.rings = 2
	var node := _show(body, _flat(false, RED))
	targets.append(node)
	_lit.append(0.0)
	_place(targets.size() - 1)


## Cinco parados em roda; três correndo em volta, dois para um lado e um para o outro.
func _place(i: int) -> void:
	var a := TAU * i / 5.0
	var r := 24.0
	if i >= 5:
		r = 42.0
		a = TAU * i / 3.0 + _t * (22.0 / r) * (-1.0 if i == 6 else 1.0)
	var at := TARGET_AT + Vector2.from_angle(a) * r
	targets[i].position = Vector3(at.x, 1.0, at.y)


func step(delta: float) -> void:
	_t += delta
	for i in targets.size():
		if i >= 5:
			_place(i)
		if _lit[i] > 0.0:
			_lit[i] -= delta
			(targets[i].get("material_override") as StandardMaterial3D).albedo_color = GOLD if _lit[i] > 0.0 else RED


## O primeiro ponto do raio: um corpo, um muro, o chão ou 300 m à frente. Devolve [ponto, corpo ou −1].
## `bodies` são os meios deles; `skip`, os metros até passar da própria moto.
func aim(from: Vector3, way: Vector3, bodies: Array[Vector3], skip: float) -> Array:
	var reach := clear(from + way * skip, way, 300.0) + skip
	var found := -1
	for i in bodies.size():
		var along := (bodies[i] - from).dot(way)
		if along > skip and along < reach and (from + way * along).distance_to(bodies[i]) < TARGET_R:
			reach = along
			found = i
	return [from + way * reach, found]


## Quantos metros o raio anda até o chão ou um muro, no máximo `reach`.
func clear(from: Vector3, way: Vector3, reach: float) -> float:
	if way.y < -0.001:
		reach = minf(reach, -from.y / way.y)
	var a := Vector2(from.x, from.z)
	var flat := Vector2(way.x, way.z)
	if flat.length() < 0.001:
		return reach
	for w in walls:
		var cross: Variant = Geometry2D.segment_intersects_segment(a, a + flat * reach, w[0], w[1])
		if cross != null:
			var along := a.distance_to(cross) / flat.length()
			if from.y + way.y * along < high:
				reach = along
	return reach


func spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for t in targets:
		out.append(t.position)
	return out


func light(i: int) -> void:
	_lit[i] = 0.35
	(targets[i].get("material_override") as StandardMaterial3D).albedo_color = GOLD
