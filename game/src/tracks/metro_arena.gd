extends Node3D
## O cenário da LINHA ZERO (ADR-164): um metrô futurista que foi abandonado e virou muro de pichação. Corredor
## riscado como um mapa de metrô (ADR-166), túneis por dentro, a estação, vagões mortos e plataformas vazias. Concreto sujo, luz
## fria falhando, anúncios holográficos quebrados. O que é do trem (trilho novo, fitas no chão, barreiras das
## bocas) tem material próprio por túnel, para acender em vermelho no aviso (`set_alarm`).

const GRAFFITI := preload("res://src/tracks/posters/metro_graffiti.png")
const POSTERS := preload("res://src/tracks/posters/torcido.png")
const LOOK := {"pale": 0.12, "lift": 0.05, "veil": Vector3(0.16, 0.12, 0.24), "grain": 0.5, "stains": 0.95, "gain": 1.1}
const CONCRETE := Color(0.46, 0.44, 0.46)
const DARK := Color(0.2, 0.19, 0.24)
const PANEL := Color(0.5, 0.54, 0.51)
const RUST := Color(0.45, 0.25, 0.16)
const YELLOW := Color(0.95, 0.72, 0.12)
const COLD := Color(0.62, 0.95, 1.0)
const SODIUM := Color(1.0, 0.52, 0.16)  ## luz de emergência; vermelho é só do trem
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
var _dying := SurfaceTool.new()  ## tubos e lâmpadas que falham (ADR-171)
var _floor := SurfaceTool.new()
var _alarm_lines: Array[SceneryBatch] = [SceneryBatch.new(), SceneryBatch.new()]
var _gates: Array[SceneryBatch] = [SceneryBatch.new(), SceneryBatch.new()]
var _line_mats: Array[ShaderMaterial] = []
var _gate_mats: Array[ShaderMaterial] = []
var _halo_mats: Array[ShaderMaterial] = []
var _beacons: Array[Array] = [[], []]
var _lamps: Array[OmniLight3D] = []
var _walls: Array[PackedVector2Array] = []  ## o contorno de cada bloco de rocha
var _wall_long := PackedFloat32Array()
var _portal_s: Array[float] = []  ## onde ficam os portões do trem, em ordem
var _bays := 0
const HOLE := MetroTrain.HALF + 0.7  ## m do meio do portão até onde o muro recomeça
const BLOCKS := 8  ## blocos de rocha, no máximo


func build(p_track: RingTrack) -> void:
	for step in build_steps(p_track):
		step.call()


func build_steps(p_track: RingTrack) -> Array[Callable]:
	track = p_track as MetroTrack
	field = track.field as MetroField
	rng.seed = 164
	_kit = StreetKit.new(track, 1640)
	_dying.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line: Array in MetroField.LINES:
		for node: int in line:
			_portal_s.append(field.mouth_s(node))
	_portal_s.sort()
	var steps: Array[Callable] = [_light_ring, _trace_walls]
	for k in field.links.size():
		steps.append(_build_tunnel.bind(k))
	for k in 4:
		steps.append_array([_build_outside.bind(k), _build_ceiling.bind(k), _build_portal.bind(k)])
	steps.append_array([_build_rooms, _build_station])
	for k in BLOCKS:
		steps.append(_build_wall.bind(k))
	for k in 2:
		steps.append(_build_ruin.bind(k))
	steps.append_array([_build_rails, _build_floor])
	steps.append_array(_kit.commit_steps(self, shade, LOOK, 1.0))
	steps.append_array([_commit_paint, _commit_alarm])
	return steps


# --- Ambiente ------------------------------------------------------------------------------------

static func make_environment(parent: Node) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.009, 0.016)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.75)
	env.ambient_light_energy = 0.52
	env.fog_enabled = true
	env.fog_light_color = Color(0.022, 0.022, 0.034)
	env.fog_density = 0.021
	env.fog_sky_affect = 0.0
	SceneLook.reflect_sky(env, Color(0.35, 0.45, 0.5), Color(0.28, 0.12, 0.3), Color(0.05, 0.04, 0.07))
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	for spec: Array in [["Tubes", Vector3(0.25, -1.0, 0.15), Color(0.75, 0.95, 1.0), 0.42], ["Neon", Vector3(-0.8, -0.25, -0.5), Color(1.0, 0.5, 0.6), 0.28]]:
		var sun := DirectionalLight3D.new()
		sun.name = spec[0]
		sun.basis = Basis.looking_at((spec[1] as Vector3).normalized(), Vector3.UP if absf((spec[1] as Vector3).normalized().y) < 0.95 else Vector3.RIGHT)
		sun.light_color = spec[2]
		sun.light_energy = spec[3]
		parent.add_child(sun)


const DIM := 0.21  ## quanto se vê onde nenhuma luz chega


func shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var l := _kit.light_at(p, n)
	var up := 0.05 * n.y
	return Color(minf(base.r * (DIM + up + l.r * 1.5), 1.0), minf(base.g * (DIM + up + l.g * 1.5), 1.0), minf(base.b * (DIM * 1.2 + up + l.b * 1.5), 1.0))


## O aviso da passagem `k`: fitas, barreiras e giroflexes do túnel dela. `level`: −1 livre, 0–1 aviso, 1 passando.
func set_alarm(k: int, level: float, line: int) -> void:
	for axis in 2:
		var on := k >= 0 and line == axis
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


## Tubo de luz no teto. Metade está morta, e alguns desses pendem de uma ponta só; dos vivos, um em cada três falha.
func _tube(c: Vector3, along: Vector3) -> void:
	var b := _kit._solid[_kit.chunk_at(c)]
	var side := along.cross(Vector3.UP)
	b.box(c + Vector3.UP * 0.1, Basis(side * 0.22, Vector3.UP * 0.08, along * 1.35), DARK, true, false)
	var roll := rng.randf()
	var color := COLD if roll < 0.34 else ([PINK, VIOLET, TEAL][rng.randi() % 3] as Color)
	if roll > 0.48:
		var hang := (along * 0.8 - Vector3.UP * 0.6).normalized() if roll > 0.84 else along
		b.box(c + (hang - along) * 1.25, Basis(side * 0.09, side.cross(hang) * 0.05, hang * 1.25), Color(0.16, 0.17, 0.2), true, false)
		return
	if roll < 0.12 or roll > 0.43:
		_flicker(c, along * 1.25, side * 0.09, color)
		_kit.add_light(c - Vector3.UP * 0.4, color * 0.4, 9.0)
		return
	b.box(c, Basis(side * 0.09, Vector3.UP * 0.05, along * 1.25), color.lerp(Color.WHITE, 0.45), false, false)
	_kit.add_light(c - Vector3.UP * 0.4, color * 0.8, 10.0)
	_kit.halo(c - Vector3.UP * 0.1, 4.6, color * 0.24, 2.2)


## Luz que falha: o vidro, virado para baixo, e o clarão em volta. O pisca é do shader, cada uma no seu tempo.
func _flicker(c: Vector3, along: Vector3, side: Vector3, color: Color) -> void:
	var seed_value := rng.randf()
	var tint := color.lerp(Color.WHITE, 0.45)
	tint.a = seed_value
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_dying.set_color(tint)
		_dying.set_uv(Vector2(0.5, 0.5))
		_dying.set_uv2(Vector2.ZERO)
		_dying.add_vertex(c - Vector3.UP * 0.06 + along * k.x + side * k.y)
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_dying.set_color(Color(color * 0.3, seed_value))
		_dying.set_uv(k * 0.5 + Vector2(0.5, 0.5))
		_dying.set_uv2(k * 2.6)
		_dying.add_vertex(c - Vector3.UP * 0.1)


func _light_ring() -> void:
	var n := roundi(track.length() / RIB)
	for i in n:
		var s := track.length() * (i + 0.5) / n
		var x := -2.6 if i % 2 == 0 else 2.6
		_tube(_kit.p(s, x, ROOF - 0.16), track.tangent(s))


# --- O corredor ------------------------------------------------------------------------------------

## Um ponto da parede `u` (m) da volta `w`: [ponto, direção, para onde é livre].
func _on_wall(w: int, u: float) -> Array:
	var line := _walls[w]
	var n := line.size()
	var k := fposmod(u, _wall_long[w]) / _wall_long[w] * n
	var i := int(k)
	var a := line[i % n]
	var b := line[(i + 1) % n]
	var t := (line[(i + 2) % n] - line[posmod(i - 1, n)]).normalized()
	var at := a.lerp(b, k - i)
	return [Vector3(at.x, 0.0, at.y), Vector3(t.x, 0.0, t.y), Vector3(t.y, 0.0, -t.x)]


func _trace_walls() -> void:
	var box := Rect2(field.nodes[0], Vector2.ZERO)
	for p in track.points:
		box = box.expand(p)
	_walls = RockOutline.trace(track, field, box.grow(2.0))
	for line in _walls:
		var total := 0.0
		for i in line.size():
			total += line[i].distance_to(line[(i + 1) % line.size()])
		_wall_long.append(total)


## A parede é reta entre `u0` e `u1`? Só aí cabem uma pichação ou uma placa.
func _is_flat(w: int, u0: float, u1: float) -> bool:
	var a: Vector3 = _on_wall(w, u0)[0]
	var b: Vector3 = _on_wall(w, u1)[0]
	for k: float in [0.25, 0.5, 0.75]:
		var at: Vector3 = _on_wall(w, lerpf(u0, u1, k))[0]
		if at.distance_to(a.lerp(b, k)) > 0.09:
			return false
	return a.distance_to(b) > (u1 - u0) * 0.98


## Uma volta inteira de parede de rocha: painéis, costelas, canos, pichação.
func _build_wall(w: int) -> void:
	if w >= _walls.size():
		return
	var line := _walls[w]
	var n := line.size()
	var stripe := TEAL * 0.26 if w % 2 == 0 else PINK * 0.26
	for i in n:
		var a := Vector3(line[i].x, 0.0, line[i].y)
		var b := Vector3(line[(i + 1) % n].x, 0.0, line[(i + 1) % n].y)
		var out := Vector3((b - a).z, 0.0, -(b - a).x).normalized()
		var at := (a + b) * 0.5
		var batch := _kit._solid[_kit.chunk_at(at)]
		var hall := field.nodes[0].distance_to(Vector2(at.x, at.z)) < MetroField.STATION + 0.35
		var top := HALL if hall else ROOF + 0.12
		for q: Array in [[0.0, 0.5, DARK], [0.5, 4.2, CONCRETE * (0.95 if (i / 3) % 2 == 0 else 0.8)], [4.2, top, CONCRETE * 0.62]]:
			batch.quad(a + Vector3.UP * q[0], b + Vector3.UP * q[0], b + Vector3.UP * q[1], a + Vector3.UP * q[1], q[2], true, Rect2(0, 0, 1, 1), out)
		batch.quad(a + out * 0.05 + Vector3.UP * 0.5, b + out * 0.05 + Vector3.UP * 0.5, b + out * 0.05 + Vector3.UP * 0.62, a + out * 0.05 + Vector3.UP * 0.62, stripe, false, Rect2(0, 0, 1, 1), out)
		if hall:
			batch.box(at + out * 0.08 + Vector3.UP * 4.7, Basis((b - a) * 0.52, Vector3.UP * 0.07, out * 0.07), VIOLET.lerp(Color.WHITE, 0.25), false)
	var long := _wall_long[w]
	var u := 0.0
	while u < long - 2.0:
		if _is_flat(w, u, u + 2.4):
			if rng.randf() > 0.36:  # algumas placas foram arrancadas
				var f := _on_wall(w, u + 1.2)
				var tone := RUST * rng.randf_range(0.6, 1.0) if rng.randf() < 0.3 else PANEL * rng.randf_range(0.45, 0.95)
				_kit._solid[_kit.chunk_at(f[0])].box((f[0] as Vector3) + Vector3.UP * 2.15, Basis((f[1] as Vector3) * 1.15, Vector3.UP * 1.35, (f[2] as Vector3) * 0.06), tone)
			if int(u / 2.4) % 3 == 0:
				var f := _on_wall(w, u)
				_kit._solid[_kit.chunk_at(f[0])].box((f[0] as Vector3) + (f[2] as Vector3) * 0.1 + Vector3.UP * 2.1, Basis((f[1] as Vector3) * 0.27, Vector3.UP * 2.1, (f[2] as Vector3) * 0.16), CONCRETE * 0.85)
		u += 2.4
	u = 1.0
	while u < long - 7.0:
		var fat := rng.randf() < 0.42
		var size := Vector2(rng.randf_range(4.0, 5.4), 0.0) if fat else Vector2(rng.randf_range(4.5, 6.6), rng.randf_range(1.2, 1.7))
		if fat:
			size.y = size.x * 0.5
		if rng.randf() < 0.16 or not _is_flat(w, u, u + size.x):
			u += 1.4
			continue
		var f := _on_wall(w, u + size.x * 0.5)
		var nrm: Vector3 = f[2]
		_tag_flat((f[0] as Vector3) + nrm * 0.19 + Vector3.UP * (size.y * 0.5 + (rng.randf_range(0.35, 1.0) if fat else rng.randf_range(1.2, 2.9))),
				Vector3.UP.cross(nrm) * size.x * 0.5, Vector3.UP * size.y * 0.5, _fat() if fat else _pixo())
		u += size.x * 0.95
	# Canos no canto do teto.
	for q: Array in [[5.15, 0.13, RUST], [4.85, 0.09, CONCRETE * 0.7], [4.62, 0.06, TEAL * 0.35]]:
		var step := 4
		for i in range(0, n, step):
			var j := mini(i + step, n)
			var a := line[i]
			var b := line[j % n]
			var out := Vector2((b - a).y, -(b - a).x).normalized() * 0.24
			_kit._solid[_kit.chunk_at(Vector3(a.x, 0.0, a.y))].pipe(Vector3(a.x + out.x, q[0], a.y + out.y), Vector3(b.x + out.x, q[0], b.y + out.y), q[1], q[2], true, 4)
	for k in 1 + int(long / 90.0):
		for attempt in 12:
			var at := rng.randf() * long
			if _is_flat(w, at - 2.0, at + 2.0):
				var f := _on_wall(w, at)
				_holo_ad(f[0], f[2], w + k)
				break


## Muro de fora: painéis e a chanfra que encosta no teto.
func _face(s0: float, s1: float, x: float, side: float) -> void:
	if s1 - s0 < 0.5:
		return
	_kit.ribbon(s0, s1, Vector2(x, 0.0), Vector2(x, 0.5), DARK, null, 0.0, 1.0, true, 2.0)
	_kit.ribbon(s0, s1, Vector2(x, 0.5), Vector2(x, 4.1), CONCRETE, null, 0.0, 1.0, true, 2.0)
	_kit.ribbon(s0, s1, Vector2(x, 4.1), Vector2(x + 1.3 * side, ROOF), CONCRETE * 0.8, null, 0.0, 1.0, true, 2.0)
	_kit.ribbon(s0, s1, Vector2(x + 0.06 * side, 0.5), Vector2(x + 0.06 * side, 0.62), TEAL * 0.26 if rng.randf() < 0.5 else PINK * 0.26, null, 0.0, 1.0, false, 2.0)
	var n := maxi(1, roundi((s1 - s0) / 2.4))
	for i in n:
		if rng.randf() < 0.36:
			continue  # placa arrancada
		var s := lerpf(s0, s1, (i + 0.5) / n)
		var tone := PANEL * rng.randf_range(0.45, 0.95)
		if rng.randf() < 0.3:
			tone = RUST * rng.randf_range(0.6, 1.0)
		_kit.box(s, x + 0.01 * side, 2.15, Vector3(0.1, 2.7, (s1 - s0) / n * clampf(1.0 + track.bend_at(s) * x, 0.5, 1.0) - 0.1), tone)
	var s := s0 + 0.35
	while s < s1:
		_kit.box(s, x + 0.12 * side, 2.1, Vector3(0.32, 4.2, 0.55), CONCRETE * 0.85)
		s += RIB


## Lado de fora, de um portão do trem ao seguinte: nas retas, vagões mortos ou plataformas vazias.
func _build_outside(k: int) -> void:
	var length := track.length()
	var s0 := _portal_s[k] + HOLE
	var s1 := (_portal_s[k + 1] if k < 3 else _portal_s[0] + length) - HOLE
	var x := track.half_width + 0.02
	var bays: Array[Vector2] = []
	for r in track.straights:
		for turn: float in [0.0, length]:
			var a := maxf(r.x + turn, s0) + 1.6
			var b := minf(r.y + turn, s1) - 1.6
			if b - a > 13.0:
				bays.append(Vector2(a, minf(b, a + 34.0)))
	var at := s0
	for bay in bays:
		_face(at, bay.x, x, -1.0)
		_bomb(at + 0.8, bay.x - 0.4, x - 0.2)
		_bay((bay.x + bay.y) * 0.5, (bay.y - bay.x) * 0.5, x)
		at = bay.y
	_face(at, s1, x, -1.0)
	_bomb(at + 0.8, s1 - 0.8, x - 0.2)


func _bay(mid: float, bay: float, x: float) -> void:
	_bays += 1
	# O vão: colunas na frente, guarda amarela, teto e parede do fundo.
	var deep := 11.4
	_kit.ribbon(mid - bay, mid + bay, Vector2(deep, 0.0), Vector2(deep, ROOF), CONCRETE * 0.7)
	_kit.ribbon(mid - bay, mid + bay, Vector2(x - 1.3, ROOF), Vector2(deep, ROOF), CONCRETE * 0.55)
	for e: float in [-1.0, 1.0]:
		var s := mid + bay * e
		_kit.box(s, (x + deep) * 0.5, ROOF * 0.5, Vector3(deep - x, ROOF, 0.3), CONCRETE * 0.8)
	for i in 5 if bay > 11.0 else 3:
		var c := lerpf(mid - bay, mid + bay, i / (4.0 if bay > 11.0 else 2.0))
		_kit.box(c, x + 0.28, ROOF * 0.5, Vector3(0.5, ROOF, 0.7), CONCRETE)
		_tag(c, x, 0.9, 0.6, 0.6, _icon())
	if _bays % 2 == 0:
		_kit.rail(mid - bay, mid + bay, x + 0.2, 0.95, 0.06, YELLOW * 0.8)
		_kit.rail(mid - bay, mid + bay, x + 0.2, 0.5, 0.05, YELLOW * 0.7)
		_kit.ribbon(mid - bay, mid + bay, Vector2(x, 0.0), Vector2(deep, 0.0), DARK * 0.8)
		var cars: Array = [-1.0, 1.0] if bay > 16.0 else [0.0]
		for e: float in cars:
			_wagon(mid + 8.2 * e, x + 2.35, 1.0 if e >= 0.0 else -1.0, minf(7.6, bay - 0.7))
	else:
		_platform(mid, bay, x, deep)


## Vagão parado há anos: branco encardido, vidro quebrado, pichado de ponta a ponta.
func _wagon(s: float, x: float, seed_side: float, long: float) -> void:
	var out := track.outward(s)
	var along := track.tangent(s)
	var c := _kit.p(s, x, 0.0)
	var b := _kit.solid(s)
	var wide := 1.45
	var tilt := Basis(along, 0.03 * seed_side)
	var o := tilt * out
	var u := tilt * Vector3.UP
	var body := Color(0.5, 0.47, 0.42)
	b.box(c + u * 0.55, Basis(o * wide * 0.9, u * 0.25, along * long), DARK)
	b.box(c + u * 1.9, Basis(o * wide, u * 1.15, along * long), body)
	b.box(c + u * 3.2, Basis(o * wide * 0.86, u * 0.17, along * (long - 0.1)), body * 0.7)
	b.box(c + u * 1.02 - o * (wide + 0.01), Basis(o * 0.015, u * 0.1, along * long), Color(0.2, 0.3, 0.55))
	var lit := rng.randf() < 0.35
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
		_tag_flat(c + along * float(q[0]) * long / 7.6 + u * float(q[1]) - o * (wide + 0.07), r * float(q[2]) * 0.5, u * float(q[3]) * 0.5, _fat() if q[4] == 0 else _pixo())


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
			if absf(at - mid) > bay - 0.8:
				continue
			var color := ([PINK, TEAL, VIOLET, Color(1.0, 0.65, 0.25)][rng.randi() % 4] as Color)
			_kit.box(at, deep - 0.55, high + 1.05, Vector3(0.9, 2.1, 1.25), DARK * 1.3)
			if rng.randf() < 0.5:  # máquina morta
				_kit.box(at, deep - 1.02, high + 1.25, Vector3(0.06, 1.35, 1.0), DARK * 0.6)
				continue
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
	l.modulate = Color(0.4, 0.6, 0.6)
	l.shaded = false
	l.double_sided = false
	l.transform = Transform3D(Basis(right, Vector3.UP, n), at + n * 0.03)
	add_child(l)
	_kit.halo(at + n * 0.3, 9.0 * scale, TEAL * 0.16, 3.2 * scale)
	_kit.add_light(at + n * 1.6, TEAL * 0.5, 8.0)


## Teto do corredor, um quarto da volta por vez, com as vigas de aço.
func _build_ceiling(k: int) -> void:
	var quarter := track.length() * 0.25
	var m := quarter * k
	var hw := track.half_width
	for s in _portal_s:
		if s >= m and s < m + quarter:
			_kit.ribbon(s - HOLE, s + HOLE, Vector2(hw - 1.3, ROOF), Vector2(hw + 0.1, ROOF), CONCRETE * 0.6, null, 0.0, 1.0, true, 2.0)
	_kit.ribbon(m, m + quarter, Vector2(-hw - 0.3, ROOF), Vector2(0.0, ROOF), CONCRETE * 0.6, null, 0.0, 1.0, true, 2.0)
	_kit.ribbon(m, m + quarter, Vector2(0.0, ROOF), Vector2(hw - 1.3, ROOF), CONCRETE * 0.6, null, 0.0, 1.0, true, 2.0)
	var s := m + 0.35
	while s < m + quarter:
		_kit.box(s, -0.6, ROOF - 0.08, Vector3(hw * 2.0 - 1.2, 0.3, 0.5), DARK * 1.4)
		s += RIB
	# Cabos soltos, pendurados de lado a lado.
	for i in 7:
		var at := m + rng.randf() * quarter
		var last := _kit.p(at, -4.2, ROOF)
		for j in range(1, 7):
			var a := j / 6.0
			var next := _kit.p(at + 1.6 * a, lerpf(-4.2, 4.4, a), ROOF - 0.9 * sin(PI * a) - 0.05)
			_kit.solid(at).pipe(last, next, 0.035, DARK * 0.7, true, 4)
			last = next


## O que caiu e ninguém recolheu, meia volta por vez: buracos no teto com a ferragem à mostra, infiltração
## escorrendo, entulho no pé do muro e luz de emergência. Tudo fora do caminho das motos.
func _build_ruin(k: int) -> void:
	var half := track.length() * 0.5
	var m := half * k
	for i in 12:
		var s := m + rng.randf() * half
		var x := rng.randf_range(-3.6, 3.6)
		var wide := rng.randf_range(0.8, 1.7)
		var b := _kit.solid(s)
		var c := _kit.p(s, x, ROOF - 0.02)
		var along := track.tangent(s)
		var side := track.outward(s)
		var ring: Array[Vector3] = []
		for j in 9:
			var a := TAU * j / 9.0
			ring.append(c + (along * cos(a) * 1.5 + side * sin(a)) * wide * rng.randf_range(0.65, 1.1))
		for j in 9:
			b.quad(c, ring[j], ring[(j + 1) % 9], c, Color(0.03, 0.03, 0.035), false, Rect2(0, 0, 1, 1), Vector3.DOWN)
		for j in 4:  # vergalhões
			var o := along * rng.randf_range(-1.2, 1.2) * wide + side * rng.randf_range(-0.8, 0.8) * wide
			b.pipe(c + o, c + o + side * rng.randf_range(-0.4, 0.4) + along * rng.randf_range(-0.4, 0.4) - Vector3.UP * rng.randf_range(0.3, 0.9), 0.025, RUST * 0.8, true, 4)
	for i in 28:
		var s := m + rng.randf() * half
		if _portal_s.any(func(q: float) -> bool: return absf(wrapf(s - q, -half, half)) < HOLE + 1.0):
			continue
		var outer := rng.randf() < 0.55
		if not outer and field.guarded(s) == false:
			continue
		var x := 5.78 if outer else -5.78
		for j in rng.randi_range(3, 6):  # entulho: baixo, encostado no muro
			var size := rng.randf_range(0.1, 0.26)
			var at := _kit.p(s + rng.randf_range(-1.1, 1.1), x + rng.randf_range(-0.14, 0.14), size * 0.3)
			_kit.solid(s).box(at, Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))) * Basis.from_scale(Vector3(size, size * 0.55, size * 0.8)),
					(CONCRETE if rng.randf() < 0.7 else RUST) * rng.randf_range(0.6, 1.0))
		if i % 2 == 0:
			var lamp := _kit.p(s, x + 0.12 * signf(x), 3.3)
			_kit.solid(s).box(lamp, Basis.from_scale(Vector3(0.12, 0.12, 0.12)), SODIUM, false)
			_kit.add_light(lamp + track.outward(s) * -signf(x) * 0.8, SODIUM * 0.75, 8.0)
			_kit.halo(lamp, 2.4, SODIUM * 0.22)


## Anúncio holográfico quebrado, a um palmo do muro. `n`: para onde ele olha.
func _holo_ad(wall: Vector3, n: Vector3, which: int) -> void:
	var right := Vector3.UP.cross(n).normalized()
	var c := wall + n * 0.45 + Vector3.UP * 2.75
	var r := right * 1.35
	var u := Vector3.UP * 2.0
	_holo.quad(c - r - u, c + r - u, c + r + u, c - r + u, Color(0.55, 0.95, 1.0) if which % 2 == 0 else Color(1.0, 0.6, 0.95), false,
			Rect2(0.5 * (which % 2), 0.5 * ((which / 2) % 2), 0.5, 0.5), n)
	var b := _kit._solid[_kit.chunk_at(wall)]
	b.box(c - u * 1.06, Basis(right * 1.5, Vector3.UP * 0.06, n * 0.3), DARK * 1.6)
	b.box(c - u * 1.02, Basis(right * 1.4, Vector3.UP * 0.03, n * 0.08), COLD, false)
	_kit.halo(c + n * 0.2, 6.0, (TEAL if which % 2 == 0 else PINK) * 0.24, 6.0)
	_kit.add_light(c + n * 1.4, (TEAL if which % 2 == 0 else PINK) * 0.7, 7.0)


# --- Túneis, estação e portões --------------------------------------------------------------------

## Linha do trem que passa pelo corredor `i`; −1 = nenhuma.
static func _line_of(i: int) -> int:
	for axis in 2:
		if (MetroField.LINE_LINKS[axis] as Array).has(i):
			return axis
	return -1


## Teto, luzes e a linha que acende no aviso; as paredes saem do contorno da rocha.
func _build_tunnel(i: int) -> void:
	var l := field.links[i]
	var a := field.at3(l.x)
	var w := (field.at3(l.y) - a).normalized()
	var v := Vector3(-w.z, 0.0, w.x)
	var long := a.distance_to(field.at3(l.y))
	var r0 := maxf(0.0, field.rooms[l.x] - (0.4 if l.x == 0 else 2.2))
	var r1 := long - maxf(0.0, field.rooms[l.y] - (0.4 if l.y == 0 else 2.2))
	var axis := _line_of(i)
	var n := maxi(2, roundi((r1 - r0) / 2.2))
	for k in n:
		var u0 := lerpf(r0, r1, float(k) / n)
		var u1 := lerpf(r0, r1, float(k + 1) / n)
		var p0 := a + w * u0
		var p1 := a + w * u1
		var h0 := field.half_at(i, u0)
		var h1 := field.half_at(i, u1)
		var b := _kit._solid[_kit.chunk_at(p0)]
		var o0 := v * (h0 + 0.5) + Vector3.UP * ROOF
		var o1 := v * (h1 + 0.5)
		b.quad(p0 - v * (h0 + 0.5) + Vector3.UP * ROOF, p1 - o1 + Vector3.UP * ROOF, p1 + o1 + Vector3.UP * ROOF, p0 + o0, CONCRETE * 0.55, true, Rect2(0, 0, 1, 1), Vector3.DOWN)
		if axis >= 0:
			for e: float in [-1.0, 1.0]:
				_alarm_lines[axis].quad(p0 + v * (h0 - 0.24) * e + Vector3.UP * 1.3, p1 + v * (h1 - 0.24) * e + Vector3.UP * 1.3,
						p1 + v * (h1 - 0.24) * e + Vector3.UP * 1.45, p0 + v * (h0 - 0.24) * e + Vector3.UP * 1.45, RED, false)
		if k % 4 == 1:
			_tube((p0 + p1) * 0.5 + Vector3.UP * (ROOF - 0.16), w)
	for e: Array in [[l.x, -1.0], [l.y, 1.0]]:
		if field.rooms[e[0]] <= 0.0:
			_build_mouth(e[0], w * float(e[1]), axis)


## O arco da boca. Só nas do trem há giroflex.
func _build_mouth(node: int, w: Vector3, axis: int) -> void:
	var at := field.at3(node)
	var v := Vector3(-w.z, 0.0, w.x)
	var mouth := field.half + field.flare
	var b := _kit._solid[_kit.chunk_at(at)]
	var color := YELLOW * 0.75 if axis >= 0 else TEAL * 0.5
	for e: float in [-1.0, 1.0]:
		b.box(at + v * (mouth + 0.2) * e + w * -0.2 + Vector3.UP * 2.1, Basis(v * 0.35, Vector3.UP * 2.15, w * 0.35), color)
		if axis < 0:
			_kit.halo(at + v * (mouth - 0.2) * e + w * 0.3 + Vector3.UP * 3.6, 4.0, TEAL * 0.3)
			continue
		_alarm_lines[axis].quad(at + w * 0.2 + v * (mouth - 0.12) * e + Vector3.UP * 0.3, at + w * 0.2 + v * (mouth + 0.06) * e + Vector3.UP * 0.3,
				at + w * 0.2 + v * (mouth + 0.06) * e + Vector3.UP * 4.1, at + w * 0.2 + v * (mouth - 0.12) * e + Vector3.UP * 4.1, RED, false)
		_beacons[axis].append([at + w * 0.4 + v * (mouth - 0.3) * e + Vector3.UP * 4.4, 9.0])
		b.box(at + w * 0.2 + v * (mouth - 0.3) * e + Vector3.UP * 4.4, Basis.from_scale(Vector3.ONE * 0.16), RED * 0.5, false)


## O portão do trem no muro de fora: moldura, breu e a barreira de luz.
func _build_portal(k: int) -> void:
	var axis := k / 2
	var node: int = MetroField.LINES[axis][k % 2]
	var w := MetroTrain.course(MetroField.LINES[axis][1 - k % 2], node)[1] as Vector3
	var v := Vector3(-w.z, 0.0, w.x)
	var o := field.at3(node) + w * track.half_width * 2.0  # o muro de fora
	var half := MetroTrain.HALF + 0.7
	var b := _kit._solid[_kit.chunk_at(o)]
	for e: float in [-1.0, 1.0]:
		b.quad(o - w * 0.2 + v * half * e, o + w * 34.0 + v * half * e, o + w * 34.0 + v * half * e + Vector3.UP * ROOF, o - w * 0.2 + v * half * e + Vector3.UP * ROOF,
				DARK * 0.8, true, Rect2(0, 0, 1, 1), -v * e)
		b.box(o - w * 0.15 + v * (half + 0.2) * e + Vector3.UP * 2.6, Basis(v * 0.3, Vector3.UP * 2.7, w * 0.35), YELLOW * 0.8)
		_alarm_lines[axis].quad(o - w * 0.53 + v * (half + 0.1) * e + Vector3.UP * 0.2, o - w * 0.53 + v * (half + 0.28) * e + Vector3.UP * 0.2,
				o - w * 0.53 + v * (half + 0.28) * e + Vector3.UP * 5.0, o - w * 0.53 + v * (half + 0.1) * e + Vector3.UP * 5.0, RED, false)
		_beacons[axis].append([o - w * 0.7 + v * (half + 0.2) * e + Vector3.UP * 4.6, 10.0])
	b.quad(o - w * 0.2 - v * half + Vector3.UP * ROOF, o + w * 34.0 - v * half + Vector3.UP * ROOF, o + w * 34.0 + v * half + Vector3.UP * ROOF,
			o - w * 0.2 + v * half + Vector3.UP * ROOF, DARK * 0.7, true, Rect2(0, 0, 1, 1), Vector3.DOWN)
	b.quad(o - w * 0.2 - v * half, o + w * 34.0 - v * half, o + w * 34.0 + v * half, o - w * 0.2 + v * half, DARK * 0.6, true, Rect2(0, 0, 1, 1), Vector3.UP)
	b.quad(o + w * 34.0 - v * half, o + w * 34.0 + v * half, o + w * 34.0 + v * half + Vector3.UP * ROOF, o + w * 34.0 - v * half + Vector3.UP * ROOF, Color.BLACK, false)
	b.box(o - w * 0.1 + Vector3.UP * (ROOF - 0.2), Basis(v * (half + 0.4), Vector3.UP * 0.3, w * 0.3), YELLOW * 0.8, true, false)
	_beacons[axis].append([o - w * 3.0 + Vector3.UP * 2.4, 17.0])
	_gates[axis].quad(o - w * 0.12 - v * half, o - w * 0.12 + v * half, o - w * 0.12 + v * half + Vector3.UP * 5.2, o - w * 0.12 - v * half + Vector3.UP * 5.2, Color.WHITE, false)
	# Faixa zebrada onde o trilho cruza o corredor.
	for i in 20:
		for e: float in [-1.0, 1.0]:
			_flat_patch(b, o - w * (0.3 + i * 0.6) + v * (MetroTrain.HALF + 0.9) * e + Vector3.UP * 0.02, v * 0.38, w * 0.3, YELLOW * 0.8 if i % 2 == 0 else Color(0.06, 0.06, 0.07))


func _build_station() -> void:
	var c := field.at3(0)
	var r := MetroField.STATION
	for k in 4:
		var mid := Vector3(cos(PI * 0.25 + PI * 0.5 * k), 0.0, sin(PI * 0.25 + PI * 0.5 * k))
		var b := _kit._solid[_kit.chunk_at(c + mid * r)]
		var right := Vector3.UP.cross(-mid)
		_name(c + mid * (r - 0.35) + Vector3.UP * 5.7, -mid, 0.9)
		_kit.add_light(c + mid * (r - 3.0) + Vector3.UP * 4.5, VIOLET * 0.5, 10.0)
		# Coluna com anel de neon e roletas mortas ao pé da parede.
		var foot := Vector3(field.pillars[k].x, 0.0, field.pillars[k].y)
		b.pipe(foot, foot + Vector3.UP * HALL, MetroField.PILLAR_R - 0.12, CONCRETE, true, 10)
		b.pipe(foot, foot + Vector3.UP * 0.7, MetroField.PILLAR_R, YELLOW * 0.7, true, 10)
		b.pipe(foot + Vector3.UP * 3.6, foot + Vector3.UP * 3.75, MetroField.PILLAR_R + 0.02, PINK.lerp(Color.WHITE, 0.2), false, 10)
		_kit.halo(foot + Vector3.UP * 3.7, 5.0, PINK * 0.28, 3.0)
		_kit.add_light(foot - mid * 2.0 + Vector3.UP * 3.4, PINK * 0.45, 7.0)
		_tag_flat(foot - mid * (MetroField.PILLAR_R - 0.02) + Vector3.UP * 1.9, Vector3.UP.cross(-mid) * 0.55, Vector3.UP * 0.55, _icon())
		for i in 4:
			b.box(c + mid * (r - 1.0) + right * (i - 1.5) * 1.3 + Vector3.UP * 0.5, Basis(right * 0.12, Vector3.UP * 0.5, mid * 0.55), Color(0.4, 0.42, 0.46))
		# A testeira por cima de cada túnel.
		var w := mid.rotated(Vector3.UP, PI * 0.25)
		var v := Vector3(-w.z, 0.0, w.x)
		var h := MetroField.HALF + 1.3
		var lip := c + w * sqrt(r * r - h * h)
		b.quad(lip - v * h + Vector3.UP * ROOF, lip + v * h + Vector3.UP * ROOF, lip + v * h + Vector3.UP * HALL, lip - v * h + Vector3.UP * HALL,
				CONCRETE * 0.8, true, Rect2(0, 0, 1, 1), -w)
	# Teto em gomos e a coroa de luz no meio.
	var parts := 24
	for i in parts:
		var d0 := Vector3(cos(TAU * i / parts), 0, sin(TAU * i / parts))
		var d1 := Vector3(cos(TAU * (i + 1) / parts), 0, sin(TAU * (i + 1) / parts))
		var b := _kit._solid[_kit.chunk_at(c + (d0 + d1) * 5.0)]
		for q: Array in [[r + 0.4, 8.0, HALL, HALL + 0.4], [8.0, 0.0, HALL + 0.4, HALL + 0.5]]:
			b.quad(c + d0 * q[0] + Vector3.UP * q[2], c + d1 * q[0] + Vector3.UP * q[2], c + d1 * q[1] + Vector3.UP * q[3], c + d0 * q[1] + Vector3.UP * q[3], CONCRETE * (0.62 if i % 2 == 0 else 0.5), true, Rect2(0, 0, 1, 1), Vector3.DOWN)
		b.beam(c + d0 * 4.2 + Vector3.UP * 6.3, c + d1 * 4.2 + Vector3.UP * 6.3, 0.16, 0.16, Vector3.UP, COLD.lerp(Color.WHITE, 0.3) if i % 5 < 2 else DARK, i % 5 >= 2)
	_kit.add_light(c + Vector3.UP * 5.6, COLD * 0.55, 15.0)
	_kit.halo(c + Vector3.UP * 6.2, 15.0, COLD * 0.1, 6.0)


## O cruzamento, a sala de máquinas e o cotovelo: cada um com a sua cor, para se saber onde se está.
func _build_rooms() -> void:
	for spec: Array in [[1, TEAL], [2, Color(1.0, 0.5, 0.15)], [3, PINK]]:
		var c := field.at3(spec[0])
		var r := field.rooms[spec[0]] + 0.9
		var color: Color = spec[1]
		var b := _kit._solid[_kit.chunk_at(c)]
		for i in 16:
			var d0 := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
			var d1 := Vector3(cos(TAU * (i + 1) / 16.0), 0, sin(TAU * (i + 1) / 16.0))
			b.quad(c + d0 * r + Vector3.UP * (ROOF + 0.06), c + d1 * r + Vector3.UP * (ROOF + 0.06), c + d1 * 0.05 + Vector3.UP * (ROOF + 0.06), c + d0 * 0.05 + Vector3.UP * (ROOF + 0.06),
					CONCRETE * (0.58 if i % 2 == 0 else 0.46), true, Rect2(0, 0, 1, 1), Vector3.DOWN)
			b.beam(c + d0 * r * 0.5 + Vector3.UP * (ROOF - 0.12), c + d1 * r * 0.5 + Vector3.UP * (ROOF - 0.12), 0.14, 0.14, Vector3.UP, color.lerp(Color.WHITE, 0.35) if i % 4 < 2 else DARK, i % 4 >= 2)
		_kit.add_light(c + Vector3.UP * 4.4, color * 0.6, r * 1.6)
		_kit.halo(c + Vector3.UP * (ROOF - 0.4), r * 1.6, color * 0.13, 3.0)
	# Máquinas: turbinas no teto, com as pás paradas, e canos descendo pela parede do lado cego.
	var m := field.at3(2)
	var blind := Vector3(1.0, 0.0, -0.25).normalized()
	var b := _kit._solid[_kit.chunk_at(m)]
	for i in 5:
		var d := blind.rotated(Vector3.UP, (i - 2) * 0.3)
		var foot := m + d * (field.rooms[2] - 0.35)
		b.pipe(foot, foot + Vector3.UP * ROOF, 0.16 + 0.07 * (i % 2), RUST if i % 2 == 0 else CONCRETE * 0.6, true, 6)
		b.box(foot - d * 0.2 + Vector3.UP * 1.5, Basis(Vector3.UP.cross(d) * 0.22, Vector3.UP * 0.12, d * 0.12), Color(1.0, 0.45, 0.1), false)


# --- Chão ----------------------------------------------------------------------------------------

## Trilho velho na volta, trilho novo nos túneis e as fitas que marcam por onde o trem passa.
func _build_rails() -> void:
	ClimbWall.build(self, track, shade, Color(0.3, 0.34, 0.5), 1.9, Vector2(4.5, 4.0))
	var length := track.length()
	var n := roundi(length / 1.6)
	for i in n:
		var s := length * i / n
		if rng.randf() < 0.42:
			continue
		_flat_patch(_kit.solid(s), _kit.p(s, 0.0, 0.012), track.outward(s) * 1.5, track.tangent(s) * 0.17, DARK * 0.75)
	for x: float in [-1.05, 1.05]:
		_kit.ribbon(0.0, length, Vector2(x - 0.06, 0.03), Vector2(x + 0.06, 0.03), RUST * 0.9, null, 0.0, 1.0, true, 2.0)
	for axis in 2:
		var run := MetroTrain.course(MetroField.LINES[axis][0], MetroField.LINES[axis][1])
		var start: Vector3 = run[0]
		var w: Vector3 = run[1]
		var v := Vector3(-w.z, 0.0, w.x)
		var y := Vector3.UP * (0.045 + 0.006 * axis)
		var from := -24.0
		while from < float(run[2]) + 24.0:
			var c := start + w * from
			var b := _kit._solid[_kit.chunk_at(c + w * 2.0)]
			for e: float in [-1.0, 1.0]:
				_flat_patch(b, c + w * 2.0 + v * 1.2 * e + y, v * 0.09, w * 2.0, Color(0.95, 1.0, 1.05))
				if from > MetroTrain.PORTAL - track.half_width * 2.0 - 2.0 and from < float(run[2]) - MetroTrain.PORTAL + track.half_width * 2.0 - 2.0:
					var l := MetroTrain.HALF + 0.35
					_alarm_lines[axis].quad(c + v * (l - 0.09) * e + y, c + w * 4.0 + v * (l - 0.09) * e + y, c + w * 4.0 + v * (l + 0.09) * e + y, c + v * (l + 0.09) * e + y, RED, false)
			from += 4.0


func _flat_patch(b: SceneryBatch, c: Vector3, h: Vector3, z: Vector3, color: Color) -> void:
	b.quad(c - h - z, c + h - z, c + h + z, c - h + z, color, true, Rect2(0, 0, 1, 1), Vector3.UP)


func _build_floor() -> void:
	_floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := track.length()
	var n := roundi(length / 3.0)
	var columns := 6
	for i in n:
		for j in columns:
			var x0 := lerpf(-6.1, 6.1, float(j) / columns)
			var x1 := lerpf(-6.1, 6.1, float(j + 1) / columns)
			var s0 := length * i / n
			var s1 := length * (i + 1) / n
			_floor_quad([_kit.p(s0, x0, 0), _kit.p(s1, x0, 0), _kit.p(s1, x1, 0), _kit.p(s0, x1, 0)], [Vector2(s0, x0), Vector2(s1, x0), Vector2(s1, x1), Vector2(s0, x1)])
	for i in field.links.size():
		var l := field.links[i]
		var a := field.at3(l.x)
		var w := (field.at3(l.y) - a).normalized()
		var v := Vector3(-w.z, 0.0, w.x)
		var long := a.distance_to(field.at3(l.y))
		var from := maxf(-1.0, field.rooms[l.x] - 2.2) if field.rooms[l.x] > 0.0 else -1.0
		var to := long - (field.rooms[l.y] - 2.2 if field.rooms[l.y] > 0.0 else -1.0)
		var parts := maxi(2, roundi((to - from) / 2.6))
		for k in parts:
			var u0 := lerpf(from, to, float(k) / parts)
			var u1 := lerpf(from, to, float(k + 1) / parts)
			var h0 := field.half_at(i, clampf(u0, 0.0, long)) + 0.4
			var h1 := field.half_at(i, clampf(u1, 0.0, long)) + 0.4
			for j in 4:
				var x0 := lerpf(-1.0, 1.0, j / 4.0)
				var x1 := lerpf(-1.0, 1.0, (j + 1) / 4.0)
				var low := Vector3.UP * -0.004
				_floor_quad([a + w * u0 + v * h0 * x0 + low, a + w * u1 + v * h1 * x0 + low, a + w * u1 + v * h1 * x1 + low, a + w * u0 + v * h0 * x1 + low],
						[Vector2(u0, h0 * x0 * 0.6), Vector2(u1, h1 * x0 * 0.6), Vector2(u1, h1 * x1 * 0.6), Vector2(u0, h0 * x1 * 0.6)])
	for node in field.nodes.size():
		var r := field.rooms[node]
		if r <= 0.0:
			continue
		var c := field.at3(node) + Vector3.UP * -0.008
		for i in 20:
			var a := TAU * i / 20.0
			var z := TAU * (i + 1) / 20.0
			for q: Array in [[0.01, r * 0.35], [r * 0.35, r * 0.7], [r * 0.7, r + 0.6]]:
				var pts := [c + Vector3(cos(a), 0, sin(a)) * q[0], c + Vector3(cos(z), 0, sin(z)) * q[0], c + Vector3(cos(z), 0, sin(z)) * q[1], c + Vector3(cos(a), 0, sin(a)) * q[1]]
				_floor_quad(pts, pts.map(func(p: Vector3) -> Vector2: return Vector2(p.x, -20.0 - p.z)))
	_add(_floor.commit(), SceneLook.road(Color(0.32, 0.36, 0.44), 0.72), "Floor")


func _floor_quad(p: Array, uv: Array) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		var l := _kit.light_at((p[i] as Vector3) + Vector3.UP * 0.1, Vector3.UP)
		_floor.set_color(Color(minf(0.09 + l.r * 0.34, 1.0), minf(0.09 + l.g * 0.34, 1.0), minf(0.11 + l.b * 0.34, 1.0)))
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
## Lâmpada falhando: fica acesa, engasga e apaga por um tempo. COLOR.a = a semente dela.
const DYING := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
varying float lit;
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void vertex() {
	float seed = COLOR.a * 97.0;
	float turn = floor(TIME * 0.55 + seed);
	float awake = step(0.35, hash(turn + seed));
	lit = awake * (0.35 + 0.65 * step(0.3, hash(floor(TIME * 17.0) + seed))) + (1.0 - awake) * step(0.93, hash(floor(TIME * 21.0) + seed));
	vec4 c = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float size = length(MODEL_MATRIX[0].xyz);
	c.xy += UV2 * size;
	lit *= exp(c.z * 0.006);
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	float d = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = COLOR.rgb * d * d * lit;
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
		return Color(minf(c.r * (0.36 + l.r * 1.3), 1.15), minf(c.g * (0.36 + l.g * 1.3), 1.15), minf(c.b * (0.4 + l.b * 1.3), 1.15))), m, "Graffiti")
	_add(_dying.commit(), _shader(DYING), "HaloDying").extra_cull_margin = 12.0
	var h := _shader(HOLO)
	h.set_shader_parameter("picture", POSTERS)
	_add(_holo.commit(Callable()), h, "HoloAds")


## Meio do corredor no portão `end` da linha.
func _crossing(axis: int, end: int) -> Vector3:
	return track.to_world(field.mouth_s(MetroField.LINES[axis][end]), 0.0)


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
			lamp.position = _crossing(axis, 0 if e > 0.0 else 1) + Vector3.UP * 4.0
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
