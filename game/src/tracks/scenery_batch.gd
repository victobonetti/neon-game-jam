class_name SceneryBatch
extends RefCounted
## Acumula a geometria estática do cenário numa malha só (ADR-30): menos draw calls no celular.
## Cada face guarda a cor-base; a luz é "pintada" nos vértices no `commit`, depois que todas as
## luzes foram registradas (ADR-15: luz pintada, sem luz em tempo real no cenário).
## Faces acesas (`lit = false`) ficam com a cor crua: neon, lanternas, painéis do teto.

var verts := PackedVector3Array()
var uvs := PackedVector2Array()
var colors := PackedColorArray()
var _face_start := PackedInt32Array()
var _face_center := PackedVector3Array()
var _face_normal := PackedVector3Array()
var _face_color := PackedColorArray()
var _face_lit := PackedByteArray()


func is_empty() -> bool:
	return verts.is_empty()


## Quadrilátero a, b, c, d (em volta). A normal da luz é a de (b − a) × (d − a), ou `normal` se dada.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, lit: bool = true,
		uv: Rect2 = Rect2(0, 0, 1, 1), normal: Vector3 = Vector3.ZERO) -> void:
	var n := normal
	if n == Vector3.ZERO:
		n = (b - a).cross(d - a)
		n = n.normalized() if n.length_squared() > 1e-12 else Vector3.UP
	_begin_face((a + b + c + d) * 0.25, n, color, lit)
	var u0 := uv.position
	var u1 := uv.end
	_v(a, Vector2(u0.x, u1.y))
	_v(b, Vector2(u1.x, u1.y))
	_v(c, Vector2(u1.x, u0.y))
	_v(a, Vector2(u0.x, u1.y))
	_v(c, Vector2(u1.x, u0.y))
	_v(d, Vector2(u0.x, u0.y))


## Caixa: centro e eixos já escalados pela meia-medida (basis.x = meia-largura etc.).
## `skip_bottom` tira a face de baixo, que quase nunca aparece.
func box(center: Vector3, basis: Basis, color: Color, lit: bool = true, skip_bottom: bool = true, uv: Rect2 = Rect2(0, 0, 1, 1)) -> void:
	var x := basis.x
	var y := basis.y
	var z := basis.z
	var c := center
	# Cada face: centro da face ± dois eixos. A normal é a direção do centro da caixa ao da face.
	_box_face(c + y, x, -z, y, color, lit, uv)  # cima
	_box_face(c + x, -z, y, x, color, lit, uv)
	_box_face(c - x, z, y, -x, color, lit, uv)
	_box_face(c + z, x, y, z, color, lit, uv)
	_box_face(c - z, -x, y, -z, color, lit, uv)
	if not skip_bottom:
		_box_face(c - y, x, z, -y, color, lit, uv)


## Viga com seção retangular entre dois pontos. `side` orienta a largura.
func beam(a: Vector3, b: Vector3, width: float, height: float, side: Vector3, color: Color, lit: bool = true) -> void:
	var axis := b - a
	var length := axis.length()
	if length < 0.001:
		return
	var dir := axis / length
	var s := (side - dir * side.dot(dir))
	if s.length_squared() < 1e-6:
		s = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT)
	s = s.normalized()
	var u := dir.cross(s).normalized()
	box((a + b) * 0.5, Basis(s * width * 0.5, u * height * 0.5, dir * length * 0.5), color, lit, false)


## Prisma octogonal (canos, lanternas) entre dois pontos, sem tampas.
func pipe(a: Vector3, b: Vector3, radius: float, color: Color, lit: bool = true, sides: int = 6) -> void:
	var dir := (b - a).normalized()
	var s := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var u := dir.cross(s)
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var o0 := (s * cos(a0) + u * sin(a0)) * radius
		var o1 := (s * cos(a1) + u * sin(a1)) * radius
		var n := (s * cos((a0 + a1) * 0.5) + u * sin((a0 + a1) * 0.5))
		quad(a + o0, a + o1, b + o1, b + o0, color, lit, Rect2(0, 0, 1, 1), n)


## Grava as cores finais. `shade(center, normal, base) -> Color` pinta a luz nas faces `lit`.
## `pastel` (0 a 1): quanto o cenário vira pastel (ADR-35); 0 deixa a cor como veio.
func commit(shade: Callable, pastel: float = 0.0) -> ArrayMesh:
	colors.resize(verts.size())
	var faces := _face_start.size()
	for f in faces:
		var start := _face_start[f]
		var end := _face_start[f + 1] if f + 1 < faces else verts.size()
		var c := _face_color[f]
		if _face_lit[f] == 1 and shade.is_valid():
			c = shade.call(_face_center[f], _face_normal[f], c)
		if pastel > 0.0:
			c = ArenaLight.pastel(c, pastel)
		for i in range(start, end):
			colors[i] = c
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	if not verts.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _box_face(center: Vector3, u: Vector3, v: Vector3, normal: Vector3, color: Color, lit: bool, uv: Rect2 = Rect2(0, 0, 1, 1)) -> void:
	quad(center - u - v, center + u - v, center + u + v, center - u + v, color, lit, uv, normal.normalized())


func _begin_face(center: Vector3, normal: Vector3, color: Color, lit: bool) -> void:
	_face_start.append(verts.size())
	_face_center.append(center)
	_face_normal.append(normal)
	_face_color.append(color)
	_face_lit.append(1 if lit else 0)


func _v(p: Vector3, uv: Vector2) -> void:
	verts.append(p)
	uvs.append(uv)
