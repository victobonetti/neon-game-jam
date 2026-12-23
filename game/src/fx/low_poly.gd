class_name LowPoly
extends RefCounted
## Malhas procedurais das motos, pilotos e armas (ADR-83, era PS1 no ADR-15): curvas lisas, quinas
## chanfradas e sombra pintada. Usadas até existirem modelos feitos à mão (ADR-11).
## Tudo em coordenadas locais do nó que recebe a malha.


## Tubo que passa pelos pontos, com seção elíptica arredondada em cada ponto.
## `radii[i]` = (meia-largura, meia-altura) no ponto i. `roundness` 2 = elipse, maior = mais quadrado.
## `up_hint` orienta a "altura" das seções. Até 4 lados a peça é reta de propósito (frisos, pontas);
## daí para cima ela é lisa (ADR-83): mais lados, curva suave entre os pontos e normais contínuas.
static func tube(points: PackedVector3Array, radii: PackedVector2Array, sides: int = 6,
		roundness: float = 2.0, up_hint: Vector3 = Vector3.UP, caps: bool = true) -> ArrayMesh:
	var smooth := sides > 4
	var n := sides
	if smooth:
		var widest := 0.0
		for r in radii:
			widest = maxf(widest, maxf(r.x, r.y))
		n = 10 if widest < 0.03 else (16 if widest < 0.25 else 24)
		if points.size() > 2:
			var fine := _refine(points, radii)
			points = fine[0]
			radii = fine[1]
	var count := points.size()
	var rings: Array[PackedVector3Array] = []
	for i in count:
		var tangent := _tangent(points, i)
		var right := up_hint.cross(tangent)
		if right.length_squared() < 0.0001:
			right = Vector3.RIGHT.cross(tangent)
		right = right.normalized()
		var up := tangent.cross(right).normalized()
		var row := PackedVector3Array()
		for k in n:
			var a := TAU * (float(k) + 0.5) / float(n)
			var c := cos(a)
			var s := sin(a)
			var e := 2.0 / roundness
			var px := signf(c) * pow(absf(c), e) * radii[i].x
			var py := signf(s) * pow(absf(s), e) * radii[i].y
			row.append(points[i] + right * px + up * py)
		rings.append(row)
	var b := Build.new()
	if not smooth:
		for i in count - 1:
			for k in n:
				var k2 := (k + 1) % n
				b.flat_quad(rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k])
	else:
		# Normal de cada lado de cada trecho; os anéis em que o perfil dobra muito ficam com quina.
		var sides_n: Array[PackedVector3Array] = []
		for i in count - 1:
			var row := PackedVector3Array()
			for k in n:
				var around := (rings[i][(k + 1) % n] - rings[i][(k - 1 + n) % n]) + (rings[i + 1][(k + 1) % n] - rings[i + 1][(k - 1 + n) % n])
				var along := rings[i + 1][k] - rings[i][k]
				var normal := around.cross(along).normalized()
				if normal.dot(rings[i][k] + rings[i + 1][k] - points[i] - points[i + 1]) < 0.0:
					normal = -normal
				row.append(normal)
			sides_n.append(row)
		for i in count - 1:
			var base := b.verts.size()
			var crease_a := i == 0 or _crease(points, radii, i)
			var crease_b := i == count - 2 or _crease(points, radii, i + 1)
			for k in n:
				b.point(rings[i][k], sides_n[i][k] if crease_a else (sides_n[i][k] + sides_n[i - 1][k]).normalized())
			for k in n:
				b.point(rings[i + 1][k], sides_n[i][k] if crease_b else (sides_n[i][k] + sides_n[i + 1][k]).normalized())
			for k in n:
				var k2 := (k + 1) % n
				b.index.append_array([base + k, base + n + k2, base + k2, base + k, base + n + k, base + n + k2])
	if caps:
		b.cap(rings[0], points[0], true)
		b.cap(rings[count - 1], points[count - 1], false)
	return b.commit()


## O perfil muda de inclinação de repente neste ponto (degrau, aba): a quina fica marcada.
static func _crease(points: PackedVector3Array, radii: PackedVector2Array, i: int) -> bool:
	if i <= 0 or i >= points.size() - 1:
		return true
	var before := atan2(radii[i].length() - radii[i - 1].length(), points[i].distance_to(points[i - 1]) + 0.0001)
	var after := atan2(radii[i + 1].length() - radii[i].length(), points[i + 1].distance_to(points[i]) + 0.0001)
	return absf(after - before) > 0.75


## Mais anéis entre os pontos dados, numa curva suave que passa por eles.
static func _refine(points: PackedVector3Array, radii: PackedVector2Array) -> Array:
	var out_p := PackedVector3Array()
	var out_r := PackedVector2Array()
	var last := points.size() - 1
	var steps := 3 if last <= 4 else 2
	for i in last:
		var hard_a := _crease(points, radii, i)
		var hard_b := _crease(points, radii, i + 1)
		var pre := points[i] if hard_a else points[i - 1]
		var post := points[i + 1] if hard_b else points[i + 2]
		var rpre := radii[i] if hard_a else radii[i - 1]
		var rpost := radii[i + 1] if hard_b else radii[i + 2]
		var low := radii[i].min(radii[i + 1])
		var high := radii[i].max(radii[i + 1])
		for k in steps:
			var t := float(k) / steps
			out_p.append(points[i].cubic_interpolate(points[i + 1], pre, post, t))
			out_r.append(radii[i].cubic_interpolate(radii[i + 1], rpre, rpost, t).clamp(low, high))
	out_p.append(points[last])
	out_r.append(radii[last])
	return [out_p, out_r]


## Cilindro afunilado entre dois pontos.
static func frustum(a: Vector3, b: Vector3, radius_a: float, radius_b: float, sides: int = 6,
		up_hint: Vector3 = Vector3.UP) -> ArrayMesh:
	return tube(PackedVector3Array([a, b]), PackedVector2Array([Vector2(radius_a, radius_a), Vector2(radius_b, radius_b)]), sides, 2.0, up_hint)


## Caixa com centro, tamanho e orientação, com as quinas chanfradas: elas pegam a luz.
static func box(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> ArrayMesh:
	if _box_index.is_empty():
		_make_box_index()
	var h := size * 0.5
	var bevel := clampf(minf(h.x, minf(h.y, h.z)) * 0.35, 0.0, 0.025)
	var b := Build.new()
	for axis in 3:
		for bits in 8:
			var p := Vector3(-1.0 if bits & 1 == 0 else 1.0, -1.0 if bits & 2 == 0 else 1.0, -1.0 if bits & 4 == 0 else 1.0)
			var normal := Vector3.ZERO
			normal[axis] = p[axis]
			b.point(center + basis * (p * (h - Vector3.ONE * bevel) + normal * bevel), (basis * normal).normalized())
	b.index = _box_index
	return b.commit()


## Triângulos da caixa chanfrada, iguais para todas: 6 faces, 12 quinas e 8 cantos. O vértice
## `eixo * 8 + bits` é o canto `bits` (bit 0 = x, 1 = y, 2 = z) na face daquele eixo.
static var _box_index := PackedInt32Array()


static func _make_box_index() -> void:
	var at := func(i: int) -> Vector3:
		var bits := i % 8
		var p := Vector3(-1.0 if bits & 1 == 0 else 1.0, -1.0 if bits & 2 == 0 else 1.0, -1.0 if bits & 4 == 0 else 1.0)
		p[i / 8] *= 1.3
		return p
	var tri := func(i: int, j: int, k: int) -> void:
		var a: Vector3 = at.call(i)
		var b: Vector3 = at.call(j)
		var c: Vector3 = at.call(k)
		var out := (c - a).cross(b - a).dot(a + b + c) > 0.0
		_box_index.append_array([i, j, k] if out else [i, k, j])
	for axis in 3:
		var u := 1 << ((axis + 1) % 3)
		var v := 1 << ((axis + 2) % 3)
		for side: int in [0, 1 << axis]:
			var f := axis * 8 + side
			tri.call(f, f + u, f + u + v)
			tri.call(f, f + u + v, f + v)
		# Quinas ao longo de `axis`, entre as faces dos outros dois eixos.
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		for bits: int in [0, u, v, u + v]:
			var p := a1 * 8 + bits
			var q := a2 * 8 + bits
			tri.call(p, q, q + (1 << axis))
			tri.call(p, q + (1 << axis), p + (1 << axis))
	for bits in 8:
		tri.call(bits, 8 + bits, 16 + bits)


## Painel curvo (para-brisa): grade entre a borda de baixo e a de cima, abaulada para a frente.
static func curved_panel(bottom_center: Vector3, top_center: Vector3, half_width_bottom: float,
		half_width_top: float, bulge: float, columns: int = 6) -> ArrayMesh:
	var b := Build.new()
	var fine := columns * 2
	for r in 2:
		var center := bottom_center if r == 0 else top_center
		var half := half_width_bottom if r == 0 else half_width_top
		for i in fine + 1:
			var u := float(i) / float(fine) * 2.0 - 1.0
			var side := Vector3(half, 0.0, 2.0 * bulge * u)
			var normal := side.cross(top_center - bottom_center).normalized()
			b.point(center + Vector3(u * half, 0.0, -bulge * (1.0 - u * u)), -normal if normal.z > 0.0 else normal)
	for i in fine:
		var up := fine + 1
		b.index.append_array([i, up + i + 1, i + 1, i, up + i, up + i + 1])
	return b.commit()


## Pintura das motos, armaduras e armas (ADR-83): brilho de verniz, reflexo do céu e uma borda de
## luz que separa a peça do fundo. Cores quase pretas (borracha, couro) ficam foscas.
## `emission` > 0 deixa a cor acesa (luzes do painel, lanternas).
static func material(color: Color, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true  # sombra pintada na parte de baixo de cada peça
	m.metallic = metallic * 0.85
	m.roughness = 0.3 if metallic > 0.0 else (0.75 if color.get_luminance() < 0.03 else 0.38)
	m.metallic_specular = 0.5
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	else:
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.5
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Junta as peças soltas de `parent` que usam o mesmo material numa malha só: a moto continua igual
## e custa bem menos desenhos por quadro. `keep`: peças que se mexem, somem ou caem.
static func fuse(parent: Node3D, keep: Array = []) -> void:
	var groups := {}
	for child in parent.get_children():
		var node := child as MeshInstance3D
		if node == null or keep.has(node) or not node.visible or node.get_child_count() > 0 or node.get_script() != null \
				or node.material_override == null or not node.mesh is ArrayMesh:
			continue
		var key := node.material_override.get_instance_id()
		if not groups.has(key):
			groups[key] = []
		groups[key].append(node)
	for list: Array in groups.values():
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		for node: MeshInstance3D in list:
			st.append_from(node.mesh, 0, node.transform)
		var first: MeshInstance3D = list[0]
		first.transform = Transform3D.IDENTITY
		first.mesh = st.commit()
		for k in range(1, list.size()):
			parent.remove_child(list[k])
			(list[k] as Node).free()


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


## Junta vértices, normais e a sombra pintada (mais escuro virado para baixo) de uma malha.
class Build:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()

	func point(p: Vector3, normal: Vector3) -> void:
		var shade := lerpf(0.55, 1.0, smoothstep(-1.0, 0.45, normal.y))
		verts.append(p)
		normals.append(normal)
		colors.append(Color(shade, shade, shade))

	## a, b, c, d em sentido anti-horário visto de fora; a frente no Godot é o horário.
	func flat_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		var base := verts.size()
		var normal := (b - a).cross(d - a)
		if normal.length_squared() < 1e-14:
			normal = (c - b).cross(d - b)
		normal = normal.normalized()
		for p: Vector3 in [a, b, c, d]:
			point(p, normal)
		index.append_array([base, base + 2, base + 1, base, base + 3, base + 2])

	func cap(ring: PackedVector3Array, center: Vector3, start: bool) -> void:
		var n := ring.size()
		var normal := (ring[0] - center).cross(ring[n / 4] - center).normalized()
		if start:
			normal = -normal
		var base := verts.size()
		point(center, normal)
		for p in ring:
			point(p, normal)
		for k in n:
			var k2 := (k + 1) % n
			index.append_array([base, base + 1 + k, base + 1 + k2] if start else [base, base + 1 + k2, base + 1 + k])

	func commit() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
