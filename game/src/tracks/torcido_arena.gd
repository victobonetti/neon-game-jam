extends Node3D
## O cenário do Universo Torcido (ADR-103): São Paulo vertical, de noite, com a lua vermelha. A fita de
## asfalto passa entre torres altas; outdoors de anime, letreiros, faixas de carros voadores e, lá
## embaixo, a neblina acesa da rua. Preto, carmim e roxo, com ciano só de tempero.
##
## A cidade usa as peças do StreetKit (torres com janelas, letreiros, trânsito). O que é da fita (piso,
## caixa do tabuleiro, guarda-corpo aceso, pórticos, pilares) sai das amostras de TorcidoTrack.

const ROAD := preload("res://src/tracks/torcido_road.gdshader")
const POSTERS := preload("res://src/tracks/posters/torcido.png")
const LOOK := {"pale": 0.05, "lift": 0.1, "veil": Vector3(0.2, 0.05, 0.16), "grain": 0.28, "gain": 1.15}
const STREET := -80.0  ## m: a rua, sob a neblina
const MOON := Color(1.0, 0.09, 0.16)
const MOON_DIR := Vector3(0.42, 0.36, -0.83)
const RED := Color(1.0, 0.13, 0.2)
const PINK := Color(1.0, 0.25, 0.55)
const VIOLET := Color(0.55, 0.3, 1.0)
const CYAN := Color(0.25, 0.85, 1.0)
const STEEL := Color(0.3, 0.26, 0.36)
const WINDOWS: Array[Color] = [Color(0.95, 0.42, 0.62), Color(0.62, 0.42, 1.0), Color(1.0, 0.36, 0.34), Color(0.45, 0.68, 1.0), Color(0.75, 0.5, 0.85)]
const PIECES := 10  ## pedaços da fita, para o que está fora da vista não ser desenhado
const RAIL := 1.05  ## m do guarda-corpo
const THICK := 1.5  ## m do tabuleiro
const CARS := 5

var track: TorcidoTrack
var rng := RandomNumberGenerator.new()
var follow: Node3D
var _kit: StreetKit
var _deck: Array[SceneryBatch] = []
var _posters := SceneryBatch.new()
var _cars: Array[Node3D] = []
var _t := 0.0


func build(p_track: RingTrack) -> void:
	for step in build_steps(p_track):
		step.call()


func build_steps(p_track: RingTrack) -> Array[Callable]:
	track = p_track as TorcidoTrack
	rng.seed = 7103
	_kit = StreetKit.new(track, 7104)
	for i in PIECES:
		_deck.append(SceneryBatch.new())
	var steps: Array[Callable] = [_light_road, _build_frames, _build_pillars, _build_posters, _build_signs, _build_towers, _build_landmarks,
			_build_mast, _build_lanes, _build_deck, _build_street]
	for i in PIECES:
		steps.append(_build_road.bind(i))
	steps.append_array(_kit.commit_steps(self, shade, LOOK, 1.0))
	for i in PIECES:
		steps.append(_commit_deck.bind(i))
	steps.append_array([_dress_windows, _commit_posters, _build_cars])
	return steps


# --- Ambiente ------------------------------------------------------------------------------------

static func make_environment(parent: Node) -> void:
	var sky := Sky.new()
	sky.sky_material = SceneLook.sky({"top": Color(0.09, 0.02, 0.13), "middle": Color(0.14, 0.025, 0.12), "horizon": Color(0.42, 0.05, 0.12),
			"ground": Color(0.16, 0.02, 0.08), "disc": MOON, "disc_dir": MOON_DIR, "disc_size": 0.3, "halo": 0.55,
			"cloud": Color(0.06, 0.012, 0.06), "clouds": 0.9, "city": Color(0.3, 0.03, 0.12), "city_height": 0.14})
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.45, 0.78)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.17, 0.035, 0.16)
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.0
	env.fog_height = -5.0
	env.fog_height_density = 0.022
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	# A lua recorta motos e pilotos de vermelho; do outro lado, o roxo frio dos letreiros.
	for spec: Array in [["Moon", -MOON_DIR, Color(1.0, 0.3, 0.32), 0.95], ["Neon", Vector3(0.5, -0.35, -0.8), Color(0.6, 0.55, 1.0), 0.6],
			["Street", Vector3(0.1, 1.0, 0.2), Color(1.0, 0.35, 0.5), 0.35]]:
		var sun := DirectionalLight3D.new()
		sun.name = spec[0]
		var dir := (spec[1] as Vector3).normalized()
		sun.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		sun.light_color = spec[2]
		sun.light_energy = spec[3]
		parent.add_child(sun)


## Luz pintada: o roxo da noite, a lua vermelha de um lado, a rua acesa por baixo e o neon perto.
func shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var l := _kit.light_at(p, n)
	var moon := maxf(0.0, n.dot(MOON_DIR)) * 0.75
	var low := clampf(1.0 - (p.y - STREET) / 130.0, 0.0, 1.0)
	var r := 0.2 + moon * MOON.r + l.r + low * 0.5
	var g := 0.14 + moon * MOON.g + l.g + low * 0.1
	var b := 0.28 + moon * MOON.b * 1.3 + l.b + low * 0.28
	return Color(minf(base.r * r, 1.0), minf(base.g * g, 1.0), minf(base.b * b, 1.0))


# --- A fita --------------------------------------------------------------------------------------

## Ponto da fita: `y` é a altura sobre o asfalto, na direção em que ele aponta.
func _p(s: float, x: float, y: float) -> Vector3:
	return track.to_world(s, x) + track.up_at(s) * y


func _frame(s: float) -> Basis:
	return Basis(track.outward(s), track.up_at(s), -track.tangent(s))


func _piece(s: float) -> SceneryBatch:
	return _deck[clampi(int(track.wrap_s(s) / track.length() * PIECES), 0, PIECES - 1)]


## Distância de `p` ao andar mais perto da fita, sem contar o trecho a menos de `skip` m de `s`.
func _clear(p: Vector3, s: float = -1.0, skip: float = 0.0) -> float:
	var best := INF
	var length := track.length()
	for i in range(0, track.points.size(), 2):
		if s >= 0.0 and absf(wrapf(i * track.STEP - s, -length * 0.5, length * 0.5)) < skip:
			continue
		best = minf(best, track.points[i].distance_squared_to(p))
	return sqrt(best)


## Cabe um prédio de raio `radius` da rua até `top`? Nenhum andar da fita pode passar por dentro dele.
func _column_free(at: Vector3, top: float, radius: float) -> bool:
	for p in track.points:
		if p.y < top + 13.0 and Vector2(p.x - at.x, p.z - at.z).length() < radius + track.half_width + 2.0:
			return false
	return true


## Quanto a gravidade está mudando em `s` (0 a 1): acende as setas do asfalto.
func _twist(s: float) -> float:
	var turned := track.up_at(s - 14.0).angle_to(track.up_at(s + 14.0))
	return smoothstep(0.22, 0.5, turned)


func _light_road() -> void:
	var s := 0.0
	while s < track.length():
		for side: float in [-1.0, 1.0]:
			_kit.add_light(_p(s, side * track.half_width, 0.8), RED * 0.5, 9.0)
		s += 9.0


func _build_road(index: int) -> void:
	var n := track.points.size()
	var from := index * n / PIECES
	var to := (index + 1) * n / PIECES
	var columns := 10
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var ids := PackedInt32Array()
	var hw := track.half_width
	var step := track.length() / n
	for i in range(from, to + 1):
		var s := i * step
		var k := i % n
		var hot := _twist(s)
		for j in columns + 1:
			var x := lerpf(-hw, hw, float(j) / columns)
			var p := track.points[k] + track.rights[k] * x
			var l := _kit.light_at(p + track.ups[k] * 0.1, track.ups[k])
			verts.append(p)
			normals.append(track.ups[k])
			uvs.append(Vector2(s, x))
			colors.append(Color(minf(0.075 + l.r * 0.14, 1.0), minf(0.06 + l.g * 0.14, 1.0), minf(0.105 + l.b * 0.14, 1.0), hot))
	for i in to - from:
		for j in columns:
			var a := i * (columns + 1) + j
			var b := a + columns + 1
			ids.append_array([a, b, b + 1, a, b + 1, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _road_mat == null:
		_road_mat = ShaderMaterial.new()
		_road_mat.shader = ROAD
		_road_mat.set_shader_parameter("detail_tex", SceneLook.detail())
		_road_mat.set_shader_parameter("moon_dir", MOON_DIR)
		_road_mat.set_shader_parameter("half_width", hw)
	_add(mesh, _road_mat, "Road%d" % index)

var _road_mat: ShaderMaterial


## A caixa por baixo do asfalto, o guarda-corpo com a fita de LED e as costelas de aço.
func _build_deck() -> void:
	var n := track.points.size()
	var step := track.length() / n
	var hw := track.half_width
	# Perfil de cada lado (x para fora, y): [de, até, cor, aceso].
	var shape := [
		[Vector2(hw, 0.0), Vector2(hw + 0.12, 0.42), STEEL * 0.8, true],
		[Vector2(hw + 0.12, 0.42), Vector2(hw + 0.12, 0.6), RED * 1.15, false],
		[Vector2(hw + 0.12, 0.6), Vector2(hw + 0.15, RAIL), STEEL, true],
		[Vector2(hw + 0.15, RAIL), Vector2(hw + 0.6, RAIL), STEEL * 1.3, true],
		[Vector2(hw + 0.6, RAIL), Vector2(hw + 0.7, -0.35), STEEL * 0.7, true],
		[Vector2(hw + 0.7, -0.35), Vector2(hw + 0.6, -0.6), RED * 0.9, false],
		[Vector2(hw + 0.6, -0.6), Vector2(hw - 1.6, -THICK), STEEL * 0.6, true],
		[Vector2(hw - 1.6, -THICK), Vector2(0.0, -THICK), STEEL * 0.5, true],
	]
	for i in range(0, n, 2):
		var s0 := i * step
		var s1 := minf(i + 2, n) * step
		var b := _piece(s0 + 0.01)
		var f0 := _frame(s0)
		var f1 := _frame(s1)
		var c0 := track.to_world(s0, 0.0)
		var c1 := track.to_world(s1, 0.0)
		for side: float in [-1.0, 1.0]:
			for q: Array in shape:
				var a: Vector2 = q[0]
				var e: Vector2 = q[1]
				var flat := Vector2(-(e.y - a.y), e.x - a.x).normalized()
				var normal := (f0.x * flat.x * side + f0.y * flat.y).normalized()
				if e.x < a.x or (a.x > hw + 0.5 and e.y < a.y):
					normal = (f0.x * absf(flat.x) * side - f0.y * absf(flat.y)).normalized()
				b.quad(c0 + f0.x * a.x * side + f0.y * a.y, c1 + f1.x * a.x * side + f1.y * a.y, c1 + f1.x * e.x * side + f1.y * e.y,
						c0 + f0.x * e.x * side + f0.y * e.y, q[2], q[3], Rect2(0, 0, 1, 1), normal)
		if i % 8 == 0:
			b.box(c0 - f0.y * (THICK + 0.35), Basis(f0.x * (hw - 1.2), f0.y * 0.4, f0.z * 0.35), STEEL * 0.55, true, false)
			if i % 16 == 0:  # luz de serviço embaixo: é o céu de quem corre no andar de baixo
				b.box(c0 - f0.y * (THICK + 0.8), Basis(f0.x * 2.2, f0.y * 0.06, f0.z * 0.12), PINK, false, false)


## Pórticos em volta da fita: dão velocidade, seguram as partes de cabeça para baixo e avisam da virada.
func _build_frames() -> void:
	var s := 18.0
	while s < track.length() - 10.0:
		var hot := _twist(s) > 0.3
		var top := 9.0
		var wide := track.half_width + 2.4
		var ok := _clear(_p(s, 0.0, top), s, 45.0) > 15.0 and _clear(_p(s, 0.0, 0.0), s, 45.0) > 13.0
		for side: float in [-1.0, 1.0]:
			ok = ok and _clear(_p(s, side * wide, top - 2.0), s, 45.0) > 12.5 and _clear(_p(s, side * wide, -2.4), s, 45.0) > 12.5
		if ok:
			var b := _piece(s)
			var f := _frame(s)
			var color := RED if hot else ([VIOLET, PINK, VIOLET, CYAN][int(s / 36.0) % 4] as Color)
			var o := track.to_world(s, 0.0)
			var foot := -2.4
			for side: float in [-1.0, 1.0]:
				b.beam(o + f.x * wide * side + f.y * foot, o + f.x * wide * side + f.y * (top - 2.0), 0.7, 0.9, f.x, STEEL)
				b.beam(o + f.x * wide * side + f.y * (top - 2.0), o + f.x * (wide - 2.4) * side + f.y * top, 0.7, 0.9, f.x, STEEL)
				b.beam(o + f.x * (wide - 0.45) * side + f.y * 0.6, o + f.x * (wide - 0.45) * side + f.y * (top - 2.1), 0.14, 0.3, f.x, color * 1.2, false)
				b.beam(o + f.x * (wide - 0.45) * side + f.y * (top - 2.1), o + f.x * (wide - 2.6) * side + f.y * (top - 0.45), 0.14, 0.3, f.x, color * 1.2, false)
				_kit.add_light(o + f.x * (wide - 1.0) * side + f.y * 4.0, color * 0.8, 11.0)
				_kit.halo(o + f.x * (wide - 0.5) * side + f.y * 4.0, 5.0, color * 0.22, 5.0)
			b.beam(o - f.x * (wide - 2.4) + f.y * top, o + f.x * (wide - 2.4) + f.y * top, 0.7, 0.9, f.y, STEEL)
			b.beam(o - f.x * (wide - 2.6) + f.y * (top - 0.45), o + f.x * (wide - 2.6) + f.y * (top - 0.45), 0.14, 0.3, f.y, color * 1.2, false)
			b.beam(o - f.x * wide + f.y * foot, o + f.x * wide + f.y * foot, 0.7, 0.9, f.y, STEEL)
		s += 26.0 if hot else 40.0


## Pilares: onde o asfalto está de pé e nada passa embaixo. De cabeça para baixo, tirantes para o alto.
func _build_pillars() -> void:
	var s := 6.0
	while s < track.length():
		var up := track.up_at(s)
		var o := track.to_world(s, 0.0)
		var b := _piece(s)
		if up.y > 0.8:
			var ok := true
			var y := o.y - 12.0
			while y > STREET and ok:
				ok = _clear(Vector3(o.x, y, o.z), s, 30.0) > 14.0
				y -= 8.0
			if ok:
				var side := track.outward(s)
				side = Vector3(side.x, 0, side.z).normalized()
				var foot := Vector3(o.x, STREET, o.z)
				b.beam(o - up * THICK, foot, 3.4, 2.2, side, STEEL * 0.75)
				for e: float in [-1.0, 1.0]:
					b.beam(o + track.outward(s) * 7.0 * e - up * (THICK + 1.2), o - Vector3.UP * 9.0 + side * 1.2 * e, 1.3, 1.2, side, STEEL * 0.75)
					b.beam(o + side * 1.75 * e - Vector3.UP * 11.0, o + side * 1.75 * e - Vector3.UP * 34.0, 0.12, 0.5, side, RED, false)
				_kit.halo(o - Vector3.UP * 22.0, 10.0, RED * 0.2, 26.0)
		s += 34.0


# --- A cidade ------------------------------------------------------------------------------------

## O maior espaço livre de um lado da pista: devolve a distância ou −1.
func _room(s: float, side: float, from: float, to: float, radius: float) -> float:
	var out := track.outward(s)
	out.y = 0.0
	if out.length() < 0.35:
		out = track.tangent(s).cross(Vector3.UP) * (1.0 if out.length() < 0.01 else signf(out.dot(track.tangent(s).cross(Vector3.UP))))
	out = out.normalized() * side
	var d := from
	while d <= to:
		if _clear(track.to_world(s, 0.0) + out * d) > radius:
			return d
		d += 4.0
	return -1.0


## Outdoors gigantes, de frente para quem vem.
func _build_posters() -> void:
	var length := track.length()
	var pick := 0
	var spots := 17
	for i in spots:
		var s := length * (i + 0.35) / spots
		var side := 1.0 if i % 2 == 0 else -1.0
		var h: float = [25.0, 30.0, 21.0, 27.0][i % 4]
		var w := h * 2.0 / 3.0
		var reach := 13.5 + w * 0.5
		var d := _room(s, side, reach + 1.0, 46.0, reach)
		if d < 0.0:
			side = -side
			d = _room(s, side, reach + 1.0, 46.0, reach)
		if d < 0.0:
			continue
		var out := track.outward(s) * side
		out = Vector3(out.x, 0.0, out.z)
		out = out.normalized() if out.length() > 0.35 else track.tangent(s).cross(Vector3.UP).normalized() * side
		var here := track.to_world(s, 0.0)
		var c := here + out * d + Vector3.UP * 5.0
		# Meio virado para a pista, meio para quem chega (metade dos cartazes para cada sentido).
		var flat := track.tangent(s) * (1.0 if i % 4 < 2 else -1.0)
		flat.y = 0.0
		var n := (-out + (-flat.normalized() if flat.length() > 0.3 else Vector3.ZERO) * 0.9).normalized()
		var face := Vector3.UP.cross(n).normalized()
		var fits := true
		for a: float in [-0.5, 0.0, 0.5]:
			for e: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
				fits = fits and _clear(c + face * w * a + Vector3.UP * h * e) > 12.5
		if fits:
			_poster(c, n, w, h, pick % 4)
			pick += 1


func _poster(c: Vector3, n: Vector3, w: float, h: float, which: int) -> void:
	var right := Vector3.UP.cross(n).normalized()
	var up := Vector3.UP
	var b := _kit.solid(track.project(c).x)
	b.box(c - n * 0.7, Basis(right * (w * 0.5 + 0.7), up * (h * 0.5 + 0.7), n * 0.6), Color(0.16, 0.13, 0.2), true, false)
	var back := c - n * 4.5
	if _column_free(back, c.y + h * 0.5, w * 0.45):
		b.box(Vector3(back.x, (c.y + h * 0.5 + STREET) * 0.5, back.z), Basis(right * w * 0.42, up * (c.y + h * 0.5 - STREET) * 0.5, n * 3.4), Color(0.22, 0.17, 0.28))
	else:  # há pista embaixo: o painel flutua, em dois propulsores
		for e: float in [-1.0, 1.0]:
			b.box(c + right * w * 0.36 * e - up * (h * 0.5 + 1.6) - n * 0.7, Basis(right * 1.6, up * 0.8, n * 1.2), STEEL)
			b.box(c + right * w * 0.36 * e - up * (h * 0.5 + 2.5) - n * 0.7, Basis(right * 1.2, up * 0.12, n * 0.9), CYAN, false, false)
	var color: Color = [VIOLET * 0.9 + PINK * 0.3, RED, RED * 0.8, CYAN * 0.8][which]
	for e: float in [-1.0, 1.0]:
		b.beam(c + right * (w * 0.5 + 0.45) * e - up * h * 0.5 + n * 0.1, c + right * (w * 0.5 + 0.45) * e + up * h * 0.5 + n * 0.1, 0.22, 0.22, right, color, false)
	var r := right * w * 0.5
	var u := up * h * 0.5
	var o := c + n * 0.05
	_posters.quad(o - r - u, o + r - u, o + r + u, o - r + u, Color(1.12, 1.12, 1.12), false, Rect2(0.5 * (which % 2), 0.5 * (which / 2), 0.5, 0.5), n)
	_kit.halo(c + n * 1.5, w * 1.8, color * 0.2, h * 1.5)
	for e: float in [-0.3, 0.3]:
		_kit.add_light(c + n * 5.0 + u * e * 2.0, color * 0.9, 24.0)


## Letreiros em katakana e telões, em mastros e fachadas perto da fita.
func _build_signs() -> void:
	var length := track.length()
	var s := 12.0
	while s < length:
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.3:
				continue
			var d := _room(s, side, 17.0, 34.0, 16.0)
			if d < 0.0:
				continue
			var out := track.outward(s) * side
			out = Vector3(out.x, 0.0, out.z)
			if out.length() < 0.35:
				continue
			out = out.normalized()
			var c := track.to_world(s, 0.0) + out * d + Vector3.UP * rng.randf_range(-7.0, 9.0)
			var along := out.cross(Vector3.UP)
			if _clear(c - Vector3.UP * 5.0) < 14.5 or _clear(c + Vector3.UP * 5.0) < 14.5 or _clear(c + along * 9.0) < 14.5 or _clear(c - along * 9.0) < 14.5:
				continue
			var b := _kit.solid(s)
			if rng.randf() < 0.24:
				var w := rng.randf_range(8.0, 12.0)
				_kit.screen(c, -out, w, w * 0.6, [RED, PINK, VIOLET, CYAN][rng.randi() % 4])
			else:
				var index := _kit.pick_sign(rng.randf() < 0.75)
				var scale := rng.randf_range(1.6, 2.6)
				var half := _kit.sign_size(index, scale) * 0.5
				if _clear(c + out * half.x) < half.y + 11.5 or _clear(c - out * half.x) < half.y + 11.5:
					continue
				_kit.sign_board(c, along * (1.0 if rng.randf() < 0.5 else -1.0), index, scale, true)
			var mast := c + out * rng.randf_range(4.0, 6.0)
			var size := rng.randf_range(6.0, 11.0)
			_block(mast + out * size * 0.5, along, size, rng.randf_range(5.0, 22.0))
			b.beam(c + Vector3.UP * 2.0, mast + Vector3.UP * 2.0, 0.4, 0.4, along, STEEL)
		s += rng.randf_range(20.0, 30.0)


## Prédio estreito atrás de um letreiro: janelas nos quatro lados e o telhado com tralha.
func _block(at: Vector3, along: Vector3, size: float, over: float) -> void:
	var top := at.y + over
	if not _column_free(at, top, size * 0.82):
		return
	_kit.tower_box(Vector3(at.x, STREET, at.z), along, Vector2(size, size * 1.3), top - STREET, _tint(), 0.4)


func _tint() -> Color:
	return WINDOWS[rng.randi() % WINDOWS.size()] * rng.randf_range(0.75, 1.05)


## Torres: uma malha de quarteirões até longe. Perto da fita, só onde ela não passa; embaixo dela, mais
## baixas. Dentro da volta grande nasce a mais alta de todas, e a pista dá a volta nela.
func _build_towers() -> void:
	_kit.tower(Vector3(42.0, STREET, -6.0), Vector2(27.0, 32.0), 262.0, WINDOWS[0])
	_kit.tower(Vector3(42.0, STREET, 45.0), Vector2(20.0, 20.0), 190.0, WINDOWS[3])
	var cell := 42.0
	for gx in range(-9, 10):
		for gz in range(-9, 10):
			var c := Vector3(gx * cell + rng.randf_range(-8, 8) + 10.0, STREET, gz * cell + rng.randf_range(-8, 8))
			var far := Vector2(c.x - 10.0, c.z).length()
			if far > 390.0 or (far > 250.0 and rng.randf() < 0.35):
				continue
			if Vector2(c.x - 42.0, c.z - 15.0).length() < 62.0 and absf(c.z) < 80.0 and c.x > 14.0 and c.x < 72.0:
				continue
			var size := Vector2(rng.randf_range(17.0, 29.0), rng.randf_range(17.0, 29.0))
			var high := rng.randf_range(120.0, 235.0) * lerpf(1.0, 1.25, clampf(far / 300.0, 0.0, 1.0))
			# O teto que a fita impõe sobre este quarteirão.
			var limit := INF
			for i in range(0, track.points.size(), 3):
				var p := track.points[i]
				if Vector2(p.x - c.x, p.z - c.z).length() < maxf(size.x, size.y) * 0.72 + 14.0:
					limit = minf(limit, p.y - 16.0)
			if limit < INF:
				high = minf(high, (limit - STREET) / 1.09)  # a antena passa do telhado
			if high < 25.0:
				continue
			_kit.tower(c, size, high, _tint())


## Quem é de São Paulo reconhece: o Copan em onda, o Banespão com a coroa acesa e o vão do MASP.
func _build_landmarks() -> void:
	# COPAN: lâmina em S, com os brises na horizontal.
	var from := Vector3(-150.0, 0.0, -70.0)
	var last := Vector3.ZERO
	var b := _kit.solid(track.project(from).x)
	for i in 19:
		var k := i / 18.0
		var at := from + Vector3(26.0 * sin(k * TAU), 0.0, k * 130.0)
		if i > 0:
			for side: float in [0.0, 1.0]:
				var off := Vector3(16.0 * side, 0, 0)
				var base := Vector3(0, STREET, 0)
				b.quad(last + off + base, at + off + base, at + off + Vector3.UP * 66.0, last + off + Vector3.UP * 66.0, Color(0.2, 0.15, 0.25), true,
						Rect2(0, 0, 1, 1), Vector3.RIGHT if side > 0.0 else Vector3.LEFT)
				for floor_y in 14:
					var y := -40.0 + floor_y * 7.5
					var glow: Color = ([Color(1.0, 0.55, 0.4), Color(0.8, 0.45, 0.9), RED] as Array)[(floor_y + i / 5) % 3]
					b.beam(last + off + Vector3(3.0 * (side * 2.0 - 1.0) * 0.25, y, 0), at + off + Vector3(3.0 * (side * 2.0 - 1.0) * 0.25, y, 0), 1.2, 1.1, Vector3.RIGHT,
							glow * (0.55 if (floor_y * 7 + i * 3) % 5 else 0.15), false)
			b.quad(last + Vector3.UP * 66.0, at + Vector3.UP * 66.0, at + Vector3(16, 66, 0), last + Vector3(16, 66, 0), STEEL * 0.5)
		last = at
	# BANESPÃO: degraus e a coroa branca, com a bandeira de luz no topo.
	var o := Vector3(140.0, STREET, -120.0)
	var y := 0.0
	for tier: Array in [[34.0, 150.0], [25.0, 38.0], [17.0, 24.0], [9.0, 16.0]]:
		_kit.tower_box(o + Vector3.UP * y, Vector3.RIGHT, Vector2(tier[0], tier[0]), tier[1], Color(1.0, 0.72, 0.62), 0.9)
		y += tier[1]
		_kit.halo(o + Vector3.UP * y, float(tier[0]) * 1.6, Color(1.0, 0.5, 0.45) * 0.3, 16.0)
	var mast := _kit.solid(track.project(o).x)
	mast.beam(o + Vector3.UP * y, o + Vector3.UP * (y + 26.0), 0.7, 0.7, Vector3.RIGHT, Color(1.0, 0.8, 0.75), false)
	# MASP: a caixa pendurada nas duas vigas vermelhas, na cobertura de um prédio.
	var m := Vector3(-34.0, 34.0, 142.0)
	var c := _kit.solid(track.project(m).x)
	c.box(Vector3(m.x, (m.y + STREET) * 0.5 - 1.0, m.z), Basis.from_scale(Vector3(36.0, (m.y - STREET) * 0.5, 14.0)), Color(0.2, 0.16, 0.26))
	c.box(m + Vector3.UP * 13.0, Basis.from_scale(Vector3(28.0, 4.6, 9.5)), Color(0.12, 0.1, 0.15))
	for k in 9:
		c.box(m + Vector3(-24.0 + k * 6.0, 13.0, -9.6), Basis.from_scale(Vector3(2.5, 3.4, 0.1)), Color(1.0, 0.6, 0.45) * (0.9 if k % 3 else 0.35), false)
	for e: float in [-1.0, 1.0]:
		c.box(m + Vector3(0.0, 19.4, 7.0 * e), Basis.from_scale(Vector3(31.5, 1.5, 1.5)), RED * 0.95, false)
		for q: float in [-1.0, 1.0]:
			c.box(m + Vector3(30.0 * q, 9.5, 7.0 * e), Basis.from_scale(Vector3(1.5, 9.5, 1.5)), RED * 0.95, false)
	_kit.halo(m + Vector3.UP * 14.0, 84.0, RED * 0.16, 40.0)


## O mastro em X da Ponte Estaiada, com os cabos presos na beira da pista.
func _build_mast() -> void:
	var foot := Vector3(-31.0, STREET, 34.0)
	var b := _kit.solid(track.length() - 60.0)
	var high := 196.0
	for e: float in [-1.0, 1.0]:
		b.beam(foot + Vector3(0, 0, 13.0 * e), foot + Vector3(0, high, -13.0 * e), 3.2, 3.2, Vector3.RIGHT, STEEL * 1.1)
		b.beam(foot + Vector3(1.75, 60.0, 5.0 * e), foot + Vector3(1.75, high, -13.0 * e), 0.12, 0.5, Vector3.RIGHT, RED, false)
		b.box(foot + Vector3(0, high + 2.0, -13.0 * e), Basis.from_scale(Vector3(0.8, 0.8, 0.8)), RED, false)
		_kit.halo(foot + Vector3(0, high + 2.0, -13.0 * e), 14.0, RED * 0.6)
	for k in 9:
		var y := 118.0 + k * 8.0
		var z := foot.z + (13.0 - 26.0 * y / high) * (1.0 if k % 2 else -1.0)
		var top := Vector3(foot.x, STREET + y, z)
		for goal: Array in [[-70.0 - k * 9.0, 1.0], [30.0 + k * 9.0, -1.0]]:
			var s := track.wrap_s(goal[0])
			var end := _p(s, float(goal[1]) * (track.half_width + 0.6), 0.6)
			var free := true
			for q in range(1, 40):  # o cabo não corta a pista (nem outro andar) no caminho
				var at := end.lerp(top, q / 40.0)
				var near := track.project(at, s)
				free = free and _clear(at, s, 30.0) > 11.5 and (absf(near.y) > track.half_width or absf(track.over(at, near.x)) > 9.0)
			if free:
				b.beam(top, end, 0.11, 0.11, Vector3.UP, Color(0.8, 0.16, 0.24), false)


## Faixas de carros voadores: retas entre as torres, longe da fita.
func _build_lanes() -> void:
	var made := 0
	var tries := 0
	while made < 14 and tries < 400:
		tries += 1
		var a := Vector3(rng.randf_range(-130, 170), rng.randf_range(0.0, 130.0), rng.randf_range(-150, 150))
		var dir := Vector3.RIGHT if rng.randf() < 0.5 else Vector3.BACK
		var from := a - dir * (330.0 + a.dot(dir))
		var to := a + dir * (330.0 - a.dot(dir))
		var ok := true
		for i in range(0, track.points.size(), 2):
			var p := track.points[i]
			if Geometry3D.get_closest_point_to_segment(p, from, to).distance_to(p) < 17.0:
				ok = false
				break
		if ok:
			_kit.sky_lane(from, to, 16, rng.randf_range(24.0, 46.0))
			made += 1


## Lá embaixo: a rua acesa, em brasa sob a neblina.
const STREET_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 g = abs(fract(at.xz / 42.0) - 0.5);
	float road = smoothstep(0.40, 0.5, max(g.x, g.y));
	float cars = step(0.55, texture(detail_tex, at.xz * 0.02 + vec2(TIME * 0.012, 0.0)).r) * road;
	float far = clamp(length(at.xz) / 420.0, 0.0, 1.0);
	vec3 col = mix(vec3(0.16, 0.02, 0.08), vec3(0.85, 0.16, 0.2), road * 0.55) + vec3(1.0, 0.55, 0.4) * cars * 0.5;
	ALBEDO = mix(col, vec3(0.2, 0.025, 0.1), far) * (0.75 + 0.5 * texture(detail_tex, at.xz * 0.004).g);
}
"""

func _build_street() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1100, 1100)
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(STREET_SHADER)
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	var node := MeshInstance3D.new()
	node.name = "Street"
	node.mesh = plane
	node.material_override = m
	node.position = Vector3(0, STREET, 0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Carros voadores que acompanham a pista --------------------------------------------------------

func _build_cars() -> void:
	var b := SceneryBatch.new()
	var body := Color(0.2, 0.17, 0.26)
	b.box(Vector3(0, 0, 0), Basis.from_scale(Vector3(1.15, 0.36, 2.7)), body, true, false)
	b.box(Vector3(0, 0.05, -3.0), Basis.from_scale(Vector3(0.95, 0.24, 0.6)), body * 0.8, true, false)
	b.box(Vector3(0, 0.6, 0.2), Basis.from_scale(Vector3(0.85, 0.3, 1.35)), Color(0.35, 0.12, 0.2), true, false)
	for e: float in [-1.0, 1.0]:
		b.box(Vector3(1.5 * e, -0.05, 1.5), Basis.from_scale(Vector3(0.45, 0.42, 0.95)), body * 1.3, true, false)
		b.box(Vector3(1.5 * e, -0.05, 2.5), Basis.from_scale(Vector3(0.36, 0.3, 0.08)), CYAN * 1.2, false, false)
		b.box(Vector3(0.72 * e, 0.02, -3.62), Basis.from_scale(Vector3(0.2, 0.09, 0.05)), Color(1.0, 0.92, 0.8), false, false)
		b.box(Vector3(0.5 * e, 0.08, 2.74), Basis.from_scale(Vector3(0.5, 0.1, 0.05)), RED * 1.3, false, false)
		b.box(Vector3(1.17 * e, -0.3, 0), Basis.from_scale(Vector3(0.04, 0.05, 2.5)), PINK, false, false)
	var mesh := b.commit(func(_p2: Vector3, n: Vector3, c: Color) -> Color:
		var k := 0.45 + maxf(0.0, n.dot(MOON_DIR)) * 0.8
		return Color(c.r * (k + 0.2), c.g * k * 0.8, c.b * (k + 0.1)), 0.0, true)
	var material := SceneLook.scenery(LOOK)
	for i in CARS:
		var car := _add(mesh, material, "FlyingCar%d" % i)
		_cars.append(car)
	_step_cars(0.0)


func _process(delta: float) -> void:
	_step_cars(delta)


## Voam ao lado da fita, do lado de fora e um pouco acima, dois num sentido e o resto no outro.
func _step_cars(delta: float) -> void:
	_t += delta
	for i in _cars.size():
		var way := 1.0 if i % 2 == 0 else -1.0
		var s := track.length() * i / _cars.size() + way * _t * (27.0 + 3.0 * i)
		var side := -1.0 if i % 3 == 0 else 1.0
		var high := 4.5 + 1.2 * sin(_t * 0.9 + i)
		var at := _p(s, side * 13.6, high)
		var ahead := _p(s + way * 6.0, side * 13.6, high)
		_cars[i].transform = Transform3D(Basis.looking_at((ahead - at).normalized(), track.up_at(s)), at)


# --- Montagem ------------------------------------------------------------------------------------

func _commit_deck(i: int) -> void:
	if _deck_mat == null:
		_deck_mat = SceneLook.scenery(LOOK)
	_add(_deck[i].commit(shade, 0.0, true), _deck_mat, "Deck%d" % i)

var _deck_mat: ShaderMaterial


## Fachadas nítidas de perto: a parede pega o roxo da noite e a lua, e cada janela é desenhada no shader
## (a textura dos outros mapas, a dez metros da pista, viraria um borrão). Uma célula = 1/16 do UV.
const FACADE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 moon_dir;
varying vec3 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize(cross(dFdx(at), dFdy(at)));
	if (dot(n, CAMERA_POSITION_WORLD - at) < 0.0) { n = -n; }
	vec2 g = UV * 16.0;
	vec2 cell = floor(g);
	vec2 f = fract(g);
	vec2 w = max(fwidth(g), vec2(0.001));
	float sharp = 1.0 - smoothstep(0.35, 1.1, max(w.x, w.y));
	vec2 box = smoothstep(vec2(0.14, 0.2) - w, vec2(0.14, 0.2) + w, f) * (1.0 - smoothstep(vec2(0.86, 0.82) - w, vec2(0.86, 0.82) + w, f));
	float pane = mix(0.42, box.x * box.y * (1.0 - 0.75 * (1.0 - smoothstep(0.02, 0.02 + w.x, abs(f.x - 0.5)))), sharp);
	float r = hash(cell);
	float row = hash(vec2(cell.y, floor(cell.x / 9.0)));
	float lit = step(0.66, r * 0.75 + row * 0.35);
	vec3 tone = mix(COLOR.rgb, vec3(1.0, 0.62, 0.42), step(0.7, hash(cell + 7.0)));
	tone = mix(tone, vec3(0.3, 0.75, 1.0), step(0.93, hash(cell + 3.0)));
	vec3 light = tone * (0.45 + 0.75 * hash(cell + 11.0)) * mix(1.0, 0.72 + 0.4 * f.y, sharp);
	float low = clamp((60.0 - at.y) / 140.0, 0.0, 1.0);
	vec3 wall = vec3(0.05, 0.028, 0.078) + vec3(0.2, 0.02, 0.045) * max(dot(n, moon_dir), 0.0) + vec3(0.12, 0.015, 0.05) * low;
	wall *= 0.82 + 0.3 * step(0.09, f.y);
	vec3 dead = vec3(0.028, 0.016, 0.05) + vec3(0.1, 0.03, 0.1) * (1.0 - f.y) * 0.5;
	ALBEDO = mix(wall, mix(dead, light, lit), pane);
}
"""

func _dress_windows() -> void:
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(FACADE_SHADER)
	m.set_shader_parameter("moon_dir", MOON_DIR.normalized())
	(get_node("CityWindows") as MeshInstance3D).material_override = m


func _commit_posters() -> void:
	_add(_posters.commit(Callable()), SceneLook.picture(POSTERS), "Posters")


func _add(mesh: ArrayMesh, material: Material, node_name: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
