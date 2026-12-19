class_name LowPoly
extends RefCounted
## Malhas low-poly procedurais no estilo PS1 (ADR-15): poucas faces, sombreamento facetado.
## Usadas nos placeholders 3D do M1 até existirem modelos feitos à mão (ADR-11).
## Tudo em coordenadas locais do nó que recebe a malha.


## Tubo que passa pelos pontos, com seção elíptica arredondada em cada ponto.
## `radii[i]` = (meia-largura, meia-altura) no ponto i. `roundness` 2 = elipse, maior = mais quadrado.
## `up_hint` orienta a "altura" das seções.
static func tube(points: PackedVector3Array, radii: PackedVector2Array, sides: int = 6,
		roundness: float = 2.0, up_hint: Vector3 = Vector3.UP, caps: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rings: Array[PackedVector3Array] = []
	var count := points.size()
	for i in count:
		var tangent := _tangent(points, i)
		var right := up_hint.cross(tangent)
		if right.length_squared() < 0.0001:
			right = Vector3.RIGHT.cross(tangent)
		right = right.normalized()
		var up := tangent.cross(right).normalized()
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU * (float(k) + 0.5) / float(sides)
			var c := cos(a)
			var s := sin(a)
			var e := 2.0 / roundness
			var px := signf(c) * pow(absf(c), e) * radii[i].x
			var py := signf(s) * pow(absf(s), e) * radii[i].y
			ring.append(points[i] + right * px + up * py)
		rings.append(ring)
	for i in count - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			_quad(st, rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k])
	if caps:
		_cap(st, rings[0], points[0], true)
		_cap(st, rings[count - 1], points[count - 1], false)
	st.generate_normals()
	return st.commit()


## Cilindro afunilado entre dois pontos.
static func frustum(a: Vector3, b: Vector3, radius_a: float, radius_b: float, sides: int = 6,
		up_hint: Vector3 = Vector3.UP) -> ArrayMesh:
	return tube(PackedVector3Array([a, b]), PackedVector2Array([Vector2(radius_a, radius_a), Vector2(radius_b, radius_b)]), sides, 2.0, up_hint)


## Caixa com centro, tamanho e orientação.
static func box(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var h := size * 0.5
	var c: Array[Vector3] = []
	for z: float in [-h.z, h.z]:
		for y: float in [-h.y, h.y]:
			for x: float in [-h.x, h.x]:
				c.append(center + basis * Vector3(x, y, z))
	# índices: bit0 = x, bit1 = y, bit2 = z
	_quad(st, c[0], c[2], c[3], c[1])  # trás (−z)
	_quad(st, c[4], c[5], c[7], c[6])  # frente (+z)
	_quad(st, c[0], c[4], c[6], c[2])  # esquerda
	_quad(st, c[1], c[3], c[7], c[5])  # direita
	_quad(st, c[2], c[6], c[7], c[3])  # cima
	_quad(st, c[0], c[1], c[5], c[4])  # baixo
	st.generate_normals()
	return st.commit()


## Painel curvo (para-brisa): grade entre a borda de baixo e a de cima, abaulada para a frente.
static func curved_panel(bottom_center: Vector3, top_center: Vector3, half_width_bottom: float,
		half_width_top: float, bulge: float, columns: int = 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rows: Array[PackedVector3Array] = []
	for r in 2:
		var center := bottom_center if r == 0 else top_center
		var half := half_width_bottom if r == 0 else half_width_top
		var row := PackedVector3Array()
		for i in columns + 1:
			var u := float(i) / float(columns) * 2.0 - 1.0
			row.append(center + Vector3(u * half, 0.0, -bulge * (1.0 - u * u)))
		rows.append(row)
	for i in columns:
		_quad(st, rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i])
	st.generate_normals()
	return st.commit()


## Material chapado do PS1. `emission` > 0 deixa a cor acesa (luzes do painel, lanternas).
static func material(color: Color, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = 0.45 if metallic > 0.0 else 0.85
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX if metallic > 0.0 else BaseMaterial3D.SPECULAR_DISABLED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Cria o nó com a malha e o material, sem sombra (view model).
static func part(parent: Node3D, mesh: Mesh, mat: Material, name: String = "") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if name != "":
		node.name = name
	parent.add_child(node)
	return node


static func _tangent(points: PackedVector3Array, i: int) -> Vector3:
	var count := points.size()
	var a := points[maxi(i - 1, 0)]
	var b := points[mini(i + 1, count - 1)]
	var t := b - a
	return t.normalized() if t.length_squared() > 0.0 else Vector3.FORWARD


## Quadrilátero a, b, c, d (anti-horário visto de fora); emitido em sentido horário, que é a frente no Godot.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)
	st.add_vertex(a)
	st.add_vertex(d)
	st.add_vertex(c)


static func _cap(st: SurfaceTool, ring: PackedVector3Array, center: Vector3, start: bool) -> void:
	var n := ring.size()
	for k in n:
		var k2 := (k + 1) % n
		if start:
			st.add_vertex(center)
			st.add_vertex(ring[k])
			st.add_vertex(ring[k2])
		else:
			st.add_vertex(center)
			st.add_vertex(ring[k2])
			st.add_vertex(ring[k])
