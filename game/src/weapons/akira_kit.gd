class_name AkiraKit
extends RefCounted
## A paleta, os adesivos e o néon das armas do ADR-142 e do ADR-143: vermelho-cápsula, metal, borracha e luz.

const HALO := preload("res://src/fx/neon_halo.gdshader")
const INK := Color(0.02, 0.015, 0.03)
const CAPSULE := Color(0.82, 0.045, 0.05)


static func red() -> Material:
	return LowPoly.material(CAPSULE, 0.0, 0.0, LowPoly.Finish.PAINT)


static func dark_red() -> Material:
	return LowPoly.material(CAPSULE.darkened(0.45), 0.0, 0.0, LowPoly.Finish.PAINT)


static func bone() -> Material:
	return LowPoly.material(Color(0.84, 0.81, 0.72), 0.0, 0.0, LowPoly.Finish.PAINT)


static func steel() -> Material:
	return LowPoly.material(Color(0.5, 0.51, 0.56), 0.45)


static func worn() -> Material:
	return LowPoly.material(Color(0.72, 0.7, 0.66), 0.35)


static func rubber() -> Material:
	return LowPoly.material(Color(0.09, 0.085, 0.1), 0.0, 0.0, LowPoly.Finish.RUBBER)


static func yellow() -> Material:
	return LowPoly.material(Color(1.0, 0.76, 0.1), 0.0, 0.0, LowPoly.Finish.PAINT)


static func neon(color: Color, energy: float = 2.6) -> Material:
	return LowPoly.material(color, 0.0, energy)


## Adesivo da pílula: metade vermelha, metade branca, num quadrado de papel. `xf`: X e Y no papel, Z para fora.
static func pill(parent: Node3D, xf: Transform3D, size: float) -> void:
	var paper := LowPoly.material(Color(0.93, 0.91, 0.84), 0.0, 0.0, LowPoly.Finish.CLOTH)
	LowPoly.part(parent, LowPoly.box(xf.origin, Vector3(size, size, size * 0.03), xf.basis), paper)
	var turn := xf.basis * Basis(Vector3.BACK, 0.7)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(parent, LowPoly.box(xf.origin + turn * Vector3(side * size * 0.17, 0, size * 0.03), Vector3(size * 0.34, size * 0.3, size * 0.04), turn), red() if side < 0.0 else rubber())


## Etiqueta de fábrica: papel com linhas de texto.
static func label(parent: Node3D, xf: Transform3D, size: Vector2, lines: int = 3) -> void:
	LowPoly.part(parent, LowPoly.box(xf.origin, Vector3(size.x, size.y, 0.0012), xf.basis), bone())
	for k in lines:
		var w := size.x * (0.78 - 0.2 * (k % 2))
		LowPoly.part(parent, LowPoly.box(xf.origin + xf.basis * Vector3((w - size.x * 0.82) * 0.5, size.y * (0.3 - 0.6 * k / maxf(lines - 1, 1)), 0.0012), Vector3(w, size.y * 0.1, 0.0008), xf.basis), rubber())


## Faixa de perigo: listras amarelas e pretas ao longo de X.
static func hazard(parent: Node3D, xf: Transform3D, size: Vector2, stripes: int = 5) -> void:
	LowPoly.part(parent, LowPoly.box(xf.origin, Vector3(size.x, size.y, 0.0012), xf.basis), yellow())
	for k in stripes:
		var x := size.x * ((k + 0.5) / stripes - 0.5)
		LowPoly.part(parent, LowPoly.box(xf.origin + xf.basis * Vector3(x, 0, 0.001), Vector3(size.x / stripes * 0.45, size.y * 0.98, 0.0012), xf.basis), rubber())


## Cabo solto entre dois pontos, com barriga.
static func cable(parent: Node3D, a: Vector3, b: Vector3, sag: Vector3, radius: float, mat: Material) -> void:
	var points := PackedVector3Array()
	var radii := PackedVector2Array()
	for k in 7:
		var u := k / 6.0
		points.append(a.lerp(b, u) + sag * 4.0 * u * (1.0 - u))
		radii.append(Vector2(radius, radius))
	LowPoly.part(parent, LowPoly.tube(points, radii, 6), mat)


## Tubo de néon: miolo quase branco na cor da luz. `keep` ele fora do `fuse` se for mudar de brilho.
static func tubes(paths: Array, radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	for path: PackedVector3Array in paths:
		var radii := PackedVector2Array()
		radii.resize(path.size())
		radii.fill(Vector2(radius, radius))
		st.append_from(LowPoly.tube(path, radii, 6), 0, Transform3D.IDENTITY)
	return st.commit()


## A luz em volta: uma casca somada à cor de trás.
static func halo(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HALO
	m.set_shader_parameter("tint", color)
	return m


static func light(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Linhas de néon com a névoa em volta. Devolve [miolo, névoa].
static func neon_lines(parent: Node3D, paths: Array, radius: float, color: Color, spread: float = 4.0) -> Array[MeshInstance3D]:
	return [light(parent, tubes(paths, radius), neon(color.lerp(Color.WHITE, 0.3), 1.1)), light(parent, tubes(paths, radius * spread), halo(color))]


## Anel fechado de centro `c` no plano de `x` e `y`.
static func ring(c: Vector3, x: Vector3, y: Vector3, sides: int = 28) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in sides + 1:
		out.append(c + x * cos(TAU * k / sides) + y * sin(TAU * k / sides))
	return out


## Casco de faces planas e quinas vivas. Cada face lista os vértices em volta; o lado de fora é o que se afasta
## da origem.
static func facets(parent: Node3D, points: PackedVector3Array, faces: Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Array in faces:
		var a := points[face[0]]
		var n := (points[face[1]] - a).cross(points[face[2]] - a).normalized()
		var mid := Vector3.ZERO
		for i: int in face:
			mid += points[i] / face.size()
		var out := n if n.dot(mid) > 0.0 else -n
		for k in range(1, face.size() - 1):
			var b: int = face[k + 1] if n.dot(mid) > 0.0 else face[k]
			var c: int = face[k] if n.dot(mid) > 0.0 else face[k + 1]
			for i: int in [face[0], b, c]:
				st.set_normal(out)
				st.set_color(Color.WHITE)
				st.add_vertex(points[i])
	return LowPoly.part(parent, st.commit(), mat)
