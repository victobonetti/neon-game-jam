extends Node3D
## O cenário da LINHA ZERO (ADR-164): um metrô futurista que foi abandonado e virou muro de pichação. Corredor
## em círculo, dois túneis em cruz, a estação no meio, vagões mortos e plataformas vazias. Concreto sujo, luz
## fria falhando, anúncios holográficos quebrados. O que é do trem (trilho novo, fitas no chão, barreiras das
## bocas) tem material próprio por túnel, para acender em vermelho no aviso (`set_alarm`).

const GRAFFITI := preload("res://src/tracks/posters/metro_graffiti.png")
const POSTERS := preload("res://src/tracks/posters/torcido.png")
const LOOK := {"pale": 0.12, "lift": 0.05, "veil": Vector3(0.16, 0.12, 0.24), "grain": 0.5, "stains": 0.95, "gain": 1.1}
const CONCRETE := Color(0.5, 0.49, 0.54)
const DARK := Color(0.2, 0.19, 0.24)
const PANEL := Color(0.58, 0.64, 0.64)
const RUST := Color(0.45, 0.25, 0.16)
const YELLOW := Color(0.95, 0.72, 0.12)
const COLD := Color(0.62, 0.95, 1.0)
const PINK := Color(1.0, 0.25, 0.62)
const VIOLET := Color(0.6, 0.32, 1.0)
const TEAL := Color(0.15, 0.85, 0.8)
const RED := Color(1.0, 0.1, 0.12)
const ROOF := 5.5  ## m
const HALL := 7.2  ## m: teto da estação
const RIB := 7.2  ## m entre as costelas do corredor
## Pedaços da folha de pichações (UV): 6 pixações, 4 letras gordas, 8 símbolos.
const PIXO := 6
const FAT := 4

var track: MetroTrack
var field: MetroField
var rng := RandomNumberGenerator.new()
var follow: Node3D
var _kit: StreetKit
var _paint := SceneryBatch.new()
var _holo := SceneryBatch.new()
var _floor := SurfaceTool.new()
var _alarm_lines: Array[SceneryBatch] = [SceneryBatch.new(), SceneryBatch.new()]
var _gates: Array[SceneryBatch] = [SceneryBatch.new(), SceneryBatch.new()]
var _line_mats: Array[ShaderMaterial] = []
var _gate_mats: Array[ShaderMaterial] = []
var _halo_mats: Array[ShaderMaterial] = []
var _beacons: Array[Array] = [[], []]
var _lamps: Array[OmniLight3D] = []
var _edge := 0.0  ## m de `s` do meio da boca até onde o muro de dentro recomeça
var _hole := 0.0  ## o mesmo no portão de fora


func build(p_track: RingTrack) -> void:
	for step in build_steps(p_track):
		step.call()


func build_steps(p_track: RingTrack) -> Array[Callable]:
	track = p_track as MetroTrack
	field = track.field as MetroField
	rng.seed = 164
	_kit = StreetKit.new(track, 1640)
	var rim := track.radius - track.half_width
	_edge = asin(field.half_at(rim) / rim) * track.radius
	_hole = asin((MetroTrain.HALF + 0.7) / (track.radius + track.half_width)) * track.radius
	var steps: Array[Callable] = [_light_ring]
	for k in 4:
		steps.append_array([_build_wall.bind(k), _build_outside.bind(k), _build_ceiling.bind(k), _build_tunnel.bind(k), _build_portal.bind(k)])
	steps.append_array([_build_station, _build_rails, _build_floor])
	steps.append_array(_kit.commit_steps(self, shade, LOOK, 1.0))
	steps.append_array([_commit_paint, _commit_alarm])
	return steps


# --- Ambiente ------------------------------------------------------------------------------------

static func make_environment(parent: Node) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.02, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.8)
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.045, 0.085)
	env.fog_density = 0.016
	env.fog_sky_affect = 0.0
	SceneLook.reflect_sky(env, Color(0.35, 0.45, 0.5), Color(0.28, 0.12, 0.3), Color(0.05, 0.04, 0.07))
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	for spec: Array in [["Tubes", Vector3(0.25, -1.0, 0.15), Color(0.75, 0.95, 1.0), 0.75], ["Neon", Vector3(-0.8, -0.25, -0.5), Color(1.0, 0.45, 0.8), 0.45]]:
		var sun := DirectionalLight3D.new()
		sun.name = spec[0]
		sun.basis = Basis.looking_at((spec[1] as Vector3).normalized(), Vector3.UP if absf((spec[1] as Vector3).normalized().y) < 0.95 else Vector3.RIGHT)
		sun.light_color = spec[2]
		sun.light_energy = spec[3]
		parent.add_child(sun)


func shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var l := _kit.light_at(p, n)
	var up := 0.05 * n.y
	return Color(minf(base.r * (0.38 + up + l.r * 1.5), 1.0), minf(base.g * (0.38 + up + l.g * 1.5), 1.0), minf(base.b * (0.47 + up + l.b * 1.5), 1.0))


## O aviso da passagem `k`: fitas, barreiras e giroflexes do túnel dela. `level`: −1 livre, 0–1 aviso, 1 passando.
func set_alarm(k: int, level: float, way: Vector3) -> void:
	for axis in 2:
		var on := k >= 0 and absf(way.dot(MetroField.way(axis))) > 0.9
		var beat := 0.0
		if on:
			beat = 1.0 if level >= 1.0 else 0.35 + 0.65 * absf(sin(Time.get_ticks_msec() * 0.001 * lerpf(5.0, 11.0, level)))
		_line_mats[axis].set_shader_parameter("alarm", beat)
		_gate_mats[axis].set_shader_parameter("alarm", beat)
		_gate_mats[axis].set_shader_parameter("open", 1.0 if on and level >= 1.0 else 0.0)
		_halo_mats[axis].set_shader_parameter("power", beat)
		for e in 2:
			var lamp := _lamps[axis * 2 + e]
			lamp.visible = on
			lamp.light_energy = 5.0 * beat


# --- Peças ---------------------------------------------------------------------------------------

## Ponto do túnel `k`: a `r` m do centro, `l` m para o lado.
func _t(k: int, r: float, l: float, y: float) -> Vector3:
	var w := MetroField.way(k)
	var v := Vector3(-w.z, 0.0, w.x)
	return w * sqrt(maxf(0.0, r * r - l * l)) + v * l + Vector3.UP * y


## Pichação no muro: do `s` do meio, colada em `x`, com a base em `y`.
func _tag(s: float, x: float, y: float, w: float, h: float, cell: Rect2) -> void:
	var n := maxi(1, ceili(w / 2.0))
	var side := -signf(x)
	for i in n:
		var a := float(i) / n
		var b := float(i + 1) / n
		# Lida da pista: no muro de fora o texto corre para um lado, no de dentro para o outro.
		var u0 := a if side > 0.0 else 1.0 - a
		var u1 := b if side > 0.0 else 1.0 - b
		var s0 := s + (a - 0.5) * w
		var s1 := s + (b - 0.5) * w
		var uv := Rect2(cell.position.x + cell.size.x * u0, cell.position.y, cell.size.x * (u1 - u0), cell.size.y)
		var nrm := track.outward(s) * side
		_paint.quad(_kit.p(s0, x, y), _kit.p(s1, x, y), _kit.p(s1, x, y + h), _kit.p(s0, x, y + h), Color(0.95, 0.95, 0.95), true, uv, nrm)


## Num plano qualquer: `right` e `up` já com a meia-medida.
func _tag_flat(c: Vector3, right: Vector3, up: Vector3, cell: Rect2) -> void:
	_paint.quad(c - right - up, c + right - up, c + right + up, c - right + up, Color(0.95, 0.95, 0.95), true, cell, right.cross(up).normalized())


func _pixo() -> Rect2:
	var i := rng.randi() % PIXO
	return Rect2(0.5 * (i % 2), 0.125 * (i / 2), 0.5, 0.125)


func _fat() -> Rect2:
	var i := rng.randi() % FAT
	return Rect2(0.5 * (i % 2), 0.375 + 0.25 * (i / 2), 0.5, 0.25)


func _icon() -> Rect2:
	return Rect2(0.125 * (rng.randi() % 8), 0.875, 0.125, 0.125)


## Cobre um trecho de muro de pichação.
func _bomb(s0: float, s1: float, x: float, y: float = 0.0) -> void:
	var s := s0 + 1.0
	while s < s1 - 1.0:
		var roll := rng.randf()
		if roll < 0.34:
			var w := minf(rng.randf_range(4.0, 5.6), s1 - s)
			_tag(s + w * 0.5, x, y + rng.randf_range(0.35, 1.0), w, w * 0.5, _fat())
			s += w * 0.92
		elif roll < 0.8:
			var w := minf(rng.randf_range(4.5, 7.0), s1 - s)
			_tag(s + w * 0.5, x, y + rng.randf_range(1.2, 2.9), w, rng.randf_range(1.2, 1.7), _pixo())
			if rng.randf() < 0.6:
				_tag(s + w * rng.randf_range(0.2, 0.8), x, y + 0.3, 1.1, 1.1, _icon())
			s += w * 0.85
		else:
			s += rng.randf_range(1.5, 4.0)


## Tubo de luz no teto. Um terço está morto; alguns trocados por neon.
func _tube(c: Vector3, along: Vector3) -> void:
	var b := _kit._solid[_kit.chunk_at(c)]
	var side := along.cross(Vector3.UP)
	b.box(c + Vector3.UP * 0.1, Basis(side * 0.22, Vector3.UP * 0.08, along * 1.35), DARK, true, false)
	var roll := rng.randf()
	var color := COLD if roll < 0.52 else ([PINK, VIOLET, TEAL][rng.randi() % 3] as Color)
	if roll > 0.72:
		b.box(c, Basis(side * 0.09, Vector3.UP * 0.05, along * 1.25), Color(0.16, 0.17, 0.2), true, false)
		return
	b.box(c, Basis(side * 0.09, Vector3.UP * 0.05, along * 1.25), color.lerp(Color.WHITE, 0.45), false, false)
	_kit.add_light(c - Vector3.UP * 0.4, color * 0.95, 11.0)
	_kit.halo(c - Vector3.UP * 0.1, 4.6, color * 0.3, 2.2)


func _light_ring() -> void:
	var n := roundi(track.length() / RIB)
	for i in n:
		var s := track.length() * (i + 0.5) / n
		var x := -2.6 if i % 2 == 0 else 2.6
		_tube(_kit.p(s, x, ROOF - 0.16), track.tangent(s))


# --- O corredor ------------------------------------------------------------------------------------

## Muro de dentro, da boca `k` à seguinte (o sentido de `s` é contra o ângulo, então a seguinte é a anterior).
func _build_wall(k: int) -> void:
	var quarter := track.length() * 0.25
	var s0 := field.mouth_s(k) + _edge
	var s1 := s0 + quarter - _edge * 2.0
	_face(s0, s1, -track.half_width - 0.02, 1.0)
	_bomb(s0 + 0.6, s1 - 0.6, -track.half_width + 0.17)
	# Canos no canto do teto.
	for q: Array in [[5.15, 0.13, RUST], [4.85, 0.09, CONCRETE * 0.7], [4.62, 0.06, TEAL * 0.35]]:
		_kit.rail(s0, s1, -track.half_width + 0.3, q[0], q[1], q[2])
	_holo_ad(s0 + (s1 - s0) * rng.randf_range(0.3, 0.7), -1.0, k)


## Painéis do muro e a chanfra que encosta no teto. `side`: para onde a pista fica (+x ou −x).
func _face(s0: float, s1: float, x: float, side: float) -> void:
	_kit.ribbon(s0, s1, Vector2(x, 0.0), Vector2(x, 0.5), DARK, null, 0.0, 1.0, true, 3.0)
	_kit.ribbon(s0, s1, Vector2(x, 0.5), Vector2(x, 4.1), CONCRETE, null, 0.0, 1.0, true, 3.0)
	_kit.ribbon(s0, s1, Vector2(x, 4.1), Vector2(x + 1.3 * side, ROOF), CONCRETE * 0.8, null, 0.0, 1.0, true, 3.0)
	_kit.ribbon(s0, s1, Vector2(x + 0.06 * side, 0.5), Vector2(x + 0.06 * side, 0.62), TEAL * 0.6 if rng.randf() < 0.5 else PINK * 0.6, null, 0.0, 1.0, false, 3.0)
	var n := maxi(1, roundi((s1 - s0) / 2.4))
	for i in n:
		if rng.randf() < 0.2:
			continue  # placa arrancada
		var s := lerpf(s0, s1, (i + 0.5) / n)
		var tone := PANEL * rng.randf_range(0.62, 1.05)
		if rng.randf() < 0.12:
			tone = RUST
		_kit.box(s, x + 0.01 * side, 2.15, Vector3(0.1, 2.7, (s1 - s0) / n - 0.1), tone)
	var s := s0 + 0.35
	while s < s1:
		_kit.box(s, x + 0.12 * side, 2.1, Vector3(0.32, 4.2, 0.55), CONCRETE * 0.85)
		s += RIB


## Lado de fora, do portão `k` ao seguinte: metade vagão morto, metade plataforma vazia.
func _build_outside(k: int) -> void:
	var quarter := track.length() * 0.25
	var s0 := field.mouth_s(k) + _hole
	var s1 := s0 + quarter - _hole * 2.0
	var mid := (s0 + s1) * 0.5
	var bay := 17.0
	var x := track.half_width + 0.02
	_face(s0, mid - bay, x, -1.0)
	_face(mid + bay, s1, x, -1.0)
	_bomb(s0 + 0.8, mid - bay - 0.4, x - 0.2)
	_bomb(mid + bay + 0.4, s1 - 0.8, x - 0.2)
	_holo_ad(mid - bay - 5.0, 1.0, k + 1)
	# O vão: colunas na frente, guarda amarela, teto e parede do fundo.
	var deep := 11.4
	_kit.ribbon(mid - bay, mid + bay, Vector2(deep, 0.0), Vector2(deep, ROOF), CONCRETE * 0.7)
	_kit.ribbon(mid - bay, mid + bay, Vector2(x - 1.3, ROOF), Vector2(deep, ROOF), CONCRETE * 0.55)
	for e: float in [-1.0, 1.0]:
		var s := mid + bay * e
		_kit.box(s, (x + deep) * 0.5, ROOF * 0.5, Vector3(deep - x, ROOF, 0.3), CONCRETE * 0.8)
	var c := mid - bay
	while c <= mid + bay + 0.1:
		_kit.box(c, x + 0.28, ROOF * 0.5, Vector3(0.5, ROOF, 0.7), CONCRETE)
		_tag(c, x, 0.9, 0.6, 0.6, _icon())
		c += bay / 2.0
	if k % 2 == 0:
		_kit.rail(mid - bay, mid + bay, x + 0.2, 0.95, 0.06, YELLOW * 0.8)
		_kit.rail(mid - bay, mid + bay, x + 0.2, 0.5, 0.05, YELLOW * 0.7)
		_kit.ribbon(mid - bay, mid + bay, Vector2(x, 0.0), Vector2(deep, 0.0), DARK * 0.8)
		for e: float in [-1.0, 1.0]:
			_wagon(mid + 8.4 * e, x + 2.35, e)
	else:
		_platform(mid, bay, x, deep)


## Vagão parado há anos: branco encardido, vidro quebrado, pichado de ponta a ponta.
func _wagon(s: float, x: float, seed_side: float) -> void:
	var out := track.outward(s)
	var along := track.tangent(s)
	var c := _kit.p(s, x, 0.0)
	var b := _kit.solid(s)
	var long := 7.6
	var wide := 1.45
	var tilt := Basis(along, 0.03 * seed_side)
	var o := tilt * out
	var u := tilt * Vector3.UP
	var body := Color(0.6, 0.6, 0.58)
	b.box(c + u * 0.55, Basis(o * wide * 0.9, u * 0.25, along * long), DARK)
	b.box(c + u * 1.9, Basis(o * wide, u * 1.15, along * long), body)
	b.box(c + u * 3.2, Basis(o * wide * 0.86, u * 0.17, along * (long - 0.1)), body * 0.7)
	b.box(c + u * 1.02 - o * (wide + 0.01), Basis(o * 0.015, u * 0.1, along * long), Color(0.2, 0.3, 0.55))
	var lit := rng.randf() < 0.6
	for i in 6:
		var at := c + along * lerpf(-long + 1.0, long - 1.0, i / 5.0)
		var door := i == 1 or i == 4
		var face := at - o * (wide + 0.02) + u * (2.25 if not door else 1.95)
		var glass := Color(0.05, 0.05, 0.08)
		var on := lit and rng.randf() < 0.45
		if on:
			glass = [TEAL * 0.8, PINK * 0.7, Color(1.0, 0.7, 0.35)][rng.randi() % 3]
			_kit.add_light(face - o * 0.8, glass, 6.0)
		b.box(face, Basis(o * 0.02, u * (0.42 if not door else 0.95), along * (0.85 if not door else 0.55)), glass, not on, false)
		if door:
			b.box(face - o * 0.02, Basis(o * 0.02, u * 0.95, along * 0.03), DARK)
	var r := along * -1.0  # quem olha da pista lê para este lado
	for q: Array in [[-3.9, 1.55, 3.0, 1.5, 0], [3.6, 1.6, 3.1, 1.55, 0], [0.0, 2.75, 6.6, 1.3, 1]]:
		_tag_flat(c + along * float(q[0]) + u * float(q[1]) - o * (wide + 0.07), r * float(q[2]) * 0.5, u * float(q[3]) * 0.5, _fat() if q[4] == 0 else _pixo())


## Plataforma vazia: borda amarela, bancos, máquinas ainda acesas e o nome da estação.
func _platform(mid: float, bay: float, x: float, deep: float) -> void:
	var high := 1.05
	_kit.ribbon(mid - bay, mid + bay, Vector2(x + 0.05, 0.0), Vector2(x + 0.05, high), CONCRETE * 0.75)
	_kit.ribbon(mid - bay, mid + bay, Vector2(x + 0.05, high), Vector2(x + 0.55, high), YELLOW * 0.85)
	_kit.ribbon(mid - bay, mid + bay, Vector2(x + 0.55, high), Vector2(deep, high), CONCRETE * 0.9)
	_bomb(mid - bay + 0.5, mid + bay - 0.5, deep - 0.08, high)
	for e: float in [-1.0, 1.0]:
		var s := mid + 6.2 * e
		_kit.box(s, deep - 0.9, high + 0.42, Vector3(0.55, 0.1, 2.6), TEAL * 0.6)
		_kit.box(s, deep - 0.9, high + 0.2, Vector3(0.12, 0.4, 2.2), DARK)
		for i in 2:
			var at := mid + (11.0 + i * 1.5) * e
			var color := ([PINK, TEAL, VIOLET, Color(1.0, 0.65, 0.25)][rng.randi() % 4] as Color)
			_kit.box(at, deep - 0.55, high + 1.05, Vector3(0.9, 2.1, 1.25), DARK * 1.3)
			_kit.box(at, deep - 1.02, high + 1.25, Vector3(0.06, 1.35, 1.0), color * 0.9, false)
			_kit.add_light(_kit.p(at, deep - 1.8, high + 1.2), color * 0.8, 7.0)
			_kit.halo(_kit.p(at, deep - 1.1, high + 1.2), 4.0, color * 0.25)
	_name(_kit.p(mid, deep - 0.2, 4.35), -track.outward(mid), 1.25)


func _name(at: Vector3, n: Vector3, scale: float) -> void:
	var right := Vector3.UP.cross(n).normalized()
	_kit._solid[_kit.chunk_at(at)].box(at - n * 0.08, Basis(right * 3.6 * scale, Vector3.UP * 0.5 * scale, n * 0.07), Color(0.1, 0.1, 0.14), true, false)
	var l := Label3D.new()
	l.text = "LINHA ZERO"
	l.font = ThemeDB.fallback_font
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = 0.0075 * scale
	l.modulate = Color(0.75, 1.0, 1.0)
	l.shaded = false
	l.double_sided = false
	l.transform = Transform3D(Basis(right, Vector3.UP, n), at + n * 0.03)
	add_child(l)
	_kit.halo(at + n * 0.3, 9.0 * scale, TEAL * 0.3, 3.2 * scale)
	_kit.add_light(at + n * 1.6, TEAL * 0.9, 9.0)


## Teto do corredor, no quarto que começa na boca `k`, com as costelas de aço.
func _build_ceiling(k: int) -> void:
	var quarter := track.length() * 0.25
	var m := field.mouth_s(k)
	var hw := track.half_width
	# Na boca o teto vai reto até a borda; no portão de fora também.
	_kit.ribbon(m - _edge, m + _edge, Vector2(-hw - 0.1, ROOF), Vector2(-hw + 1.3, ROOF), CONCRETE * 0.6, null, 0.0, 1.0, true, 3.0)
	_kit.ribbon(m - _hole, m + _hole, Vector2(hw - 1.3, ROOF), Vector2(hw + 0.1, ROOF), CONCRETE * 0.6, null, 0.0, 1.0, true, 3.0)
	_kit.ribbon(m, m + quarter, Vector2(-hw + 1.3, ROOF), Vector2(0.0, ROOF), CONCRETE * 0.6, null, 0.0, 1.0, true, 3.0)
	_kit.ribbon(m, m + quarter, Vector2(0.0, ROOF), Vector2(hw - 1.3, ROOF), CONCRETE * 0.6, null, 0.0, 1.0, true, 3.0)
	var s := m + _edge + 0.35
	while s < m + quarter - _edge:
		_kit.box(s, 0.0, ROOF - 0.08, Vector3(hw * 2.0 - 2.4, 0.3, 0.5), DARK * 1.4)
		s += RIB
	# Cabos soltos, pendurados de lado a lado.
	for i in 3:
		var at := m + _edge + rng.randf() * (quarter - _edge * 2.0)
		var last := _kit.p(at, -4.2, ROOF)
		for j in range(1, 7):
			var a := j / 6.0
			var next := _kit.p(at + 1.6 * a, lerpf(-4.2, 4.4, a), ROOF - 0.9 * sin(PI * a) - 0.05)
			_kit.solid(at).pipe(last, next, 0.035, DARK * 0.7, true, 4)
			last = next


## Anúncio holográfico quebrado, a um palmo do muro.
func _holo_ad(s: float, side: float, which: int) -> void:
	var n := -track.outward(s) * side
	var right := Vector3.UP.cross(n).normalized()
	var c := _kit.p(s, side * (track.half_width - 0.45), 2.75)
	var r := right * 1.35
	var u := Vector3.UP * 2.0
	_holo.quad(c - r - u, c + r - u, c + r + u, c - r + u, Color(0.55, 0.95, 1.0) if which % 2 == 0 else Color(1.0, 0.6, 0.95), false,
			Rect2(0.5 * (which % 2), 0.5 * ((which / 2) % 2), 0.5, 0.5), n)
	var b := _kit.solid(s)
	b.box(c - u * 1.06, Basis(right * 1.5, Vector3.UP * 0.06, n * 0.3), DARK * 1.6)
	b.box(c - u * 1.02, Basis(right * 1.4, Vector3.UP * 0.03, n * 0.08), COLD, false)
	_kit.halo(c + n * 0.2, 6.0, (TEAL if which % 2 == 0 else PINK) * 0.24, 6.0)
	_kit.add_light(c + n * 1.4, (TEAL if which % 2 == 0 else PINK) * 0.7, 7.0)


# --- Túneis, estação e portões --------------------------------------------------------------------

func _build_tunnel(k: int) -> void:
	var rim := track.radius - track.half_width
	var w := MetroField.way(k)
	var v := Vector3(-w.z, 0.0, w.x)
	var b := _kit._solid[_kit.chunk_at(w * 40.0)]
	var n := 16
	for i in n:
		var r0 := lerpf(MetroField.STATION, rim, float(i) / n)
		var r1 := lerpf(MetroField.STATION, rim, float(i + 1) / n)
		var h0 := field.half_at(r0)
		var h1 := field.half_at(r1)
		for e: float in [-1.0, 1.0]:
			for q: Array in [[0.0, 0.5, DARK], [0.5, 4.2, CONCRETE * (0.9 if i % 2 == 0 else 0.72)], [4.2, ROOF, CONCRETE * 0.6]]:
				b.quad(_t(k, r0, h0 * e, q[0]), _t(k, r1, h1 * e, q[0]), _t(k, r1, h1 * e, q[1]), _t(k, r0, h0 * e, q[1]), q[2], true, Rect2(0, 0, 1, 1), -v * e)
			if i % 2 == 1:
				var at := _t(k, r0, (h0 - 0.12) * e, 2.1)
				b.box(at, Basis(v * 0.16, Vector3.UP * 2.1, w * 0.25), CONCRETE * 0.85)
			# A linha que acende no aviso, na altura dos olhos.
			_alarm_lines[k % 2].quad(_t(k, r0, (h0 - 0.05) * e, 1.3), _t(k, r1, (h1 - 0.05) * e, 1.3), _t(k, r1, (h1 - 0.05) * e, 1.45), _t(k, r0, (h0 - 0.05) * e, 1.45), RED, false)
		b.quad(_t(k, r0, -h0, ROOF), _t(k, r1, -h1, ROOF), _t(k, r1, h1, ROOF), _t(k, r0, h0, ROOF), CONCRETE * 0.55, true, Rect2(0, 0, 1, 1), Vector3.DOWN)
		if i % 5 == 2:
			_tube(w * r0 + Vector3.UP * (ROOF - 0.16), w)
	# Pichação só onde a parede é reta.
	for e: float in [-1.0, 1.0]:
		var r := MetroField.STATION + 2.0
		while r < rim - MetroField.FLARE_RUN - 3.0:
			var fat := rng.randf() < 0.5
			var size := Vector2(4.6, 2.3) if fat else Vector2(5.6, 1.5)
			_tag_flat(w * (r + size.x * 0.5) + v * (field.half_at(20.0) - 0.08) * e + Vector3.UP * rng.randf_range(1.6, 2.6), w * size.x * 0.5 * -e, Vector3.UP * size.y * 0.5, _fat() if fat else _pixo())
			r += size.x + 0.6
	# O arco da boca, com o número do túnel.
	var mouth := field.half_at(rim)
	for e: float in [-1.0, 1.0]:
		b.box(_t(k, rim - 0.1, mouth * e, 2.1) + v * 0.15 * e, Basis(v * 0.35, Vector3.UP * 2.15, w * 0.35), YELLOW * 0.75)
		_alarm_lines[k % 2].quad(_t(k, rim + 0.3, (mouth - 0.24) * e, 0.3), _t(k, rim + 0.3, (mouth - 0.06) * e, 0.3), _t(k, rim + 0.3, (mouth - 0.06) * e, 4.1), _t(k, rim + 0.3, (mouth - 0.24) * e, 4.1), RED, false)
		_beacons[k % 2].append([_t(k, rim + 0.4, (mouth - 0.6) * e, 4.0), 9.0])
		b.box(_t(k, rim + 0.3, (mouth - 0.6) * e, 4.0), Basis.from_scale(Vector3.ONE * 0.16), RED * 0.5, false)


## O portão do trem no muro de fora: moldura, breu e a barreira de luz.
func _build_portal(k: int) -> void:
	var w := MetroField.way(k)
	var v := Vector3(-w.z, 0.0, w.x)
	var out := track.radius + track.half_width
	var half := MetroTrain.HALF + 0.7
	var b := _kit._solid[_kit.chunk_at(w * out)]
	for e: float in [-1.0, 1.0]:
		b.quad(w * (out - 0.2) + v * half * e, w * (out + 34.0) + v * half * e, w * (out + 34.0) + v * half * e + Vector3.UP * ROOF, w * (out - 0.2) + v * half * e + Vector3.UP * ROOF,
				DARK * 0.8, true, Rect2(0, 0, 1, 1), -v * e)
		b.box(w * (out - 0.15) + v * (half + 0.2) * e + Vector3.UP * 2.6, Basis(v * 0.3, Vector3.UP * 2.7, w * 0.35), YELLOW * 0.8)
		_alarm_lines[k % 2].quad(w * (out - 0.53) + v * (half + 0.1) * e + Vector3.UP * 0.2, w * (out - 0.53) + v * (half + 0.28) * e + Vector3.UP * 0.2,
				w * (out - 0.53) + v * (half + 0.28) * e + Vector3.UP * 5.0, w * (out - 0.53) + v * (half + 0.1) * e + Vector3.UP * 5.0, RED, false)
		_beacons[k % 2].append([w * (out - 0.7) + v * (half + 0.2) * e + Vector3.UP * 4.6, 10.0])
	b.quad(w * (out - 0.2) - v * half + Vector3.UP * ROOF, w * (out + 34.0) - v * half + Vector3.UP * ROOF, w * (out + 34.0) + v * half + Vector3.UP * ROOF,
			w * (out - 0.2) + v * half + Vector3.UP * ROOF, DARK * 0.7, true, Rect2(0, 0, 1, 1), Vector3.DOWN)
	b.quad(w * (out - 0.2) - v * half, w * (out + 34.0) - v * half, w * (out + 34.0) + v * half, w * (out - 0.2) + v * half, DARK * 0.6, true, Rect2(0, 0, 1, 1), Vector3.UP)
	b.quad(w * (out + 34.0) - v * half, w * (out + 34.0) + v * half, w * (out + 34.0) + v * half + Vector3.UP * ROOF, w * (out + 34.0) - v * half + Vector3.UP * ROOF, Color.BLACK, false)
	b.box(w * (out - 0.1) + Vector3.UP * (ROOF - 0.2), Basis(v * (half + 0.4), Vector3.UP * 0.3, w * 0.3), YELLOW * 0.8, true, false)
	_beacons[k % 2].append([w * (out - 3.0) + Vector3.UP * 2.4, 17.0])
	_gates[k % 2].quad(w * (out - 0.12) - v * half, w * (out - 0.12) + v * half, w * (out - 0.12) + v * half + Vector3.UP * 5.2, w * (out - 0.12) - v * half + Vector3.UP * 5.2, Color.WHITE, false)


func _build_station() -> void:
	var r := MetroField.STATION
	var gap := asin(MetroField.HALF / r)
	for k in 4:
		var a0 := PI * 0.25 + PI * 0.5 * k + gap
		var a1 := a0 + PI * 0.5 - gap * 2.0
		var b := _kit._solid[_kit.chunk_at(Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5)) * r)]
		var n := 8
		for i in n:
			var p0 := Vector3(cos(lerpf(a0, a1, float(i) / n)), 0, sin(lerpf(a0, a1, float(i) / n))) * r
			var p1 := Vector3(cos(lerpf(a0, a1, float(i + 1) / n)), 0, sin(lerpf(a0, a1, float(i + 1) / n))) * r
			var inward := -(p0 + p1).normalized()
			for q: Array in [[0.0, 0.6, DARK], [0.6, 4.6, PANEL * (0.95 if i % 2 == 0 else 0.7)], [4.6, HALL, CONCRETE * 0.7]]:
				b.quad(p0 + Vector3.UP * q[0], p1 + Vector3.UP * q[0], p1 + Vector3.UP * q[1], p0 + Vector3.UP * q[1], q[2], true, Rect2(0, 0, 1, 1), inward)
			b.box((p0 + p1) * 0.5 + inward * 0.1 + Vector3.UP * 4.7, Basis((p1 - p0) * 0.5, Vector3.UP * 0.07, inward * 0.07), VIOLET.lerp(Color.WHITE, 0.25), false)
		var mid := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		var right := Vector3.UP.cross(-mid)
		for e: float in [-1.0, 1.0]:
			var dir := mid.rotated(Vector3.UP, 0.33 * e)
			_tag_flat(dir * (r - 0.45) + Vector3.UP * 2.3, Vector3.UP.cross(-dir) * 2.4, Vector3.UP * 1.2, _fat())
		_name(mid * (r - 0.35) + Vector3.UP * 5.6, -mid, 1.0)
		_kit.add_light(mid * (r - 3.0) + Vector3.UP * 4.5, VIOLET * 0.9, 11.0)
		# Coluna com anel de neon e roletas mortas ao pé da parede.
		var at := MetroField.pillar(k)
		var foot := Vector3(at.x, 0, at.y)
		b.pipe(foot, foot + Vector3.UP * HALL, MetroField.PILLAR_R - 0.12, CONCRETE, true, 10)
		b.pipe(foot, foot + Vector3.UP * 0.7, MetroField.PILLAR_R, YELLOW * 0.7, true, 10)
		b.pipe(foot + Vector3.UP * 3.6, foot + Vector3.UP * 3.75, MetroField.PILLAR_R + 0.02, PINK.lerp(Color.WHITE, 0.2), false, 10)
		_kit.halo(foot + Vector3.UP * 3.7, 5.0, PINK * 0.28, 3.0)
		_kit.add_light(foot * 0.8 + Vector3.UP * 3.4, PINK * 0.7, 8.0)
		var look := foot.normalized()
		_tag_flat(foot - look * (MetroField.PILLAR_R - 0.02) + Vector3.UP * 1.9, Vector3.UP.cross(-look) * 0.55, Vector3.UP * 0.55, _icon())
		for i in 4:
			b.box(mid * (r - 1.0) + right * (i - 1.5) * 1.3 + Vector3.UP * 0.5, Basis(right * 0.12, Vector3.UP * 0.5, mid * 0.55), Color(0.4, 0.42, 0.46))
		# A testeira por cima de cada túnel.
		var w := MetroField.way(k)
		var v := Vector3(-w.z, 0.0, w.x)
		var lip := w * sqrt(r * r - MetroField.HALF * MetroField.HALF)
		b.quad(lip - v * MetroField.HALF + Vector3.UP * ROOF, lip + v * MetroField.HALF + Vector3.UP * ROOF, lip + v * MetroField.HALF + Vector3.UP * HALL, lip - v * MetroField.HALF + Vector3.UP * HALL,
				CONCRETE * 0.8, true, Rect2(0, 0, 1, 1), -w)
	# Teto em gomos e a coroa de luz no meio.
	var parts := 24
	for i in parts:
		var a := TAU * i / parts
		var z := TAU * (i + 1) / parts
		var d0 := Vector3(cos(a), 0, sin(a))
		var d1 := Vector3(cos(z), 0, sin(z))
		var b := _kit._solid[_kit.chunk_at((d0 + d1) * 5.0)]
		for q: Array in [[r + 0.1, 9.0, HALL, HALL + 0.4], [9.0, 0.0, HALL + 0.4, HALL + 0.5]]:
			b.quad(d0 * q[0] + Vector3.UP * q[2], d1 * q[0] + Vector3.UP * q[2], d1 * q[1] + Vector3.UP * q[3], d0 * q[1] + Vector3.UP * q[3], CONCRETE * (0.62 if i % 2 == 0 else 0.5), true, Rect2(0, 0, 1, 1), Vector3.DOWN)
		b.beam(d0 * 4.2 + Vector3.UP * 6.3, d1 * 4.2 + Vector3.UP * 6.3, 0.16, 0.16, Vector3.UP, (COLD if i % 7 != 3 else DARK).lerp(Color.WHITE, 0.3 if i % 7 != 3 else 0.0), i % 7 == 3)
	_kit.add_light(Vector3.UP * 5.6, COLD * 0.9, 17.0)
	_kit.halo(Vector3.UP * 6.2, 15.0, COLD * 0.2, 6.0)


# --- Chão ----------------------------------------------------------------------------------------

## Trilho velho no círculo, trilho novo nos túneis e as fitas que marcam por onde o trem passa.
func _build_rails() -> void:
	var length := track.length()
	var n := roundi(length / 1.6)
	for i in n:
		var s := length * i / n
		if rng.randf() < 0.42:
			continue
		_flat_patch(_kit.solid(s), _kit.p(s, 0.0, 0.012), track.outward(s) * 1.5, track.tangent(s) * 0.17, DARK * 0.75)
	for x: float in [-1.05, 1.05]:
		_kit.ribbon(0.0, length, Vector2(x - 0.06, 0.03), Vector2(x + 0.06, 0.03), RUST * 0.9, null, 0.0, 1.0, true, 3.0)
	for axis in 2:
		var w := MetroField.way(axis)
		var v := Vector3(-w.z, 0.0, w.x)
		var from := -92.0
		while from < 92.0:
			var b := _kit._solid[_kit.chunk_at(w * (from + 2.0) + v * 0.1)]
			for e: float in [-1.0, 1.0]:
				_flat_patch(b, w * (from + 2.0) + v * 1.2 * e + Vector3.UP * (0.04 + 0.006 * axis), v * 0.09, w * 2.0, Color(0.95, 1.0, 1.05))
				var in_station := absf(from + 2.0) < MetroField.STATION
				if absf(from + 2.0) < track.radius + track.half_width:
					var l := MetroTrain.HALF + (0.35 if not in_station else 0.5)
					_alarm_lines[axis].quad(w * from + v * (l - 0.09) * e + Vector3.UP * (0.045 + 0.006 * axis), w * (from + 4.0) + v * (l - 0.09) * e + Vector3.UP * (0.045 + 0.006 * axis),
							w * (from + 4.0) + v * (l + 0.09) * e + Vector3.UP * (0.045 + 0.006 * axis), w * from + v * (l + 0.09) * e + Vector3.UP * (0.045 + 0.006 * axis), RED, false)
			from += 4.0
	# Faixa zebrada onde o trilho cruza o corredor.
	for k in 4:
		var w := MetroField.way(k)
		var v := Vector3(-w.z, 0.0, w.x)
		var b := _kit._solid[_kit.chunk_at(w * track.radius)]
		for i in 20:
			var r := track.radius - track.half_width + 0.3 + i * 0.6
			for e: float in [-1.0, 1.0]:
				_flat_patch(b, w * r + v * (MetroTrain.HALF + 0.9) * e + Vector3.UP * 0.02, v * 0.38, w * 0.3, YELLOW * 0.8 if i % 2 == 0 else Color(0.06, 0.06, 0.07))


func _flat_patch(b: SceneryBatch, c: Vector3, h: Vector3, z: Vector3, color: Color) -> void:
	b.quad(c - h - z, c + h - z, c + h + z, c - h + z, color, true, Rect2(0, 0, 1, 1), Vector3.UP)


func _build_floor() -> void:
	_floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 120
	var length := track.length()
	var columns := 6
	for i in n:
		for j in columns:
			var x0 := lerpf(-6.1, 6.1, float(j) / columns)
			var x1 := lerpf(-6.1, 6.1, float(j + 1) / columns)
			var s0 := length * i / n
			var s1 := length * (i + 1) / n
			_floor_quad([_kit.p(s0, x0, 0), _kit.p(s1, x0, 0), _kit.p(s1, x1, 0), _kit.p(s0, x1, 0)], [Vector2(s0, x0), Vector2(s1, x0), Vector2(s1, x1), Vector2(s0, x1)])
	var rim := track.radius - track.half_width
	for k in 4:
		for i in 14:
			var r0 := lerpf(MetroField.STATION - 1.2, rim + 0.4, i / 14.0)
			var r1 := lerpf(MetroField.STATION - 1.2, rim + 0.4, (i + 1) / 14.0)
			var h0 := field.half_at(maxf(r0, MetroField.STATION))
			var h1 := field.half_at(minf(r1, rim))
			for j in 4:
				var a := lerpf(-1.0, 1.0, j / 4.0)
				var z := lerpf(-1.0, 1.0, (j + 1) / 4.0)
				_floor_quad([_t(k, r0, h0 * a, -0.004), _t(k, r1, h1 * a, -0.004), _t(k, r1, h1 * z, -0.004), _t(k, r0, h0 * z, -0.004)],
						[Vector2(r0, h0 * a * 0.6), Vector2(r1, h1 * a * 0.6), Vector2(r1, h1 * z * 0.6), Vector2(r0, h0 * z * 0.6)])
	for i in 24:
		var a := TAU * i / 24.0
		var z := TAU * (i + 1) / 24.0
		for q: Array in [[0.01, 6.0], [6.0, 12.0], [12.0, MetroField.STATION + 0.1]]:
			var pts := [Vector3(cos(a), 0, sin(a)) * q[0], Vector3(cos(z), 0, sin(z)) * q[0], Vector3(cos(z), 0, sin(z)) * q[1], Vector3(cos(a), 0, sin(a)) * q[1]]
			_floor_quad(pts, pts.map(func(p: Vector3) -> Vector2: return Vector2(p.x, -20.0 - p.z)))
	_add(_floor.commit(), SceneLook.road(Color(0.32, 0.36, 0.44), 0.5), "Floor")


func _floor_quad(p: Array, uv: Array) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		var l := _kit.light_at((p[i] as Vector3) + Vector3.UP * 0.1, Vector3.UP)
		_floor.set_color(Color(minf(0.13 + l.r * 0.34, 1.0), minf(0.13 + l.g * 0.34, 1.0), minf(0.165 + l.b * 0.34, 1.0)))
		_floor.set_uv(uv[i])
		_floor.set_normal(Vector3.UP)
		_floor.add_vertex(p[i])


# --- Montagem ------------------------------------------------------------------------------------

## Holograma que não segura mais a imagem: linhas de varredura, fatias que escorregam e apagões.
const HOLO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap;
varying vec3 at;
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float id = floor(COLOR.r * 7.0 + NODE_POSITION_WORLD.x + UV.x * 2.0) + floor(UV.y * 2.0) * 3.0;
	float t = floor(TIME * 9.0) + id * 13.0;
	float slice = floor(at.y * 7.0);
	float slip = (hash(slice + t) - 0.5) * step(0.86, hash(t * 0.7)) * 0.12;
	vec2 cell = floor(UV * 2.0) * 0.5;
	vec2 uv = clamp(UV + vec2(slip, 0.0), cell + 0.004, cell + 0.496);
	vec3 c = texture(picture, uv).rgb;
	float gray = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(gray), c, 0.55) * COLOR.rgb;
	float line = 0.72 + 0.28 * sin(at.y * 60.0 - TIME * 6.0);
	float dead = step(0.12, hash(floor(TIME * 1.3) + id)) * (0.75 + 0.25 * step(0.3, hash(t)));
	ALBEDO = (c * 1.1 + COLOR.rgb * 0.07) * line * dead;
}
"""
## Fita do trem: âmbar apagado; vermelho no aviso.
const LINE := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float alarm = 0.0;
void fragment() { ALBEDO = mix(vec3(0.3, 0.12, 0.05), vec3(1.0, 0.09, 0.1) * (0.6 + 0.6 * alarm), smoothstep(0.0, 0.3, alarm)); }
"""
## Barreira de luz do portão: listras que sobem; some quando o trem sai.
const GATE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float alarm = 0.0;
uniform float open = 0.0;
void fragment() {
	float band = fract((UV.x * 1.5 + UV.y) * 5.0 - TIME * (0.25 + alarm * 2.0));
	float stripe = smoothstep(0.0, 0.06, band) * (1.0 - smoothstep(0.5, 0.56, band));
	float scan = 0.8 + 0.2 * sin(UV.y * 160.0);
	vec3 c = mix(vec3(0.5, 0.26, 0.05), vec3(1.0, 0.08, 0.1), smoothstep(0.0, 0.3, alarm));
	ALBEDO = c * (0.06 + stripe * (0.3 + 0.5 * alarm)) * scan * (1.0 - open);
}
"""


func _commit_paint() -> void:
	var m := SceneLook.picture(GRAFFITI)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = -1
	_add(_paint.commit(func(p: Vector3, n: Vector3, c: Color) -> Color:
		var l := _kit.light_at(p + n * 0.1, n)
		return Color(minf(c.r * (0.62 + l.r * 1.3), 1.15), minf(c.g * (0.62 + l.g * 1.3), 1.15), minf(c.b * (0.68 + l.b * 1.3), 1.15))), m, "Graffiti")
	var h := _shader(HOLO)
	h.set_shader_parameter("picture", POSTERS)
	_add(_holo.commit(Callable()), h, "HoloAds")


func _commit_alarm() -> void:
	for axis in 2:
		_line_mats.append(_shader(LINE))
		_add(_alarm_lines[axis].commit(Callable()), _line_mats[axis], "AlarmLine%d" % axis)
		_gate_mats.append(_shader(GATE))
		_add(_gates[axis].commit(Callable()), _gate_mats[axis], "HaloGate%d" % axis)
		_halo_mats.append(_shader(StreetKit.HALO_SHADER))
		_halo_mats[axis].set_shader_parameter("power", 0.0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for h: Array in _beacons[axis]:
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				st.set_color(RED * 0.75)
				st.set_uv(c * 0.5 + Vector2(0.5, 0.5))
				st.set_uv2(c * float(h[1]) * 0.5)
				st.add_vertex(h[0])
		_add(st.commit(), _halo_mats[axis], "HaloAlarm%d" % axis).extra_cull_margin = 12.0
		for e: float in [1.0, -1.0]:
			var lamp := OmniLight3D.new()
			lamp.light_color = RED
			lamp.omni_range = 20.0
			lamp.position = MetroField.way(axis) * track.radius * e + Vector3.UP * 4.0
			lamp.visible = false
			add_child(lamp)
			_lamps.append(lamp)


func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(code)
	return m


func _add(mesh: ArrayMesh, material: Material, node_name: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
