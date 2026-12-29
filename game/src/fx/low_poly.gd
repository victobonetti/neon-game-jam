class_name LowPoly
extends RefCounted
## Malhas procedurais das motos, pilotos e armas (ADR-83, ADR-85): curvas lisas, quinas chanfradas,
## sombra pintada e um acabamento só, `paint.gdshader`, com contorno de nanquim. Usadas até existirem modelos feitos à mão (ADR-11).
## Tudo em coordenadas locais do nó que recebe a malha.


## Peças e malhas juntadas já feitas (ADR-99): montar uma moto custava dezenas de ms todas as vezes. São
## compartilhadas: quem precisar mudar uma malha faz a sua.
static var _made := {}
static var _baked := {}


## Tubo que passa pelos pontos, com seção elíptica arredondada em cada ponto.
## `radii[i]` = (meia-largura, meia-altura) no ponto i. `roundness` 2 = elipse, maior = mais quadrado.
## `up_hint` orienta a "altura" das seções. Até 4 lados a peça é reta de propósito (frisos, pontas);
## daí para cima ela é lisa (ADR-83): mais lados, curva suave entre os pontos e normais contínuas.
static func tube(points: PackedVector3Array, radii: PackedVector2Array, sides: int = 6,
		roundness: float = 2.0, up_hint: Vector3 = Vector3.UP, caps: bool = true) -> ArrayMesh:
	var key := [&"tube", points, radii, sides, roundness, up_hint, caps]
	if not _made.has(key):
		_made[key] = _tube(points, radii, sides, roundness, up_hint, caps)
	return _made[key]


static func _tube(points: PackedVector3Array, radii: PackedVector2Array, sides: int, roundness: float, up_hint: Vector3, caps: bool) -> ArrayMesh:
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
	var key := [&"box", center, size, basis]
	if not _made.has(key):
		_made[key] = _box(center, size, basis)
	return _made[key]


static func _box(center: Vector3, size: Vector3, basis: Basis) -> ArrayMesh:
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


## Peça torneada: gira o perfil em volta de `axis`. `profile[i]` = (distância ao longo do eixo, raio).
## Quinas do perfil com mais de ~40° ficam marcadas; o resto é liso.
static func lathe(center: Vector3, axis: Vector3, profile: PackedVector2Array, sides: int = 20) -> ArrayMesh:
	var key := [&"lathe", center, axis, profile, sides]
	if not _made.has(key):
		_made[key] = _lathe(center, axis, profile, sides)
	return _made[key]


static func _lathe(center: Vector3, axis: Vector3, profile: PackedVector2Array, sides: int) -> ArrayMesh:
	var z := axis.normalized()
	var x := (Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).cross(z).normalized()
	var y := z.cross(x)
	var last := profile.size() - 1
	var flat := PackedVector2Array()  # normal de cada trecho no plano (eixo, raio)
	for i in last:
		var d := profile[i + 1] - profile[i]
		flat.append(Vector2(-d.y, d.x).normalized())
	var b := Build.new()
	for i in last:
		var na := flat[i]
		var nb := flat[i]
		if i > 0 and flat[i].dot(flat[i - 1]) > 0.76:
			na = (flat[i] + flat[i - 1]).normalized()
		if i < last - 1 and flat[i].dot(flat[i + 1]) > 0.76:
			nb = (flat[i] + flat[i + 1]).normalized()
		var base := b.verts.size()
		for k in sides + 1:
			var a := TAU * k / sides
			var out := x * cos(a) + y * sin(a)
			b.point(center + z * profile[i].x + out * profile[i].y, z * na.x + out * na.y)
			b.point(center + z * profile[i + 1].x + out * profile[i + 1].y, z * nb.x + out * nb.y)
		for k in sides:
			var q := base + k * 2
			if profile[i].y > 0.0001:
				b.index.append_array([q, q + 3, q + 2] if profile[i + 1].y > 0.0001 else [q, q + 1, q + 2])
			if profile[i + 1].y > 0.0001:
				b.index.append_array([q, q + 1, q + 3])
	return b.commit()


## Chapa recortada: o contorno (anti-horário ou não) no plano XY de `xf`, com a espessura em Z e as
## quinas chanfradas.
static func plate(outline: PackedVector2Array, thick: float, bevel: float = 0.006, xf: Transform3D = Transform3D.IDENTITY) -> ArrayMesh:
	var key := [&"plate", outline, thick, bevel, xf]
	if not _made.has(key):
		_made[key] = _plate(outline, thick, bevel, xf)
	return _made[key]


static func _plate(outline: PackedVector2Array, thick: float, bevel: float, xf: Transform3D) -> ArrayMesh:
	var pts := outline.duplicate()
	if Geometry2D.is_polygon_clockwise(pts):
		pts.reverse()
	var n := pts.size()
	var inner := PackedVector2Array()
	var side := PackedVector2Array()
	for i in n:
		var e := (pts[(i + 1) % n] - pts[i]).normalized()
		side.append(Vector2(e.y, -e.x))  # para fora
	for i in n:
		var m := side[i] + side[(i - 1 + n) % n]
		inner.append(pts[i] - m / maxf(m.length_squared() * 0.5, 0.35) * bevel)
	var tris := Geometry2D.triangulate_polygon(inner)
	var h := thick * 0.5
	var b := Build.new()
	var put := func(p: Vector2, z: float, normal: Vector3) -> void:
		b.point(xf * Vector3(p.x, p.y, z), (xf.basis * normal).normalized())
	for s: float in [1.0, -1.0]:
		var base := b.verts.size()
		for p in inner:
			put.call(p, h * s, Vector3(0, 0, s))
		for t in range(0, tris.size(), 3):
			var o := (inner[tris[t + 1]] - inner[tris[t]]).cross(inner[tris[t + 2]] - inner[tris[t]]) * s
			b.index.append_array([base + tris[t], base + tris[t + 2], base + tris[t + 1]] if o > 0.0 else [base + tris[t], base + tris[t + 1], base + tris[t + 2]])
	for i in n:
		var j := (i + 1) % n
		var out := Vector3(side[i].x, side[i].y, 0.0)
		var base := b.verts.size()
		for p: Vector2 in [pts[i], pts[j]]:
			put.call(p, h - bevel, out)
			put.call(p, -h + bevel, out)
		b.index.append_array([base, base + 3, base + 1, base, base + 2, base + 3])
		for s: float in [1.0, -1.0]:
			var c := b.verts.size()
			for q: int in [i, j]:
				put.call(inner[q], h * s, Vector3(0, 0, s))
				put.call(pts[q], (h - bevel) * s, out)
			b.index.append_array([c, c + 3, c + 1, c, c + 2, c + 3] if s > 0.0 else [c, c + 1, c + 3, c, c + 3, c + 2])
	return b.commit()


## Sólido facetado (ADR-186): o menor bloco convexo que contém os pontos, com todas as quinas chanfradas. É a forma
## das blindagens: poucos pontos, faces retas e o chanfro que pega a luz.
static func solid(points: PackedVector3Array, bevel: float = 0.008) -> ArrayMesh:
	var key := [&"solid", points, bevel]
	if not _made.has(key):
		_made[key] = _solid(points, bevel)
	return _made[key]


static func _solid(points: PackedVector3Array, bevel: float) -> ArrayMesh:
	var middle := Vector3.ZERO
	for p in points:
		middle += p / points.size()
	# Faces: todo plano que passa por três pontos e deixa os outros do mesmo lado.
	var planes: Array[Plane] = []
	var faces: Array[PackedInt32Array] = []
	var n := points.size()
	var masks := PackedInt64Array()  # pontos de cada face, um bit cada
	for i in n:
		var pi := points[i]
		for j in range(i + 1, n):
			var edge := points[j] - pi
			for k in range(j + 1, n):
				var three := 1 << i | 1 << j | 1 << k
				var known := false
				for mask in masks:
					if mask & three == three:
						known = true
						break
				if known:
					continue
				var normal := edge.cross(points[k] - pi)
				if normal.length_squared() < 1e-12:
					continue
				normal = normal.normalized()
				var d := normal.dot(pi)
				if normal.dot(middle) > d:
					normal = -normal
					d = -d
				var on := 0
				for m in n:
					var off := normal.dot(points[m]) - d
					if off > 0.0004:
						on = -1
						break
					if off > -0.0004:
						on |= 1 << m
				if on < 0:
					continue
				var list := PackedInt32Array()
				for m in n:
					if on >> m & 1:
						list.append(m)
				masks.append(on)
				planes.append(Plane(normal, d))
				faces.append(list)
	var b := Build.new()
	var corner := {}  # [face, ponto] → vértice
	var edges := {}  # [ponto, ponto] → faces
	var around := {}  # ponto → faces
	for f in faces.size():
		var normal := planes[f].normal
		var c := Vector3.ZERO
		for m in faces[f]:
			c += points[m] / faces[f].size()
		var u := (points[faces[f][0]] - c).normalized()
		var v := normal.cross(u)
		var ring := Array(faces[f])
		ring.sort_custom(func(p: int, q: int) -> bool:
			return atan2((points[p] - c).dot(v), (points[p] - c).dot(u)) < atan2((points[q] - c).dot(v), (points[q] - c).dot(u)))
		# Ponto no meio de uma aresta não é canto.
		ring = ring.filter(func(p: int) -> bool:
			var at := ring.find(p)
			var a := points[p] - points[ring[at - 1]]
			var z := points[ring[(at + 1) % ring.size()]] - points[p]
			return a.normalized().cross(z.normalized()).length() > 0.002)
		var size := ring.size()
		if size < 3:
			continue
		var base := b.verts.size()
		for i in size:
			var p := points[ring[i]]
			var back := (points[ring[i - 1]] - p).normalized()
			var next := (points[ring[(i + 1) % size]] - p).normalized()
			var open := maxf(0.25, back.cross(next).length())
			var inset := (back + next) * bevel / open
			var far := c - p
			if inset.length() > far.length() * 0.42 or inset.dot(far) <= 0.0:
				inset = far * minf(0.42, bevel / maxf(far.length(), 0.0001))
			corner[Vector2i(f, ring[i])] = b.verts.size()
			b.point(p + inset, normal)
			var e := Vector2i(mini(ring[i], ring[(i + 1) % size]), maxi(ring[i], ring[(i + 1) % size]))
			edges[e] = (edges.get(e, []) as Array) + [f]
			around[ring[i]] = (around.get(ring[i], []) as Array) + [f]
		for i in range(1, size - 1):
			b.index.append_array([base, base + i + 1, base + i])
	var tri := func(i: int, j: int, k: int) -> void:
		var out := b.normals[i] + b.normals[j] + b.normals[k]
		var way := (b.verts[k] - b.verts[i]).cross(b.verts[j] - b.verts[i])
		if way.length_squared() > 1e-14:
			b.index.append_array([i, j, k] if way.dot(out) > 0.0 else [i, k, j])
	for e: Vector2i in edges:
		var f: Array = edges[e]
		if f.size() == 2:
			var q := [corner[Vector2i(f[0], e.x)], corner[Vector2i(f[0], e.y)], corner[Vector2i(f[1], e.y)], corner[Vector2i(f[1], e.x)]]
			tri.call(q[0], q[1], q[2])
			tri.call(q[0], q[2], q[3])
	for p: int in around:
		var f: Array = around[p]
		var out := (points[p] - middle).normalized()
		var u := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := out.cross(u)
		f.sort_custom(func(g: int, h: int) -> bool: return atan2(planes[g].normal.dot(v), planes[g].normal.dot(u)) < atan2(planes[h].normal.dot(v), planes[h].normal.dot(u)))
		for i in range(1, f.size() - 1):
			tri.call(corner[Vector2i(f[0], p)], corner[Vector2i(f[i], p)], corner[Vector2i(f[i + 1], p)])
	return b.commit()


## Cabeça de parafuso sextavada, apontada para `normal`.
static func bolt(at: Vector3, normal: Vector3, radius: float = 0.006, height: float = 0.004) -> ArrayMesh:
	return lathe(at, normal, PackedVector2Array([Vector2(0.0, radius), Vector2(height * 0.6, radius), Vector2(height, radius * 0.7), Vector2(height, 0.0)]), 6)


## Mola: fio enrolado de `a` até `b`.
static func coil(a: Vector3, b: Vector3, radius: float, wire: float, turns: float) -> ArrayMesh:
	var z := (b - a).normalized()
	var x := (Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).cross(z).normalized()
	var y := z.cross(x)
	var points := PackedVector3Array()
	var radii := PackedVector2Array()
	var steps := int(turns * 9.0)
	for i in steps + 1:
		var t := float(i) / steps
		points.append(a.lerp(b, t) + (x * cos(TAU * turns * t) + y * sin(TAU * turns * t)) * radius)
		radii.append(Vector2(wire, wire))
	return tube(points, radii, 4)


enum Finish { AUTO = -1, PAINT, STEEL, RUBBER, WOOD, TYRE, CLOTH, PLAIN, RUST }

const PAINT := preload("res://src/fx/paint.gdshader")
const INK := preload("res://src/fx/ink.gdshader")

## Para `plate`: contorno dado em (z, y), visto de lado, com a espessura em X.
const SIDE := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)

static var _shared: ShaderMaterial  ## material de todas as malhas juntadas sem pintura de equipe
static var _inks := {}


## Material das motos, armaduras e armas (ADR-85): `paint.gdshader`, com a matéria escolhida pela cor
## e pelo metal (ou por `finish`). `emission` > 0 (luzes) e transparência continuam num material
## comum, que quem chama pode mexer.
static func material(color: Color, metallic: float = 0.0, emission: float = 0.0, finish: Finish = Finish.AUTO) -> Material:
	if emission <= 0.0 and color.a >= 1.0:
		return paint(color, metallic, finish)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true  # sombra pintada na parte de baixo de cada peça
	m.metallic = metallic * 0.85
	m.roughness = 0.3 if metallic > 0.0 else 0.38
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


## Pintura que muda durante o jogo (cano que fica em brasa): `fuse` a deixa solta. Mexa nela por `glow`.
static func hot(color: Color, metallic: float = 0.8) -> ShaderMaterial:
	var m := paint(color, metallic)
	m.set_meta(&"live", true)
	return m


## `heat` 0 a 1: a peça vai do aço à brasa.
static func glow(m: ShaderMaterial, heat: float, energy: float = 3.0) -> void:
	m.set_shader_parameter("heat", heat * energy)
	m.set_shader_parameter("heat_tint", heat)


static func paint(color: Color, metallic: float = 0.0, finish: Finish = Finish.AUTO) -> ShaderMaterial:
	if finish == Finish.AUTO:
		if metallic >= 0.4:
			finish = Finish.STEEL
		else:
			finish = Finish.RUBBER if color.get_luminance() < 0.03 else Finish.PAINT
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("metal", metallic)
	m.set_shader_parameter("rough", 0.3 if finish == Finish.STEEL else 0.34)
	m.set_shader_parameter("kind", float(finish))
	return m


## Junta as peças soltas de `parent`: as pintadas viram uma malha só, com a matéria de cada uma
## guardada nos vértices, e as acesas uma por material. A moto continua igual e custa bem menos
## desenhos por quadro. `keep`: peças que se mexem, somem ou caem.
## `ink`: cor do contorno de longe (transparente = sem contorno). `livery`: parâmetros da pintura de
## equipe (`paint.gdshader`); só entra nas peças marcadas por `painted`.
static func fuse(parent: Node3D, keep: Array = [], ink: Color = Color.TRANSPARENT, livery: Dictionary = {}) -> MeshInstance3D:
	var groups := {}
	var solid: Array[MeshInstance3D] = []
	for child in parent.get_children():
		var node := child as MeshInstance3D
		if node == null or keep.has(node) or not node.visible or node.get_child_count() > 0 or node.get_script() != null \
				or node.material_override == null or not node.mesh is ArrayMesh:
			continue
		var mat := node.material_override
		if mat is ShaderMaterial:
			if (mat as ShaderMaterial).shader == PAINT and not mat.has_meta(&"live"):
				solid.append(node)
			continue
		var key := mat.get_instance_id()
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
	if solid.is_empty():
		return null
	# Muita coisa miúda (parafusos, furos, elos): vai para uma malha à parte, sem contorno, que some
	# de longe.
	var big: Array[MeshInstance3D] = []
	var small: Array[MeshInstance3D] = []
	for node in solid:
		if (node.transform * node.mesh.get_aabb()).get_longest_axis_size() < DETAIL_SIZE:
			small.append(node)
		else:
			big.append(node)
	if small.size() < DETAIL_MIN or big.is_empty():
		big = solid
		small = []
	var mat := _baked_material(livery)
	var body := _baked_part(parent, big, mat)
	if not small.is_empty():
		var detail := _baked_part(parent, small, mat)
		detail.visibility_range_end = DETAIL_RANGE
		detail.set_meta(&"detail", true)
	if ink.a > 0.0:
		var line := part(parent, body.mesh, ink_material(ink))
		line.lod_bias = 0.5  # o traço aguenta uma malha mais simples
		line.set_meta(&"ink", true)
	for node in solid:
		parent.remove_child(node)
		node.free()
	return body


const DETAIL_SIZE := 0.06  ## m: peça menor que isto só se vê de perto
const DETAIL_MIN := 12
const DETAIL_RANGE := 32.0


static func _baked_part(parent: Node3D, nodes: Array[MeshInstance3D], mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _bake(nodes)
	node.material_override = mat
	node.lod_bias = 0.7
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func _baked_material(livery: Dictionary) -> ShaderMaterial:
	if livery.is_empty() and _shared != null:
		return _shared
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	m.set_shader_parameter("baked", true)
	for key: String in livery:
		m.set_shader_parameter(key, livery[key])
	if livery.is_empty():
		_shared = m
	return m


static func ink_material(far: Color) -> ShaderMaterial:
	if not _inks.has(far):
		var m := ShaderMaterial.new()
		m.shader = INK
		m.set_shader_parameter("far_ink", far)
		_inks[far] = m
	return _inks[far]


## A mesma moto, lança ou arma montada de novo usa a malha que já existe.
static func _bake(nodes: Array[MeshInstance3D]) -> ArrayMesh:
	var key := []
	for node in nodes:
		var mat := node.material_override as ShaderMaterial
		key.append_array([node.mesh.get_instance_id(), node.transform, mat.get_shader_parameter("albedo"), mat.get_shader_parameter("kind"),
				mat.get_shader_parameter("metal"), mat.get_shader_parameter("rough"), node.has_meta(&"livery"), node.get_meta(&"part", 0)])
	if not _baked.has(key):
		_baked[key] = _join(nodes)
	return _baked[key]


static func _join(nodes: Array[MeshInstance3D]) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for node in nodes:
		var mat := node.material_override as ShaderMaterial
		var color: Color = mat.get_shader_parameter("albedo")
		var arrays := node.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var base := verts.size()
		if node.transform != Transform3D.IDENTITY:
			v = node.transform * v
			nrm = Transform3D(node.transform.basis.orthonormalized(), Vector3.ZERO) * nrm
		verts.append_array(v)
		normals.append_array(nrm)
		for c: Color in arrays[Mesh.ARRAY_COLOR] as PackedColorArray:
			colors.append(Color(color.r, color.g, color.b, c.r))
		var a := PackedVector2Array()
		a.resize(v.size())
		a.fill(Vector2(mat.get_shader_parameter("kind"), mat.get_shader_parameter("metal")))
		uv.append_array(a)
		a.fill(Vector2(mat.get_shader_parameter("rough"), (1.0 if node.has_meta(&"livery") else 0.0) + 2.0 * float(node.get_meta(&"part", 0))))
		uv2.append_array(a)
		if arrays[Mesh.ARRAY_INDEX] == null or (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			index.append_array(PackedInt32Array(range(base, base + v.size())))
		else:
			for i: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
				index.append(base + i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = uv2
	out[Mesh.ARRAY_INDEX] = index
	if index.size() < LOD_MIN * 3:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		return mesh
	# Malha pesada: versões mais leves da mesma forma, que o motor troca sozinho conforme a distância.
	var rich := ImporterMesh.new()
	rich.add_surface(Mesh.PRIMITIVE_TRIANGLES, out)
	rich.generate_lods(60.0, 25.0, [])
	return rich.get_mesh()


const LOD_MIN := 700  ## triângulos


## Marca a peça para receber a pintura de equipe quando `fuse` juntar tudo.
static func painted(node: MeshInstance3D) -> MeshInstance3D:
	node.set_meta(&"livery", true)
	return node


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
