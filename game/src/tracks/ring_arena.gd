extends Node3D
## Coliseu em anel (ADR-16), com o cenário da concept art `arena.webp` (ADR-30):
## arcos de ferro sobre a pista, teto com painéis laranja acesos, canos azul-petróleo, ponte vermelha
## com relógio, estandartes do leão (Ren) e do sol (Aoi), letreiros em katakana, barracas, público
## atrás do alambrado, asfalto molhado que reflete o teto e a cidade ao fundo.
## Tudo gerado em código a partir do RingTrack, em poucas malhas (celular), com a luz pintada nos
## vértices (ADR-15). Coordenadas da pista: `s` ao longo, `x` lateral (+ = para fora), `y` altura.

const WET_ASPHALT := preload("res://src/tracks/wet_asphalt.gdshader")
const CROWD_SHADER := preload("res://src/tracks/crowd.gdshader")

const RING_SEGMENTS := 120
const FLOOR_SEGMENTS := 240
const SECTORS := 8
const ARCHES := 30
const IN_LEG := -17.0
const OUT_LEG := 24.0
const LEG_TOP := 15.0
const APEX := 27.0
const ROOF_Y := 26.0
const ROOF_X := 3.5
const ROOF_HALF := 7.5
const TERRACE_Y := 5.0
const FACADE_X := 32.0
const LEVELS := [12.8, 18.3, 23.8]
const FACADE_TOP := 29.0
const BRIDGES := [0.19, 0.69]
const BOOTHS := [0.03, 0.53]
const PX := 0.11  # metros por pixel dos letreiros

const IRON := Color(0.5, 0.44, 0.44)
const IRON_DARK := Color(0.34, 0.3, 0.32)
const TEAL := Color(0.3, 0.68, 0.64)
const BRIDGE_RED := Color(0.95, 0.2, 0.14)
const CONCRETE := Color(0.62, 0.6, 0.62)
const LANTERN := Color(1.0, 0.3, 0.2)
const PANEL := Color(1.0, 0.55, 0.18)
const LAMP := Color(1.0, 0.85, 0.55)
const CLOTHES := [Color(0.2, 0.25, 0.45), Color(0.55, 0.14, 0.12), Color(0.35, 0.38, 0.22), Color(0.45, 0.44, 0.46),
		Color(0.42, 0.3, 0.2), Color(0.7, 0.58, 0.25), Color(0.15, 0.15, 0.18), Color(0.25, 0.42, 0.48), Color(0.6, 0.6, 0.62)]

var track: RingTrack
var light: ArenaLight
var rng := RandomNumberGenerator.new()
var _sectors: Array[SceneryBatch] = []
var _fence := SceneryBatch.new()
var _banners := SceneryBatch.new()
var _signs := SceneryBatch.new()
var _halos := SceneryBatch.new()
var _shops := SceneryBatch.new()
var _windows := SceneryBatch.new()
var _clock := SceneryBatch.new()
var _thin_crowd := MobileMode.active()
var _people := 0
var _crowd: Array = []  # por setor: [Array de Transform3D, Array de Color]
var _sign_atlas: Dictionary
var _steam_points: Array[Vector3] = []


func build(p_track: RingTrack) -> void:
	track = p_track
	rng.seed = 1977
	light = ArenaLight.new(track.radius, ROOF_X, ROOF_Y - 1.0)
	for i in SECTORS:
		_sectors.append(SceneryBatch.new())
		_crowd.append([[], []])
	_sign_atlas = ArenaTextures.sign_atlas()
	_build_inner_edge()
	_build_outer_stands()
	_build_facade()
	_build_arches()
	_build_roof()
	_build_pipes()
	_build_bridges()
	_build_banners()
	_build_facade_signs()
	_build_booths()
	_build_market()
	_build_city_core()
	_build_skyline()
	_build_floor()  # por último: a luz do chão precisa de todas as lâmpadas
	_commit()
	_build_steam()


# --- Coordenadas -------------------------------------------------------------------------------

func _p(s: float, x: float, y: float) -> Vector3:
	var a := track.angle_at(s)
	var r := track.radius + x
	return Vector3(cos(a) * r, y, sin(a) * r)


## Base local: x = para fora, y = para cima, z = contra o sentido de s.
func _frame(s: float) -> Basis:
	var out := track.outward(s)
	return Basis(out, Vector3.UP, out.cross(Vector3.UP))


func _local(s: float, v: Vector3) -> Vector3:
	var f := _frame(s)
	return f.x * v.x + f.y * v.y + f.z * v.z


func _sector_of(p: Vector3) -> int:
	return int(fposmod(atan2(p.z, p.x), TAU) / TAU * SECTORS) % SECTORS


func _batch(p: Vector3) -> SceneryBatch:
	return _sectors[_sector_of(p)]


func _arch_s(i: int) -> float:
	return track.length() * i / ARCHES


func _spacing() -> float:
	return track.length() / ARCHES


## Distância (em s) até o arco mais próximo.
func _arch_gap(s: float) -> float:
	var sp := _spacing()
	var m := fposmod(s, sp)
	return minf(m, sp - m)


func _box(s: float, x: float, y: float, size: Vector3, color: Color, lit: bool = true) -> void:
	var c := _p(s, x, y)
	var f := _frame(s)
	_batch(c).box(c, Basis(f.x * size.x * 0.5, f.y * size.y * 0.5, f.z * size.z * 0.5), color, lit)


## Faixa que acompanha o anel entre dois pontos do perfil (x, y). `facing` na base local.
func _ribbon(p0: Vector2, p1: Vector2, color: Color, facing: Vector3, target: SceneryBatch = null,
		tile: float = 0.0, vrep: float = 1.0, lit: bool = true) -> void:
	var length := track.length()
	var stretch := (track.radius + p0.x) / track.radius
	for k in RING_SEGMENTS:
		var sa := length * k / RING_SEGMENTS
		var sb := length * (k + 1) / RING_SEGMENTS
		var a := _p(sa, p0.x, p0.y)
		var b := _p(sb, p0.x, p0.y)
		var c := _p(sb, p1.x, p1.y)
		var d := _p(sa, p1.x, p1.y)
		var uv := Rect2(0, 0, 1, vrep)
		if tile > 0.0:
			uv = Rect2(sa * stretch / tile, 0, (sb - sa) * stretch / tile, vrep)
		var batch := target if target else _batch(a)
		batch.quad(a, b, c, d, color, lit, uv, _local((sa + sb) * 0.5, facing))


## Corrimão (cano fino) contínuo ao longo do anel.
func _rail(x: float, y: float, radius: float, color: Color) -> void:
	var length := track.length()
	for k in RING_SEGMENTS:
		var sa := length * k / RING_SEGMENTS
		var sb := length * (k + 1) / RING_SEGMENTS
		_batch(_p(sa, x, y)).pipe(_p(sa, x, y), _p(sb, x, y), radius, color, true, 4)


func _add_person(p: Vector3, facing: Vector3, height: float = 1.0) -> void:
	# Celular (ADR-56): metade do público, para aliviar a cena.
	_people += 1
	if _thin_crowd and _people % 2 == 0:
		return
	var f := facing.normalized()
	var side := Vector3.UP.cross(f).normalized()
	var entry: Array = _crowd[_sector_of(p)]
	entry[0].append(Transform3D(Basis(side, Vector3.UP * height, f), p))
	entry[1].append(CLOTHES[rng.randi() % CLOTHES.size()])


func _person(s: float, x: float, y: float, facing: Vector3) -> void:
	_add_person(_p(s, x, y), facing, rng.randf_range(0.92, 1.08))


## Fileira de público ao longo do anel. `fill` = chance de ter alguém em cada lugar.
func _crowd_row(x: float, y: float, spacing: float, fill: float, facing_local: Vector3, avoid_arch: float = 0.0) -> void:
	var r := track.radius + x
	var count := int(track.length() * r / track.radius / spacing)
	for i in count:
		var s := track.length() * (i + rng.randf_range(-0.2, 0.2)) / count
		if rng.randf() > fill:
			continue
		if avoid_arch > 0.0 and _arch_gap(s) < avoid_arch:
			continue
		if x > 20.0 and _near_bridge(s, 0.0):
			continue
		_person(s, x + rng.randf_range(-0.12, 0.12), y, _local(s, facing_local))


func _near_bridge(s: float, margin: float) -> bool:
	var length := track.length()
	for f: float in BRIDGES:
		if absf(fposmod(s - _bridge_s(f) + length * 0.5, length) - length * 0.5) < 2.5 + margin:
			return true
	return false


func _bridge_s(f: float) -> float:
	return (round(f * ARCHES) + 0.5) * _spacing()


# --- Pista e borda interna ---------------------------------------------------------------------

func _build_floor() -> void:
	# Pista (grade fina, com a parede inclinada) e praça interna (anéis), no mesmo material.
	var material := ShaderMaterial.new()
	material.shader = WET_ASPHALT
	material.set_shader_parameter("noise_tex", ArenaTextures.asphalt_noise())
	material.set_shader_parameter("ring_radius", track.radius)
	material.set_shader_parameter("half_width", track.half_width)
	material.set_shader_parameter("bank_start", track.bank_start)
	material.set_shader_parameter("roof_y", ROOF_Y)
	material.set_shader_parameter("roof_center_x", ROOF_X)
	material.set_shader_parameter("roof_half", ROOF_HALF)
	material.set_shader_parameter("arch_spacing", _spacing())
	material.set_shader_parameter("panel_length", _spacing() / 4.0)
	material.set_shader_parameter("facade_x", FACADE_X)
	material.set_shader_parameter("facade_bottom", LEVELS[0])
	material.set_shader_parameter("facade_top", FACADE_TOP)
	var columns: Array = []
	for j in 29:
		columns.append(lerpf(-track.half_width, track.half_width, j / 28.0))
	_add_floor_mesh(columns, FLOOR_SEGMENTS, true, material)
	_add_floor_mesh([-track.radius, -70.0, -50.0, -36.0, -30.0, -26.0, -20.0, -track.half_width], 90, false, material)


func _add_floor_mesh(columns: Array, segments: int, banked: bool, material: Material) -> void:
	var length := track.length()
	var grid: Array[PackedVector3Array] = []
	var light_grid: Array[PackedColorArray] = []
	for i in segments + 1:
		var s := length * i / segments
		var row := PackedVector3Array()
		var lrow := PackedColorArray()
		for x: float in columns:
			var p := track.to_world(s, x) if banked else _p(s, x, 0.0)
			var n := track.surface_normal(s, x) if banked else Vector3.UP
			var l := light.light_at(p + n * 0.05, n)
			row.append(p)
			lrow.append(Color(minf(l.r * 0.5, 1.0), minf(l.g * 0.5, 1.0), minf(l.b * 0.5, 1.0)))
		grid.append(row)
		light_grid.append(lrow)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in segments:
		for j in columns.size() - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var ii := i + corner.x
				var jj := j + corner.y
				verts.append(grid[ii][jj])
				colors.append(light_grid[ii][jj])
				normals.append(track.surface_normal(length * ii / segments, columns[jj]) if banked else Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Floor" if banked else "Plaza"
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _build_inner_edge() -> void:
	var hw := track.half_width
	var length := track.length()
	# Meio-fio baixo + corrimão vazado: dá para ver o rival do outro lado do anel (M2).
	_ribbon(Vector2(-hw, 0.0), Vector2(-hw, 0.5), CONCRETE, Vector3(1, 0, 0))
	_ribbon(Vector2(-hw, 0.5), Vector2(-hw - 0.6, 0.5), CONCRETE.darkened(0.1), Vector3(0, 1, 0))
	for y: float in [0.85, 1.2]:
		_rail(-hw - 0.3, y, 0.04, IRON)
	for k in RING_SEGMENTS * 2:
		_box(length * k / (RING_SEGMENTS * 2), -hw - 0.3, 0.85, Vector3(0.07, 0.7, 0.07), IRON)
	_crowd_row(-hw - 1.9, 0.0, 0.7, 0.6, Vector3(1, 0, 0))
	_crowd_row(-hw - 2.6, 0.0, 0.75, 0.35, Vector3(1, 0, 0))
	for i in ARCHES:
		var s := _arch_s(i)
		# Luminárias penduradas nos arcos, sobre as bordas da pista: poças de luz no chão.
		for x: float in [-10.0, 11.0]:
			var top_y := LEG_TOP + (APEX - LEG_TOP) * sqrt(maxf(0.0, 1.0 - pow((x - ROOF_X) / ((OUT_LEG - IN_LEG) * 0.5), 2.0)))
			_batch(_p(s, x, 0)).pipe(_p(s, x, top_y - 0.5), _p(s, x, 11.6), 0.03, IRON_DARK, true, 3)
			_box(s, x, 11.45, Vector3(0.9, 0.35, 0.9), IRON_DARK)
			_box(s, x, 11.2, Vector3(0.55, 0.18, 0.55), LAMP, false)
			light.add(_p(s, x, 11.0), Color(1.6, 1.1, 0.65), 16.0)
		# Arandela na perna interna: ilumina o público do lado de dentro.
		_box(s, IN_LEG + 0.75, 5.5, Vector3(0.25, 0.4, 0.5), LAMP, false)
		light.add(_p(s, IN_LEG + 1.5, 5.0), Color(1.3, 0.85, 0.5), 9.0)
		_halo(_p(s, IN_LEG + 0.9, 5.5), Vector2(2.2, 2.2), Color(1.0, 0.7, 0.4) * 0.3, _frame(s).x)
		# Poste na praça interna.
		var ps := s + _spacing() * 0.5
		_batch(_p(ps, -26.0, 0)).pipe(_p(ps, -26.0, 0.0), _p(ps, -26.0, 6.0), 0.1, IRON_DARK, true, 4)
		_box(ps, -26.0, 6.1, Vector3(0.6, 0.3, 0.6), LAMP, false)
		light.add(_p(ps, -26.0, 5.5), Color(1.3, 0.9, 0.55), 12.0)
		_halo(_p(ps, -26.0, 6.1), Vector2(2.4, 2.4), Color(1.0, 0.7, 0.4) * 0.3, _frame(ps).x)


# --- Arquibancada externa e fachada ------------------------------------------------------------

func _build_outer_stands() -> void:
	var hw := track.half_width
	var length := track.length()
	# Parapeito no alto da parede inclinada, alambrado e terraço do público em pé.
	_ribbon(Vector2(hw, 3.4), Vector2(hw, TERRACE_Y), CONCRETE, Vector3(-1, 0, 0))
	_ribbon(Vector2(hw, TERRACE_Y), Vector2(hw + 0.6, TERRACE_Y), CONCRETE.darkened(0.1), Vector3(0, 1, 0))
	_ribbon(Vector2(hw + 0.6, TERRACE_Y - 0.02), Vector2(18.6, TERRACE_Y - 0.02), Color(0.3, 0.28, 0.3), Vector3(0, 1, 0))
	_ribbon(Vector2(hw + 0.5, TERRACE_Y), Vector2(hw + 0.5, TERRACE_Y + 2.4), Color.WHITE, Vector3(-1, 0, 0), _fence, 1.2, 2.0)
	for y: float in [TERRACE_Y + 1.2, TERRACE_Y + 2.4]:
		_rail(hw + 0.5, y, 0.05, IRON)
	for k in RING_SEGMENTS:
		_box(length * k / RING_SEGMENTS, hw + 0.5, TERRACE_Y + 1.25, Vector3(0.1, 2.5, 0.1), IRON)
	# Panos azuis (e alguns vermelhos) presos no alambrado, como na concept art.
	var drapes := int(length / 7.0)
	var w := 1.6 * track.radius / (track.radius + hw)
	for i in drapes:
		if rng.randf() < 0.3:
			continue
		var s := length * i / drapes
		var color := Color(0.18, 0.28, 0.7) if rng.randf() < 0.75 else Color(0.75, 0.14, 0.12)
		var x := hw + 0.42
		var n := -track.outward(s)
		var a := _p(s - w, x, TERRACE_Y + 0.3)
		var b := _p(s + w, x, TERRACE_Y + 0.3)
		var c := _p(s + w, x, TERRACE_Y + 1.6)
		var d := _p(s - w, x, TERRACE_Y + 1.6)
		_batch(a).quad(a, b, c, d, color, true, Rect2(0, 0, 1, 1), n)
		var e := _p(s - w, x - 0.01, TERRACE_Y + 1.4)
		var g := _p(s + w, x - 0.01, TERRACE_Y + 1.4)
		_batch(a).quad(e, g, c + n * 0.01, d + n * 0.01, color.lightened(0.35), true, Rect2(0, 0, 1, 1), n)
	for row in 4:
		_crowd_row(hw + 1.3 + row * 0.8, TERRACE_Y, 0.64, 0.8 - row * 0.15, Vector3(-1, 0, 0))
	# Arquibancada em degraus até o primeiro andar da fachada.
	for k in 6:
		var x0 := 18.6 + 2.0 * k
		var y_top := TERRACE_Y + 1.3 * (k + 1)
		var tread := Color(0.4, 0.36, 0.38) if k % 2 == 0 else Color(0.34, 0.3, 0.32)
		_ribbon(Vector2(x0, y_top - 1.3), Vector2(x0, y_top), Color(0.5, 0.2, 0.16), Vector3(-1, 0, 0))
		_ribbon(Vector2(x0, y_top), Vector2(x0 + 2.0, y_top), tread, Vector3(0, 1, 0))
		_crowd_row(x0 + 0.9, y_top, 0.75, 0.5, Vector3(-1, 0, 0), 1.1)


func _build_facade() -> void:
	var length := track.length()
	_ribbon(Vector2(30.6, LEVELS[0]), Vector2(FACADE_X, LEVELS[0]), Color(0.32, 0.3, 0.3), Vector3(0, 1, 0))
	var bays := int(length * (track.radius + FACADE_X) / track.radius / 6.0)
	for level in LEVELS.size():
		var floor_y: float = LEVELS[level]
		var top_y: float = LEVELS[level + 1] if level + 1 < LEVELS.size() else FACADE_TOP
		# Vitrines acesas e parede acima delas.
		_ribbon(Vector2(FACADE_X, floor_y), Vector2(FACADE_X, floor_y + 4.4), Color.WHITE, Vector3(-1, 0, 0), _shops, 6.0, 1.0, false)
		_ribbon(Vector2(FACADE_X - 0.05, floor_y + 4.4), Vector2(FACADE_X - 0.05, top_y), Color(0.55, 0.3, 0.26), Vector3(-1, 0, 0))
		if level > 0:
			# Sacada: laje, borda, corrimão, público e lanternas vermelhas.
			_ribbon(Vector2(29.4, floor_y), Vector2(FACADE_X, floor_y), Color(0.36, 0.33, 0.34), Vector3(0, 1, 0))
			_ribbon(Vector2(29.4, floor_y - 0.6), Vector2(29.4, floor_y), Color(0.42, 0.38, 0.38), Vector3(-1, 0, 0))
			_ribbon(Vector2(29.4, floor_y - 0.6), Vector2(FACADE_X, floor_y - 0.6), Color(0.3, 0.27, 0.28), Vector3(0, -1, 0))
			_rail(29.5, floor_y + 1.0, 0.05, IRON)
			_crowd_row(30.2, floor_y, 0.75, 0.5, Vector3(-1, 0, 0))
			var lanterns := int(length * (track.radius + 29.4) / track.radius / 2.6)
			for i in lanterns:
				_box(length * i / lanterns, 29.2, floor_y - 1.0, Vector3(0.32, 0.42, 0.32), LANTERN, false)
		for bay in bays:
			var s := length * (bay + 0.5) / bays
			light.add(_p(s, FACADE_X - 1.5, floor_y + 3.0), Color(0.9, 0.55, 0.3), 7.5)
			if rng.randf() < 0.6:
				_awning(s, floor_y, bays)
			if level == 0 and rng.randf() < 0.05:
				_steam_points.append(_p(s, FACADE_X - 1.0, floor_y + 4.0))
	# Platibanda, caixas d'água e antenas.
	_ribbon(Vector2(FACADE_X - 0.3, FACADE_TOP), Vector2(FACADE_X - 0.3, FACADE_TOP + 1.2), Color(0.4, 0.34, 0.33), Vector3(-1, 0, 0))
	_ribbon(Vector2(FACADE_X - 0.3, FACADE_TOP + 1.2), Vector2(FACADE_X + 6.0, FACADE_TOP + 1.2), Color(0.3, 0.27, 0.28), Vector3(0, 1, 0))
	for i in 40:
		var s := rng.randf() * length
		var x := FACADE_X + rng.randf_range(1.5, 5.0)
		if rng.randf() < 0.5:
			_box(s, x, FACADE_TOP + 2.8, Vector3(2.4, 3.0, 2.4), Color(0.4, 0.36, 0.34))
		else:
			_batch(_p(s, x, 0)).pipe(_p(s, x, FACADE_TOP + 1.2), _p(s, x, FACADE_TOP + 7.0), 0.06, IRON, true, 3)
			_box(s, x, FACADE_TOP + 7.1, Vector3(0.25, 0.25, 0.25), Color(1.0, 0.15, 0.1), false)


func _awning(s: float, floor_y: float, bays: int) -> void:
	var half := track.length() / bays * 0.45
	var schemes := [[Color(0.85, 0.18, 0.15), Color(0.95, 0.9, 0.82)], [Color(0.2, 0.32, 0.72), Color(0.92, 0.9, 0.85)],
			[Color(0.3, 0.55, 0.52), Color(0.3, 0.55, 0.52)]]
	var scheme: Array = schemes[rng.randi() % schemes.size()]
	var n := (-track.outward(s) + Vector3.UP).normalized()
	for k in 4:
		var sa := s - half + 2.0 * half * k / 4.0
		var sb := s - half + 2.0 * half * (k + 1) / 4.0
		var a := _p(sa, FACADE_X - 1.7, floor_y + 3.6)
		_batch(a).quad(a, _p(sb, FACADE_X - 1.7, floor_y + 3.6), _p(sb, FACADE_X, floor_y + 4.5), _p(sa, FACADE_X, floor_y + 4.5),
				scheme[k % 2], true, Rect2(0, 0, 1, 1), n)


# --- Estrutura de ferro ------------------------------------------------------------------------

func _arch_point(s: float, t: float, shrink: float = 0.0) -> Vector3:
	var hs := (OUT_LEG - IN_LEG) * 0.5 - shrink
	var h := APEX - LEG_TOP - shrink
	return _p(s, ROOF_X + hs * cos(t), LEG_TOP + h * sin(t))


func _build_arches() -> void:
	var steps := 14
	for i in ARCHES:
		var s := _arch_s(i)
		var b := _batch(_p(s, 0, 0))
		var along := _frame(s).z
		var tint := IRON.lerp(Color(0.55, 0.36, 0.28), rng.randf() * 0.5)
		# Pernas com base de pedra e capitel.
		for x: float in [IN_LEG, OUT_LEG]:
			_box(s, x, LEG_TOP * 0.5, Vector3(1.3, LEG_TOP, 0.9), tint)
			_box(s, x, 0.7, Vector3(2.0, 1.4, 1.5), CONCRETE.darkened(0.25))
			_box(s, x, LEG_TOP + 0.2, Vector3(1.9, 0.5, 1.2), tint.darkened(0.1))
		# Arco duplo (externo e interno) com montantes e diagonais: a renda de ferro da concept art.
		var outer: Array[Vector3] = []
		var inner: Array[Vector3] = []
		for k in steps + 1:
			var t := PI * (1.0 - float(k) / steps)
			outer.append(_arch_point(s, t))
			inner.append(_arch_point(s, t, 1.9))
		for k in steps:
			b.beam(outer[k], outer[k + 1], 0.7, 1.0, along, tint)
			b.beam(inner[k], inner[k + 1], 0.45, 0.5, along, tint)
			b.beam(outer[k], inner[k], 0.3, 0.3, along, tint.darkened(0.1))
			if k % 2 == 0:
				b.beam(outer[k], inner[k + 1], 0.22, 0.22, along, tint.darkened(0.15))
			else:
				b.beam(inner[k], outer[k + 1], 0.22, 0.22, along, tint.darkened(0.15))
		b.beam(outer[steps], inner[steps], 0.3, 0.3, along, tint)


func _build_roof() -> void:
	var sp := _spacing()
	var steps := 14
	for i in ARCHES:
		var s := _arch_s(i)
		var sn := _arch_s(i + 1)
		var s0 := s + 0.4
		var s1 := s + sp - 0.4
		var b := _batch(_p((s0 + s1) * 0.5, 0, 0))
		# Painéis laranja acesos: 3 de largura, 4 por vão; alguns queimados, alguns mais claros.
		for col in 3:
			var x0 := ROOF_X - ROOF_HALF + 2.0 * ROOF_HALF * col / 3.0 + 0.25
			var x1 := ROOF_X - ROOF_HALF + 2.0 * ROOF_HALF * (col + 1) / 3.0 - 0.25
			for row in 4:
				var sa := lerpf(s0, s1, row / 4.0) + 0.2
				var sb := lerpf(s0, s1, (row + 1) / 4.0) - 0.2
				var roll := rng.randf()
				var color := PANEL * rng.randf_range(0.8, 1.0)
				if roll < 0.04:
					color = Color(0.25, 0.12, 0.06)
				elif roll < 0.12:
					color = Color(1.0, 0.75, 0.35)
				color.a = 1.0
				b.quad(_p(sa, x0, ROOF_Y), _p(sb, x0, ROOF_Y), _p(sb, x1, ROOF_Y), _p(sa, x1, ROOF_Y), color, false)
		# Forro escuro por cima (não deixa ver o céu entre os painéis) e vigas da grelha.
		var ax := ROOF_X - ROOF_HALF - 0.5
		var bx := ROOF_X + ROOF_HALF + 0.5
		b.quad(_p(s, ax, ROOF_Y + 0.6), _p(sn, ax, ROOF_Y + 0.6), _p(sn, bx, ROOF_Y + 0.6), _p(s, bx, ROOF_Y + 0.6),
				Color(0.08, 0.06, 0.07), false)
		for x: float in [ax, ROOF_X - ROOF_HALF / 3.0, ROOF_X + ROOF_HALF / 3.0, bx]:
			b.beam(_p(s, x, ROOF_Y - 0.2), _p(sn, x, ROOF_Y - 0.2), 0.35, 0.5, Vector3.UP, IRON_DARK)
		# Terças entre um arco e o próximo, e cruzes de travamento nas laterais.
		for k: int in [1, 3, 5, 9, 11, 13]:
			var t := PI * (1.0 - float(k) / steps)
			b.beam(_arch_point(s, t), _arch_point(sn, t), 0.3, 0.3, Vector3.UP, IRON_DARK)
		for x: float in [IN_LEG, OUT_LEG]:
			b.beam(_p(s, x, LEG_TOP), _p(sn, x, LEG_TOP), 0.5, 0.6, Vector3.UP, IRON_DARK)
			b.beam(_p(s, x, LEG_TOP), _p(sn, x, LEG_TOP - 5.0), 0.18, 0.18, Vector3.UP, IRON_DARK)
			b.beam(_p(s, x, LEG_TOP - 5.0), _p(sn, x, LEG_TOP), 0.18, 0.18, Vector3.UP, IRON_DARK)


func _build_pipes() -> void:
	var length := track.length()
	for spec: Array in [[27.0, 22.0, 0.9], [-20.0, 17.0, 0.7], [29.0, 20.0, 0.5]]:
		var x: float = spec[0]
		var y: float = spec[1]
		var radius: float = spec[2]
		for k in RING_SEGMENTS:
			var sa := length * k / RING_SEGMENTS
			var sb := length * (k + 1) / RING_SEGMENTS
			_batch(_p(sa, x, y)).pipe(_p(sa, x, y), _p(sb, x, y), radius, TEAL, true, 8)
		for i in ARCHES:
			var s := _arch_s(i)
			var along := _frame(s).z * 0.2
			var c := _p(s, x, y)
			_batch(c).pipe(c - along, c + along, radius * 1.2, TEAL.darkened(0.3), true, 8)
			var leg_x := OUT_LEG if x > 0.0 else IN_LEG
			_batch(c).beam(c, _p(s, leg_x, LEG_TOP + 0.4), 0.2, 0.2, Vector3.UP, IRON_DARK)


# --- Ponte do relógio --------------------------------------------------------------------------

func _build_bridges() -> void:
	for f: float in BRIDGES:
		var s := _bridge_s(f)
		var fr := _frame(s)
		var b := _batch(_p(s, 0, 0))
		var x0 := IN_LEG - 1.5
		var x1 := OUT_LEG + 2.5
		var deck := 8.6
		var top := 12.6
		var depth := 3.6
		var xc := (x0 + x1) * 0.5
		var span := x1 - x0
		# Pilares, tabuleiro, banzo superior e telhado.
		for x: float in [x0, x1]:
			_box(s, x, deck * 0.5, Vector3(1.4, deck, depth), BRIDGE_RED.darkened(0.35))
		_box(s, xc, deck - 0.35, Vector3(span, 0.7, depth + 0.4), BRIDGE_RED.darkened(0.2))
		_box(s, xc, top + 0.25, Vector3(span, 0.5, depth + 0.6), BRIDGE_RED.darkened(0.15))
		var posts := int(span / 2.4)
		for side: float in [-1.0, 1.0]:
			var z := fr.z * side * depth * 0.5
			for k in posts + 1:
				var x := x0 + span * k / posts
				b.beam(_p(s, x, deck) + z, _p(s, x, top) + z, 0.22, 0.22, fr.z, BRIDGE_RED)
				if k < posts:
					var xn := x0 + span * (k + 1) / posts
					# Arcos das janelas: duas meias-diagonais por painel, e o guarda-corpo embaixo.
					var mid := _p(s, (x + xn) * 0.5, top - 0.9) + z
					b.beam(_p(s, x, top - 0.2) + z, mid, 0.14, 0.14, fr.z, BRIDGE_RED.lightened(0.1))
					b.beam(mid, _p(s, xn, top - 0.2) + z, 0.14, 0.14, fr.z, BRIDGE_RED.lightened(0.1))
					var zz := z * 1.02
					b.quad(_p(s, x, deck) + zz, _p(s, xn, deck) + zz, _p(s, xn, deck + 1.0) + zz, _p(s, x, deck + 1.0) + zz,
							BRIDGE_RED.darkened(0.25), true, Rect2(0, 0, 1, 1), fr.z * side)
			b.beam(_p(s, x0, top - 0.2) + z, _p(s, x1, top - 0.2) + z, 0.3, 0.3, Vector3.UP, BRIDGE_RED)
			# Público na ponte, olhando a pista.
			var people := int(span / 0.65)
			for k in people:
				if rng.randf() < 0.65:
					var x := x0 + 1.0 + (span - 2.0) * k / people
					_add_person(_p(s, x, deck) + z * 0.55, fr.z * side)
		# Lâmpadas sob o tabuleiro.
		for k in 9:
			var x := lerpf(x0 + 2.0, x1 - 2.0, k / 8.0)
			_box(s, x, deck - 0.85, Vector3(0.4, 0.25, 0.4), LAMP, false)
			light.add(_p(s, x, deck - 1.2), Color(1.3, 0.85, 0.45), 11.0)
			_halo(_p(s, x, deck - 0.9), Vector2(1.8, 1.8), Color(1.0, 0.7, 0.35) * 0.35, fr.z)
		# Relógio nas duas faces, com moldura dourada e pináculos.
		for side: float in [-1.0, 1.0]:
			var n := fr.z * side
			var c := _p(s, xc, top + 2.3) + n * (depth * 0.5 + 0.45)
			var r := 2.2
			var right := fr.x * (-side)
			var up := Vector3.UP
			_clock.quad(c - right * r - up * r, c + right * r - up * r, c + right * r + up * r, c - right * r + up * r,
					Color.WHITE, false, Rect2(0, 0, 1, 1), n)
			b.box(c - n * 0.2, Basis(right * 2.35, up * 2.35, n * 0.2), Color(0.85, 0.62, 0.2))
			b.box(c - n * 0.25 + up * 2.9, Basis(right * 1.2, up * 0.4, n * 0.25), Color(0.85, 0.62, 0.2))
			_halo(c + n * 0.1, Vector2(7.0, 7.0), Color(1.0, 0.8, 0.5) * 0.25, n)
			light.add(c + n * 1.5, Color(1.0, 0.85, 0.6), 7.0)
		for x: float in [x0, xc - 6.0, xc + 6.0, x1]:
			b.pipe(_p(s, x, top + 0.5), _p(s, x, top + 2.6), 0.12, Color(0.85, 0.62, 0.2), true, 4)
			_box(s, x, top + 2.8, Vector3(0.35, 0.5, 0.35), Color(0.9, 0.7, 0.3))


# --- Estandartes e letreiros ---------------------------------------------------------------------

func _banner_quad(s: float, x: float, top_y: float, width: float, lion: bool, facing_in: bool) -> void:
	var fr := _frame(s)
	var n := -fr.x if facing_in else fr.x
	var right := fr.z if facing_in else -fr.z  # direita de quem olha do lado da pista
	var c := _p(s, x, top_y)
	var h := width * 2.0
	var uv := Rect2(0.0, 0.0, 0.5, 1.0) if lion else Rect2(0.5, 0.0, 0.5, 1.0)
	var bl := c - right * width * 0.5 - Vector3.UP * h
	var br := c + right * width * 0.5 - Vector3.UP * h
	_banners.quad(bl, br, c + right * width * 0.5, c - right * width * 0.5, Color(1.8, 1.8, 1.8), true, uv, n)
	_batch(c).beam(c - right * width * 0.62, c + right * width * 0.62, 0.12, 0.12, Vector3.UP, Color(0.85, 0.62, 0.2))
	light.add(c + n * 2.5 - Vector3.UP * h * 0.45, Color(0.8, 0.6, 0.45), 6.0)


func _build_banners() -> void:
	var sp := _spacing()
	for i in ARCHES:
		var s := _arch_s(i) + sp * 0.5
		if _near_bridge(s, 1.0):
			continue
		_banner_quad(s, 28.9, FACADE_TOP - 0.5, 4.2, i % 2 == 0, true)
		if i % 2 == 1:
			_banner_quad(_arch_s(i) + 1.0, IN_LEG + 0.75, LEG_TOP - 0.4, 2.6, (i / 2) % 2 == 0, false)


func _sign(s: float, x: float, center_y: float, index: int, facing_in: bool) -> void:
	var fr := _frame(s)
	var n := -fr.x if facing_in else fr.x
	var right := fr.z if facing_in else -fr.z
	var size: Vector2i = _sign_atlas.sizes[index]
	var rect: Rect2 = _sign_atlas.rects[index]
	var half := Vector2(size) * PX * 0.5
	var c := _p(s, x, center_y)
	_signs.quad(c - right * half.x - Vector3.UP * half.y, c + right * half.x - Vector3.UP * half.y,
			c + right * half.x + Vector3.UP * half.y, c - right * half.x + Vector3.UP * half.y, Color.WHITE, false, rect, n)
	var color: Color = ArenaTextures.SIGNS[index][3]
	_halo(c - n * 0.05, half * 2.0 + Vector2(2.4, 2.4), color * 0.45, n)
	light.add(c + n * 1.2, color * 0.9, 7.0)


func _build_facade_signs() -> void:
	var length := track.length()
	var count := ArenaTextures.SIGNS.size()
	var slots := 34
	for i in slots:
		var s := length * (i + rng.randf_range(0.2, 0.8)) / slots
		var index := rng.randi() % count
		var vertical: bool = ArenaTextures.SIGNS[index][1]
		var size: Vector2i = _sign_atlas.sizes[index]
		var floor_y: float = LEVELS[1 + rng.randi() % 2]
		if vertical:
			# Pendurado na sacada, descendo em frente às vitrines de baixo.
			_sign(s, 29.0, floor_y - 0.8 - size.y * PX * 0.5, index, true)
		else:
			_sign(s, 29.1, floor_y + 0.8 + size.y * PX * 0.5, index, true)
	# Letreiros grandes no alto da fachada.
	for i in 10:
		var index: int = [0, 2, 4, 7][i % 4]
		_sign(length * (i + 0.5) / 10.0, FACADE_X - 0.5, FACADE_TOP + 2.0, index, true)


func _halo(c: Vector3, size: Vector2, color: Color, n: Vector3) -> void:
	var right := Vector3.UP.cross(n).normalized()
	var up := n.cross(right).normalized()
	var hx := right * size.x * 0.5
	var hy := up * size.y * 0.5
	_halos.quad(c - hx - hy, c + hx - hy, c + hx + hy, c - hx + hy, color, false, Rect2(0, 0, 1, 1), n)


# --- Campo interno: cabines, barracas e cidade --------------------------------------------------

func _build_booths() -> void:
	for f: float in BOOTHS:
		var s := track.length() * f
		var fr := _frame(s)
		var x := IN_LEG - 4.0
		# Plataforma enferrujada, mesa com três monitores CRT, toldo e luminária.
		_box(s, x, 0.55, Vector3(2.6, 1.1, 4.2), Color(0.5, 0.38, 0.3))
		_box(s, x + 1.1, 1.55, Vector3(0.6, 0.9, 4.2), Color(0.75, 0.14, 0.12))
		for k in 3:
			var c := _p(s, x + 0.4, 1.75) + fr.z * (k - 1) * 1.3
			_batch(c).box(c, Basis(fr.x * 0.32, Vector3.UP * 0.28, fr.z * 0.36), Color(0.6, 0.6, 0.58))
			var sc := c + fr.x * 0.33
			_batch(c).quad(sc - fr.z * 0.28 - Vector3.UP * 0.2, sc + fr.z * 0.28 - Vector3.UP * 0.2, sc + fr.z * 0.28 + Vector3.UP * 0.2,
					sc - fr.z * 0.28 + Vector3.UP * 0.2, Color(0.55, 0.95, 0.95), false, Rect2(0, 0, 1, 1), fr.x)
		for z: float in [-2.0, 2.0]:
			_batch(_p(s, x, 0)).pipe(_p(s, x - 1.2, 1.1) + fr.z * z, _p(s, x - 1.2, 3.3) + fr.z * z, 0.06, IRON, true, 4)
		_box(s, x - 0.2, 3.35, Vector3(3.2, 0.15, 4.6), Color(0.45, 0.4, 0.38))
		_box(s, x + 0.6, 3.0, Vector3(0.45, 0.3, 0.45), LAMP, false)
		light.add(_p(s, x + 0.6, 2.6), Color(1.4, 0.95, 0.55), 8.0)
		light.add(_p(s, x + 1.2, 1.8), Color(0.3, 0.7, 0.75), 4.0)


func _build_market() -> void:
	var length := track.length()
	var stalls := 30
	var count := ArenaTextures.SIGNS.size()
	for i in stalls:
		var s := length * (i + rng.randf_range(0.3, 0.7)) / stalls
		var x := -34.0
		var fr := _frame(s)
		var w := 4.0
		_box(s, x + 1.4, 0.5, Vector3(1.2, 1.0, w), Color(0.5, 0.36, 0.28))
		_box(s, x - 1.0, 1.4, Vector3(0.4, 2.8, w), Color(0.4, 0.3, 0.27))
		var back := _p(s, x - 0.7, 0.0)
		_shops.quad(back - fr.z * w * 0.5, back + fr.z * w * 0.5, back + fr.z * w * 0.5 + Vector3.UP * 2.6, back - fr.z * w * 0.5 + Vector3.UP * 2.6,
				Color.WHITE, false, Rect2(0, 0, w / 6.0, 1), fr.x)
		var scheme: Color = [Color(0.85, 0.18, 0.15), Color(0.2, 0.32, 0.72), Color(0.95, 0.6, 0.15)][i % 3]
		var n := (fr.x + Vector3.UP).normalized()
		for k in 4:
			var za := fr.z * (-w * 0.5 + w * k / 4.0)
			var zb := fr.z * (-w * 0.5 + w * (k + 1) / 4.0)
			var a := _p(s, x + 2.2, 2.4) + za
			_batch(a).quad(a, _p(s, x + 2.2, 2.4) + zb, _p(s, x - 1.2, 3.1) + zb, _p(s, x - 1.2, 3.1) + za,
					scheme if k % 2 == 0 else Color(0.95, 0.9, 0.82), true, Rect2(0, 0, 1, 1), n)
		for k in 3:
			var c := _p(s, x + 2.1, 2.0) + fr.z * (k - 1) * 1.4
			_batch(c).box(c, Basis(fr.x * 0.15, Vector3.UP * 0.2, fr.z * 0.15), LANTERN, false)
		light.add(_p(s, x + 2.8, 2.0), Color(1.4, 0.85, 0.45), 9.0)
		if i % 2 == 0:
			_sign(s, x - 0.4, 4.6, rng.randi() % count, false)
		if rng.randf() < 0.3:
			_steam_points.append(_p(s, x + 1.0, 2.6))
		for k in 4:
			if rng.randf() < 0.7:
				_person(s + rng.randf_range(-2.0, 2.0), x + rng.randf_range(2.4, 5.0), 0.0, _local(s, Vector3(-1, 0, rng.randf_range(-0.5, 0.5))))


func _build_city_core() -> void:
	# Bloco de torres no centro do anel: a "cidade atrás dos arcos" vista do outro lado.
	for gx in range(-2, 3):
		for gz in range(-2, 3):
			var p := Vector2(gx * 13.0, gz * 13.0) + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
			if p.length() >= 34.0:
				continue
			var size := Vector2(rng.randf_range(8.0, 11.0), rng.randf_range(8.0, 11.0))
			var h := 95.0 if p.length() < 4.0 else rng.randf_range(24.0, 70.0)
			_tower(Vector3(p.x, 0.0, p.y), size, h, true)


func _build_skyline() -> void:
	for i in 110:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 110.0
		var r := rng.randf_range(175.0, 330.0)
		var h := rng.randf_range(50.0, 120.0) + (r - 175.0) * 0.45
		var size := Vector2(rng.randf_range(14.0, 30.0), rng.randf_range(14.0, 30.0))
		_tower(Vector3(cos(a) * r, 0.0, sin(a) * r), size, h, false)


func _tower(base: Vector3, size: Vector2, h: float, near: bool) -> void:
	var yaw := 0.0 if near else rng.randf() * TAU
	var bx := Vector3(cos(yaw), 0, sin(yaw)) * size.x * 0.5
	var bz := Vector3(-sin(yaw), 0, cos(yaw)) * size.y * 0.5
	var up := Vector3.UP * h
	var tint := Color.WHITE * rng.randf_range(0.75, 1.05)
	tint.a = 1.0
	var corners: Array[Vector3] = [base - bx - bz, base + bx - bz, base + bx + bz, base - bx + bz]
	for k in 4:
		var a := corners[k]
		var b := corners[(k + 1) % 4]
		var n := ((a + b) * 0.5 - base).normalized()
		_windows.quad(a, b, b + up, a + up, tint, false, Rect2(rng.randf(), 0, a.distance_to(b) / 8.0, h / 8.0), n)
	var top := _batch(base)
	top.quad(corners[0] + up, corners[1] + up, corners[2] + up, corners[3] + up, Color(0.05, 0.06, 0.09), false)
	if rng.randf() < 0.6:
		top.box(base + up + Vector3.UP * 1.5, Basis(Vector3.RIGHT * 0.5, Vector3.UP * 1.5, Vector3.BACK * 0.5), Color(0.1, 0.1, 0.12), false)
		top.box(base + up + Vector3.UP * 3.3, Basis(Vector3.RIGHT * 0.5, Vector3.UP * 0.3, Vector3.BACK * 0.5), Color(1.0, 0.15, 0.1), false)
	if near and rng.randf() < 0.7:
		# Faixa vertical de neon numa das quinas.
		var col: Color = [Color(1.0, 0.35, 0.72), Color(0.35, 1.0, 0.9), Color(1.0, 0.6, 0.2)][rng.randi() % 3]
		var a := corners[rng.randi() % 4]
		var n := (a - base).normalized()
		var side := Vector3.UP.cross(n).normalized() * 0.4
		var y0 := Vector3.UP * h * rng.randf_range(0.2, 0.4)
		var y1 := Vector3.UP * h * rng.randf_range(0.6, 0.9)
		var o := a + n * 0.3
		top.quad(o - side + y0, o + side + y0, o + side + y1, o - side + y1, col, false, Rect2(0, 0, 1, 1), n)
		_halo(a + n * 0.2 + (y0 + y1) * 0.5, Vector2(3.0, (y1 - y0).y + 3.0), col * 0.3, n)


func _build_steam() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.85, 0.82, 0.85, 0.22)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	quad.material = mat
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.0))
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	for p in _steam_points:
		var steam := CPUParticles3D.new()
		steam.name = "Steam"
		steam.mesh = quad
		steam.amount = 8
		steam.lifetime = 3.0
		steam.preprocess = 3.0
		steam.direction = Vector3.UP
		steam.spread = 12.0
		steam.gravity = Vector3(0, 0.25, 0)
		steam.initial_velocity_min = 0.6
		steam.initial_velocity_max = 1.1
		steam.scale_amount_min = 0.8
		steam.scale_amount_max = 2.2
		steam.scale_amount_curve = curve
		steam.color_ramp = fade
		steam.position = p
		add_child(steam)


# --- Montagem ----------------------------------------------------------------------------------

func _commit() -> void:
	var shade := light.shade
	var plain := _material()
	for i in SECTORS:
		_add(_sectors[i].commit(shade, 1.0), plain, "Scenery%d" % i)
	_add(_fence.commit(shade, 1.0), _material(ArenaTextures.fence(), true), "Fence")
	_add(_banners.commit(shade, 1.0), _material(ArenaTextures.banner_atlas(), true), "Banners")
	_add(_signs.commit(shade, 1.0), _material(_sign_atlas.texture), "Signs")
	_add(_shops.commit(shade, 1.0), _material(ArenaTextures.shopfront()), "Shopfronts")
	var city := _material(ArenaTextures.windows())
	city.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_add(_windows.commit(shade, 1.0), city, "CityWindows")
	_add(_clock.commit(shade, 1.0), _material(ArenaTextures.clock_face(), true), "Clocks")
	_add(_halos.commit(shade), _material(ArenaTextures.halo(), false, true), "Halos")
	_commit_crowd()


func _commit_crowd() -> void:
	var person := _person_mesh()
	var material := ShaderMaterial.new()
	material.shader = CROWD_SHADER
	for i in SECTORS:
		var entry: Array = _crowd[i]
		var transforms: Array = entry[0]
		var clothes: Array = entry[1]
		if transforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = person
		mm.instance_count = transforms.size()
		for k in transforms.size():
			var t: Transform3D = transforms[k]
			mm.set_instance_transform(k, t)
			var l := light.light_at(t.origin + Vector3.UP * 1.3, t.basis.z.normalized())
			var c: Color = clothes[k]
			var lum := (l.r + l.g + l.b) / 3.0
			var crowd_col := ArenaLight.pastel(Color(minf(c.r * l.r * 1.4, 1.0), minf(c.g * l.g * 1.4, 1.0), minf(c.b * l.b * 1.4, 1.0)), 0.8)
			mm.set_instance_color(k, Color(crowd_col, minf(lum * 0.7, 1.0)))
		var node := MultiMeshInstance3D.new()
		node.name = "Crowd%d" % i
		node.multimesh = mm
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


## Boneco do público: calça, casaco (cor da instância), cabeça e cabelo. ~36 triângulos.
func _person_mesh() -> ArrayMesh:
	var b := SceneryBatch.new()
	# A parte vai no UV.x (0 casaco, 1 calça, 2 pele, 3 cabelo); a cor vem da instância.
	b.box(Vector3(0, 0.43, 0), Basis(Vector3.RIGHT * 0.17, Vector3.UP * 0.43, Vector3.BACK * 0.12), Color.WHITE, false, true, Rect2(1, 0, 0, 0))
	b.box(Vector3(0, 1.16, 0), Basis(Vector3.RIGHT * 0.23, Vector3.UP * 0.31, Vector3.BACK * 0.14), Color.WHITE, false, true, Rect2(0, 0, 0, 0))
	b.box(Vector3(0, 1.58, 0), Basis(Vector3.RIGHT * 0.11, Vector3.UP * 0.12, Vector3.BACK * 0.11), Color.WHITE, false, true, Rect2(2, 0, 0, 0))
	b.box(Vector3(0, 1.72, 0), Basis(Vector3.RIGHT * 0.12, Vector3.UP * 0.03, Vector3.BACK * 0.12), Color.WHITE, false, true, Rect2(3, 0, 0, 0))
	return b.commit(Callable())


func _material(texture: Texture2D = null, scissor: bool = false, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if texture:
		m.albedo_texture = texture
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if scissor:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
	if additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	return m


func _add(mesh: ArrayMesh, material: Material, node_name: String) -> void:
	if mesh.get_surface_count() == 0:
		return
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
