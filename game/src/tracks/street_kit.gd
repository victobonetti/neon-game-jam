class_name StreetKit
extends RefCounted
## As peças de rua do Coliseu, para qualquer traçado (ADR-87): arquibancada com toldo e público,
## alambrado com panos, sobrados de lojas com letreiros, ponte do relógio, arcos de ferro, canos
## azul-petróleo, postes, cordões de lanternas, telões de LED, cidade ao fundo e trânsito no céu.
## É o que faz a Serra e o Brejo falarem a língua do primeiro mapa.
##
## Coordenadas da pista: `s` ao longo, `x` lateral (+ = fora), `y` altura. `side` +1 = lado de fora,
## −1 = lado de dentro; as peças olham sempre para a pista. A geometria é dividida em trechos
## (`CHUNKS`), para o que está fora da vista não ser desenhado. A luz é pintada nos vértices:
## registre tudo antes de chamar `commit`.

const CHUNKS := 8
const CELL := 12.0  ## m da grade de luzes
const PX := 0.11  ## m por ponto dos letreiros
const IRON := Color(0.5, 0.44, 0.44)
const IRON_DARK := Color(0.34, 0.3, 0.32)
const TEAL := Color(0.3, 0.68, 0.64)
const RED := Color(0.95, 0.2, 0.14)
const GOLD := Color(0.85, 0.62, 0.2)
const CONCRETE := Color(0.62, 0.6, 0.62)
const LAMP := Color(1.0, 0.85, 0.55)
const NEON: Array[Color] = [Color(1.0, 0.25, 0.62), Color(0.2, 0.95, 1.0), Color(0.72, 0.38, 1.0), Color(1.0, 0.6, 0.15)]
const PAPER: Array[Color] = [Color(1.0, 0.26, 0.13), Color(1.0, 0.45, 0.14), Color(1.0, 0.72, 0.34)]
const WALLS: Array[Color] = [Color(0.6, 0.3, 0.25), Color(0.36, 0.5, 0.5), Color(0.58, 0.54, 0.5), Color(0.62, 0.48, 0.28), Color(0.4, 0.38, 0.5)]
const AWNINGS := [[Color(0.85, 0.18, 0.15), Color(0.95, 0.9, 0.82)], [Color(0.2, 0.32, 0.72), Color(0.92, 0.9, 0.85)],
		[Color(0.3, 0.55, 0.52), Color(0.85, 0.85, 0.78)]]
const CLOTHES: Array[Color] = [Color(0.2, 0.25, 0.45), Color(0.55, 0.14, 0.12), Color(0.35, 0.38, 0.22), Color(0.45, 0.44, 0.46),
		Color(0.42, 0.3, 0.2), Color(0.7, 0.58, 0.25), Color(0.15, 0.15, 0.18), Color(0.25, 0.42, 0.48), Color(0.6, 0.6, 0.62)]

## Halos: quadrado que encara a câmera; o centro vai no vértice e o canto no UV2 (meia-medida em m).
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform float power = 1.0;
varying float fade;
void vertex() {
	vec4 c = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	fade = exp(c.z * 0.004) * smoothstep(1.0, 5.0, -c.z);
	float size = length(MODEL_MATRIX[0].xyz);  // o aquecimento (ADR-75) desenha uma cópia minúscula
	c.xy += UV2 * size;
	c.z += 0.3 * size;
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	float d = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = COLOR.rgb * d * d * fade * power;
}
"""
## Trânsito no céu: cada carro anda pelo vetor em NORMAL (m), dando a volta; UV.x = fase, UV.y = m/s.
const TRAFFIC_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
void vertex() {
	float len = length(NORMAL);
	VERTEX += NORMAL * fract(UV.x + TIME * UV.y / len);
}
void fragment() { ALBEDO = COLOR.rgb; }
"""
## Telões: letreiro correndo, uma onda e linhas de varredura. COLOR.a = semente; UV2.y = altura/largura.
const LED_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float seed = COLOR.a * 91.0;
	vec2 grid = vec2(72.0, 72.0 * UV2.y);
	vec2 cell = floor(UV * grid);
	vec2 f = fract(UV * grid) - 0.5;
	float near = 1.0 - smoothstep(0.25, 0.7, fwidth(UV.x) * grid.x);
	float led = mix(0.55, smoothstep(0.5, 0.2, length(f)) * 1.25, near);
	float page = floor(TIME * 0.2 + seed);
	float kind = hash(vec2(page, seed));
	// Letreiro em blocos.
	float col = floor(cell.x + TIME * 11.0);
	float word = step(0.25, hash(vec2(floor(col / 9.0), seed)));
	float glyph = step(0.45, hash(vec2(col, floor(cell.y / 2.0) + page))) * step(2.0, mod(col, 9.0)) * word;
	glyph *= step(abs(UV.y - 0.5), 0.3);
	// Sol nascente, o emblema da casa.
	vec2 c = vec2(UV.x - 0.5, (0.68 - UV.y) * UV2.y);
	float ang = atan(c.y, c.x);
	float sun = step(length(c), 0.12) + step(0.15, length(c)) * step(length(c), 0.42) * step(0.5, fract(ang * 3.5 + TIME * 0.15));
	sun *= step(0.0, c.y);
	// Onda de som.
	float bar = step(1.0 - UV.y, 0.15 + 0.6 * abs(sin(cell.x * 0.7 + seed) * sin(TIME * 2.3 + floor(cell.x / 3.0) * 1.7)));
	float on = kind < 0.45 ? glyph : (kind < 0.75 ? sun : bar * step(1.0, mod(cell.x, 4.0)));
	vec3 alt = COLOR.gbr;
	vec3 ink = mix(COLOR.rgb, alt, step(0.55, UV.y) * 0.6);
	float scan = 0.85 + 0.15 * sin(UV.y * 60.0 - TIME * 6.0);
	ALBEDO = (ink * (0.1 + on * 1.25)) * led * scan;
}
"""

static var _person: ArrayMesh
static var _person_far: ArrayMesh

var track: RingTrack
var rng := RandomNumberGenerator.new()
var lantern_people := 0.0  ## parte do público que segura uma lanterna de papel
var _solid: Array[SceneryBatch] = []
const CROWD_NEAR := 55.0  ## m do centro do trecho: daqui em diante o público é o simples
var _crowd: Array = []  ## por trecho: [transformações, cores]
var _fence := SceneryBatch.new()
var _banners := SceneryBatch.new()
var _signs := SceneryBatch.new()
var _shops := SceneryBatch.new()
var _windows := SceneryBatch.new()
var _clock := SceneryBatch.new()
var _atlas: Dictionary
var _halos: Array = []  ## [centro, meia-medida, cor]
var _screens: Array = []  ## [centro, direita, cima, cor, semente]
var _traffic: Array = []  ## [centro, meia-medida (Basis), caminho, cor, fase, velocidade]
var _light_pos := PackedVector3Array()
var _light_color := PackedColorArray()
var _light_radius := PackedFloat32Array()
var _light_grid := {}
var _people := 0
var _thin := RenderQuality.thin()


func _init(p_track: RingTrack, seed_value: int) -> void:
	track = p_track
	rng.seed = seed_value
	_atlas = ArenaTextures.sign_atlas()
	for i in CHUNKS:
		_solid.append(SceneryBatch.new())
		_crowd.append([[], []])


# --- Coordenadas e luz ---------------------------------------------------------------------------

func p(s: float, x: float, y: float) -> Vector3:
	var w := track.flat_to_world(s, x)
	return Vector3(w.x, y, w.z)


func chunk_at(pos: Vector3) -> int:
	return clampi(int(track.wrap_s(track.project(pos).x) / track.length() * CHUNKS), 0, CHUNKS - 1)


func solid(s: float) -> SceneryBatch:
	return _solid[clampi(int(track.wrap_s(s) / track.length() * CHUNKS), 0, CHUNKS - 1)]


func add_light(pos: Vector3, color: Color, radius: float) -> void:
	var index := _light_pos.size()
	_light_pos.append(pos)
	_light_color.append(color)
	_light_radius.append(radius)
	for gx in range(floori((pos.x - radius) / CELL), floori((pos.x + radius) / CELL) + 1):
		for gz in range(floori((pos.z - radius) / CELL), floori((pos.z + radius) / CELL) + 1):
			var key := Vector2i(gx, gz)
			if not _light_grid.has(key):
				_light_grid[key] = PackedInt32Array()
			_light_grid[key].append(index)


## Luz das lâmpadas, lanternas e neon num ponto (sem a do ambiente, que é de cada mapa).
func light_at(pos: Vector3, n: Vector3) -> Color:
	var out := Color(0, 0, 0)
	var near: Variant = _light_grid.get(Vector2i(floori(pos.x / CELL), floori(pos.z / CELL)))
	if near == null:
		return out
	for index: int in near:
		var d := _light_pos[index] - pos
		var r := _light_radius[index]
		var dist2 := d.length_squared()
		if dist2 >= r * r:
			continue
		var dist := sqrt(dist2)
		var k := 1.0 - dist / r
		out += _light_color[index] * (k * k * (clampf(n.dot(d) / maxf(dist, 0.01) * 0.7 + 0.3, 0.0, 1.0)))
	return out


func halo(c: Vector3, size: float, color: Color, height: float = 0.0) -> void:
	_halos.append([c, Vector2(size, size if height == 0.0 else height) * 0.5, color])


func box(s: float, x: float, y: float, size: Vector3, color: Color, lit: bool = true) -> void:
	var out := track.outward(s)
	solid(s).box(p(s, x, y), Basis(out * size.x * 0.5, Vector3.UP * size.y * 0.5, track.tangent(s) * size.z * 0.5), color, lit)


## Faixa que acompanha a pista entre dois pontos do perfil. `tile` > 0: repete a imagem a cada `tile` m.
func ribbon(s0: float, s1: float, a: Vector2, b: Vector2, color: Color, target: SceneryBatch = null, tile: float = 0.0,
		vrep: float = 1.0, lit: bool = true, step: float = 4.0) -> void:
	var n := maxi(1, ceili((s1 - s0) / step))
	for i in n:
		var u0 := lerpf(s0, s1, float(i) / n)
		var u1 := lerpf(s0, s1, float(i + 1) / n)
		var uv := Rect2(0, 0, 1, vrep) if tile <= 0.0 else Rect2(u0 / tile, 0, (u1 - u0) / tile, vrep)
		var q0 := p(u0, a.x, a.y)
		var q1 := p(u1, a.x, a.y)
		var q3 := p(u0, b.x, b.y)
		var nrm := (q1 - q0).cross(q3 - q0).normalized()
		# A luz bate no lado que a pista vê.
		var eye := p((u0 + u1) * 0.5, 0.0, 3.0) - (q0 + q1 + q3) / 3.0
		if nrm.dot(eye) < 0.0:
			nrm = -nrm
		(target if target != null else solid(u0)).quad(q0, q1, p(u1, b.x, b.y), q3, color, lit, uv, nrm)


func rail(s0: float, s1: float, x: float, y: float, radius: float, color: Color) -> void:
	var n := maxi(1, ceili((s1 - s0) / 4.0))
	for i in n:
		var u0 := lerpf(s0, s1, float(i) / n)
		solid(u0).pipe(p(u0, x, y), p(lerpf(s0, s1, float(i + 1) / n), x, y), radius, color, true, 4)


# --- Gente ---------------------------------------------------------------------------------------

func person(pos: Vector3, facing: Vector3) -> void:
	_people += 1
	if _thin and _people % 2 == 0:  # celular (ADR-56): metade do público
		return
	var f := Vector3(facing.x, 0.0, facing.z).normalized()
	var k := chunk_at(pos)
	_crowd[k][0].append(Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP * rng.randf_range(0.92, 1.08), f), pos))
	_crowd[k][1].append(CLOTHES[rng.randi() % CLOTHES.size()])
	if rng.randf() < lantern_people:
		var c := pos + f * 0.3 + Vector3.UP * 1.25
		_solid[k].box(c, Basis.from_scale(Vector3(0.1, 0.14, 0.1)), PAPER[rng.randi() % 3], false)
		halo(c, 1.3, PAPER[1] * 0.4)


func crowd_row(s0: float, s1: float, x: float, y: float, side: float, spacing: float, fill: float) -> void:
	var count := int((s1 - s0) / spacing)
	for i in count:
		if rng.randf() > fill:
			continue
		var s := lerpf(s0, s1, (i + rng.randf_range(0.3, 0.7)) / count)
		person(p(s, x + rng.randf_range(-0.12, 0.12), y), -track.outward(s) * side)


## Um trecho de público com dois níveis (ADR-99): de longe, cada pessoa é um par de planos cruzados. As
## cores são chapadas, então a silhueta é a mesma com um terço dos triângulos.
static func add_crowd(host: Node3D, spots: Array, colors: PackedColorArray, material: Material, node_name: String) -> void:
	for level: Array in [[person_mesh(), node_name, 0.0, CROWD_NEAR], [person_far_mesh(), node_name + "Far", CROWD_NEAR, 0.0]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = level[0]
		mm.instance_count = spots.size()
		for k in spots.size():
			mm.set_instance_transform(k, spots[k])
			mm.set_instance_color(k, colors[k])
		var node := MultiMeshInstance3D.new()
		node.name = level[1]
		node.multimesh = mm
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_begin = level[2]
		node.visibility_range_end = level[3]
		host.add_child(node)


static func person_far_mesh() -> ArrayMesh:
	if _person_far != null:
		return _person_far
	var b := SceneryBatch.new()
	# [y embaixo, y em cima, meia-largura embaixo, em cima, parte]
	for part: Array in [[0.0, 0.86, 0.15, 0.18, 1.0], [0.86, 1.45, 0.19, 0.22, 0.0], [1.45, 1.7, 0.09, 0.11, 2.0], [1.68, 1.79, 0.12, 0.12, 3.0]]:
		for side: Vector3 in [Vector3.RIGHT, Vector3.BACK * 0.7]:
			b.quad(-side * part[2] + Vector3.UP * part[0], side * part[2] + Vector3.UP * part[0], side * part[3] + Vector3.UP * part[1], -side * part[3] + Vector3.UP * part[1],
					Color.WHITE, false, Rect2(part[4], 0, 0, 0))
	_person_far = b.commit(Callable())
	return _person_far


## Boneco do público: calça, casaco (cor da instância), cabeça e cabelo.
static func person_mesh() -> ArrayMesh:
	if _person != null:
		return _person
	var b := SceneryBatch.new()
	# A parte vai no UV.x (0 casaco, 1 calça, 2 pele, 3 cabelo); a cor vem da instância. UV.y = 1 na mão:
	# quem vibra levanta os braços (crowd.gdshader).
	var tube := func(y0: float, y1: float, a: Vector2, c: Vector2, part: float) -> void:
		var ring := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for k in 4:
			var p0: Vector2 = ring[k]
			var p1: Vector2 = ring[(k + 1) % 4]
			b.quad(Vector3(p0.x * a.x, y0, p0.y * a.y), Vector3(p1.x * a.x, y0, p1.y * a.y), Vector3(p1.x * c.x, y1, p1.y * c.y), Vector3(p0.x * c.x, y1, p0.y * c.y),
					Color.WHITE, false, Rect2(part, 0, 0, 0))
	tube.call(0.0, 0.86, Vector2(0.15, 0.1), Vector2(0.18, 0.13), 1.0)
	tube.call(0.86, 1.4, Vector2(0.17, 0.12), Vector2(0.25, 0.13), 0.0)
	tube.call(1.4, 1.5, Vector2(0.25, 0.13), Vector2(0.07, 0.07), 0.0)
	tube.call(1.48, 1.7, Vector2(0.09, 0.09), Vector2(0.11, 0.11), 2.0)
	b.box(Vector3(0, 1.73, -0.015), Basis.from_scale(Vector3(0.12, 0.055, 0.125)), Color.WHITE, false, true, Rect2(3, 0, 0, 0))
	for e: float in [-1.0, 1.0]:
		b.quad(Vector3(e * 0.23, 0.86, 0.04), Vector3(e * 0.35, 0.86, 0.04), Vector3(e * 0.31, 1.4, 0), Vector3(e * 0.2, 1.4, 0), Color.WHITE, false, Rect2(0, 0, 0, 1))
	_person = b.commit(Callable())
	return _person


# --- Arquibancada, alambrado e toldos --------------------------------------------------------------

## Alambrado com corrimão, moirões e panos amarrados.
func fence(s0: float, s1: float, x: float, y: float, side: float, height: float = 1.5) -> void:
	ribbon(s0, s1, Vector2(x, y), Vector2(x, y + height), Color.WHITE, _fence, 1.2, height / 1.2)
	rail(s0, s1, x, y + height, 0.05, IRON)
	var s := s0
	while s <= s1:
		box(s, x, y + height * 0.5, Vector3(0.1, height + 0.1, 0.1), IRON)
		s += 4.0
	s = s0 + 3.0
	while s < s1 - 2.0:
		if rng.randf() < 0.7:
			var color := Color(0.18, 0.28, 0.7) if rng.randf() < 0.6 else Color(0.75, 0.14, 0.12)
			var fx := x - 0.08 * side
			ribbon(s - 1.5, s + 1.5, Vector2(fx, y + 0.25), Vector2(fx, y + height * 0.85), color)
			ribbon(s - 1.5, s + 1.5, Vector2(fx - 0.01 * side, y + height * 0.72), Vector2(fx - 0.01 * side, y + height * 0.85), color.lightened(0.35))
		s += 6.5


## Toldo listrado de s0 a s1, caindo de (xb, yb) até (xf, yf), com saia na frente.
func awning(s0: float, s1: float, xf: float, yf: float, xb: float, yb: float, scheme: Array) -> void:
	var n := maxi(2, roundi((s1 - s0) / 1.1))
	for k in n:
		var a := lerpf(s0, s1, float(k) / n)
		var b := lerpf(s0, s1, float(k + 1) / n)
		var c: Color = scheme[k % 2]
		var mid := (a + b) * 0.5
		var nrm := (Vector3.UP * absf(xb - xf) - track.outward(mid) * signf(xb - xf) * (yb - yf)).normalized()
		solid(a).quad(p(a, xf, yf), p(b, xf, yf), p(b, xb, yb), p(a, xb, yb), c, true, Rect2(0, 0, 1, 1), nrm)
		solid(a).quad(p(a, xf, yf), p(b, xf, yf), p(mid, xf, yf - 0.45), p(mid, xf, yf - 0.45), c.darkened(0.1), true, Rect2(0, 0, 1, 1), -track.outward(mid) * signf(xb - xf))


## Arquibancada em degraus: público, alambrado na frente, estrutura de cano por baixo, toldo, lâmpadas,
## cordão de lanternas e bandeirolas. `below` = até onde descem as escoras.
func stand(s0: float, s1: float, x: float, y: float, side: float, rows: int, scheme: int, below: float, fill: float = 0.75) -> void:
	var depth := 0.95
	var rise := 0.62
	for r in rows:
		var xa := x + side * depth * (r + 1)
		var ya := y + rise * r
		ribbon(s0, s1, Vector2(xa, ya - rise), Vector2(xa, ya), Color(0.5, 0.24, 0.2))
		ribbon(s0, s1, Vector2(xa, ya), Vector2(xa + side * depth, ya), Color(0.42, 0.38, 0.4) if r % 2 else Color(0.36, 0.32, 0.35))
		crowd_row(s0 + 0.4, s1 - 0.4, xa + side * depth * 0.45, ya, side, 0.66, fill)
	ribbon(s0, s1, Vector2(x, y - rise), Vector2(x + side * depth, y - rise), Color(0.4, 0.36, 0.38))
	fence(s0, s1, x + side * 0.1, y - rise, side, 1.2)
	var back := x + side * depth * (rows + 1)
	var top := y + rise * (rows - 1)
	# Costas e lados fechados com chapa; escoras cruzadas embaixo.
	ribbon(s0, s1, Vector2(back, below), Vector2(back, top + 1.0), Color(0.45, 0.3, 0.28))
	for s: float in [s0, s1]:
		solid(s).quad(p(s, x, y - rise), p(s, back, y - rise), p(s, back, top + 0.9), p(s, x, y + 0.3), Color(0.55, 0.2, 0.16), true,
				Rect2(0, 0, 1, 1), track.tangent(s) * (-1.0 if s == s0 else 1.0))
	var posts := maxi(1, roundi((s1 - s0) / 6.0))
	for k in posts + 1:
		var s := lerpf(s0 + 0.2, s1 - 0.2, float(k) / posts)
		var b := solid(s)
		b.beam(p(s, x + side * 0.4, y - rise), p(s, back, below), 0.18, 0.18, track.tangent(s), IRON_DARK)
		b.pipe(p(s, back, below), p(s, back, top + 3.4), 0.09, IRON, true, 5)
		b.pipe(p(s, x + side * 0.6, y - rise), p(s, x + side * 0.6, top + 2.7), 0.07, IRON, true, 5)
		b.pipe(p(s, x + side * 0.6, top + 2.7), p(s, back, top + 3.4), 0.05, IRON, true, 4)
		if k < posts:
			b.beam(p(s, back, below), p(s + (s1 - s0) / posts, back, top), 0.1, 0.1, track.outward(s), IRON_DARK)
			# Lâmpada embaixo do toldo.
			var mid := p(s + (s1 - s0) / posts * 0.5, (x + back) * 0.5, top + 2.6)
			b.box(mid, Basis.from_scale(Vector3(0.3, 0.08, 0.3)), LAMP, false)
			halo(mid, 2.6, Color(1.0, 0.7, 0.4) * 0.5)
			add_light(mid - Vector3.UP * 0.3, Color(1.3, 0.85, 0.45), 9.0)
	awning(s0 - 0.3, s1 + 0.3, x + side * 0.4, top + 2.7, back + side * 0.3, top + 3.5, AWNINGS[scheme % 3])
	lantern_string(p(s0, x + side * 0.3, top + 2.5), p(s1, x + side * 0.3, top + 2.5), 0.35, 1.7)
	for s: float in [s0, s1]:
		flag(p(s, back, top + 3.4), 3.0, AWNINGS[scheme % 3][0])


## Mastro com bandeirola comprida.
func flag(base: Vector3, h: float, color: Color) -> void:
	var b := _solid[chunk_at(base)]
	b.pipe(base, base + Vector3.UP * h, 0.05, IRON, true, 4)
	var q := base + Vector3.UP * (h - 0.1)
	var along := Vector3(0.8, -0.08, 0.35)
	for k in 4:
		var h0 := 0.7 - 0.16 * k
		var h1 := 0.7 - 0.16 * (k + 1)
		var e := along + Vector3.UP * 0.16 * (1 if k % 2 else -1)
		b.quad(q - Vector3.UP * h0, q + e - Vector3.UP * h1, q + e, q, color if k % 2 == 0 else color.lerp(Color.WHITE, 0.6))
		q += e


## Estandarte num pórtico de duas varas, como na concept art da Serra.
func banner_tower(s: float, x: float, y: float, h: float, side: float, lion: bool) -> void:
	var fwd := track.tangent(s)
	var b := solid(s)
	var w := h * 0.36
	var foot := p(s, x, y)
	for k: float in [-0.5, 0.5]:
		b.pipe(foot + fwd * w * 1.2 * k, foot + fwd * w * 1.2 * k + Vector3.UP * h, 0.13, IRON_DARK, true, 5)
		b.box(foot + fwd * w * 1.2 * k + Vector3.UP * (h + 0.2), Basis.from_scale(Vector3(0.16, 0.25, 0.16)), GOLD)
	for dy: float in [0.4, h * 0.78]:
		b.beam(foot - fwd * w * 0.75 + Vector3.UP * (h - dy), foot + fwd * w * 0.75 + Vector3.UP * (h - dy), 0.12, 0.12, Vector3.UP, GOLD)
	var n := -track.outward(s) * side
	var right := Vector3.UP.cross(n)
	var c := foot + Vector3.UP * (h - 0.5) + n * 0.15
	var uv := Rect2(0.0, 0.0, 0.5, 1.0) if lion else Rect2(0.5, 0.0, 0.5, 1.0)
	_banners.quad(c - right * w * 0.5 - Vector3.UP * w * 2.0, c + right * w * 0.5 - Vector3.UP * w * 2.0, c + right * w * 0.5, c - right * w * 0.5,
			Color(1.5, 1.5, 1.5), true, uv, n)
	flag(foot + fwd * w * 0.6 + Vector3.UP * h, 1.2, Color(0.75, 0.12, 0.1) if lion else Color(0.16, 0.26, 0.65))
	add_light(c + n * 3.0 - Vector3.UP * w, Color(1.0, 0.75, 0.5), 9.0)


# --- Luzes -----------------------------------------------------------------------------------------

## Poste de quatro cúpulas (a concept art da Serra), com a poça de luz no chão.
func lamp(s: float, x: float, y: float, h: float, color: Color = Color(1.0, 0.72, 0.36)) -> void:
	var b := solid(s)
	var foot := p(s, x, y)
	var top := foot + Vector3.UP * h
	b.box(foot + Vector3.UP * 0.3, Basis.from_scale(Vector3(0.24, 0.3, 0.24)), IRON_DARK)
	b.pipe(foot, top, 0.09, IRON, true, 6)
	var out := track.outward(s)
	var fwd := track.tangent(s)
	b.beam(top - out * 0.9, top + out * 0.9, 0.1, 0.1, Vector3.UP, IRON)
	for k: Vector3 in [out * 0.85 + fwd * 0.2, -out * 0.85 + fwd * 0.2, out * 0.3 - fwd * 0.2, -out * 0.3 - fwd * 0.2]:
		b.box(top + k - Vector3.UP * 0.12, Basis.from_scale(Vector3(0.24, 0.1, 0.24)), IRON_DARK)
		b.box(top + k - Vector3.UP * 0.27, Basis.from_scale(Vector3(0.17, 0.08, 0.17)), color.lerp(Color.WHITE, 0.45), false)
	halo(top - Vector3.UP * 0.3, 5.0, color * 0.75)
	add_light(top - Vector3.UP * 0.6, color * 2.0, 17.0)


## Lanterna de papel: bojo de três anéis, aro escuro em cima e embaixo.
func lantern(c: Vector3, size: float, color: Color, glow: float = 0.5) -> void:
	var b := _solid[chunk_at(c)]
	var h := size * 1.25
	var sides := 6 if size > 0.28 else 5
	for ring: Array in [[-1.0, 0.55, -0.4, 0.95, 0.8], [-0.4, 0.95, 0.4, 0.95, 1.0], [0.4, 0.95, 1.0, 0.55, 0.72]]:
		for k in sides:
			var d0 := Vector3(cos(TAU * k / sides), 0, sin(TAU * k / sides)) * size
			var d1 := Vector3(cos(TAU * (k + 1) / sides), 0, sin(TAU * (k + 1) / sides)) * size
			var tint := color * (float(ring[4]) * (1.0 if k % 2 else 0.88))
			b.quad(c + d0 * ring[1] + Vector3.UP * h * ring[0], c + d1 * ring[1] + Vector3.UP * h * ring[0],
					c + d1 * ring[3] + Vector3.UP * h * ring[2], c + d0 * ring[3] + Vector3.UP * h * ring[2], tint, false)
	for y: float in [-1.0, 1.0]:
		var lid := c + Vector3.UP * h * y * 1.01  # tampa: só a face que se vê
		var lx := Vector3.RIGHT * size * 0.5
		var lz := Vector3.BACK * size * 0.5 * y
		b.quad(lid - lx + lz, lid + lx + lz, lid + lx - lz, lid - lx - lz, Color(0.12, 0.07, 0.06), false, Rect2(0, 0, 1, 1), Vector3.UP * y)
	if glow > 0.0:
		halo(c, size * 7.0, color * glow)


## Fio em catenária com lanternas de papel penduradas a cada `gap` m.
func lantern_string(a: Vector3, b: Vector3, sag: float, gap: float = 2.4, size: float = 0.24, light: float = 0.0) -> void:
	var n := maxi(3, roundi(a.distance_to(b) / (gap * (1.6 if _thin else 1.0))))  # no celular, menos lanternas
	var prev := a
	var first := rng.randi() % 3
	for k in range(1, n + 1):
		var t := float(k) / n
		var q := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		_solid[chunk_at(prev)].pipe(prev, q, 0.018, Color(0.08, 0.07, 0.08), false, 3)
		if k < n:
			lantern(q - Vector3.UP * size * 1.4, size, PAPER[(first + k) % 3], 0.45)
			if light > 0.0 and k % 3 == 1:
				add_light(q - Vector3.UP * 0.4, Color(1.0, 0.5, 0.24) * light, 11.0)
		prev = q


## Tubo de neon reto, com halo e luz.
func neon_line(a: Vector3, b: Vector3, color: Color, light: float = 0.0) -> void:
	var dir := (b - a).normalized()
	_solid[chunk_at(a)].beam(a, b, 0.09, 0.09, dir.cross(Vector3.UP), color.lerp(Color.WHITE, 0.25), false)
	if light > 0.0:
		add_light((a + b) * 0.5, color * light, 8.0)


# --- Letreiros e telões ------------------------------------------------------------------------------

func sign_size(index: int, scale: float = 1.0) -> Vector2:
	return Vector2(_atlas.sizes[index]) * PX * scale


func pick_sign(vertical: bool) -> int:
	while true:
		var i := rng.randi() % ArenaTextures.SIGNS.size()
		if ArenaTextures.SIGNS[i][1] == vertical:
			return i
	return 0


## Letreiro com caixa de metal, virado para `n`. `double`: lê dos dois lados.
func sign_board(c: Vector3, n: Vector3, index: int, scale: float = 1.0, double: bool = false) -> void:
	var half := sign_size(index, scale) * 0.5
	var right := Vector3.UP.cross(n).normalized()
	var up := Vector3.UP
	var color: Color = ArenaTextures.SIGNS[index][3]
	_solid[chunk_at(c)].box(c, Basis(right * (half.x + 0.06), up * (half.y + 0.06), n * 0.09), Color(0.2, 0.17, 0.2), true, false)
	for f: float in ([1.0, -1.0] if double else [1.0]):
		var o := c + n * 0.11 * f
		var r := right * half.x * f
		_signs.quad(o - r - up * half.y, o + r - up * half.y, o + r + up * half.y, o - r + up * half.y, Color(1.15, 1.15, 1.15), false, _atlas.rects[index], n * f)
	halo(c, half.x * 2.0 + 3.0, color * 0.38, half.y * 2.0 + 3.0)
	add_light(c + n * 1.2, color * 0.9, 7.5)


func screen(c: Vector3, n: Vector3, w: float, h: float, color: Color) -> void:
	var right := Vector3.UP.cross(n).normalized()
	var up := n.cross(right)
	var b := _solid[chunk_at(c)]
	b.box(c - n * 0.2, Basis(right * (w * 0.5 + 0.2), up * (h * 0.5 + 0.2), n * 0.17), Color(0.2, 0.19, 0.22))
	_screens.append([c, right * w * 0.5, up * h * 0.5, color, rng.randf()])
	halo(c + n * 0.3, w * 1.9, color * 0.28, h * 2.2)
	add_light(c + n * 2.5, color * 1.1, maxf(w, h) * 1.8)


# --- Prédios -------------------------------------------------------------------------------------

## Sobrado de lojas empilhadas: vitrine, toldo, sacadas com gente, janelas, canos, ar-condicionado,
## letreiros que saltam para a rua e tralha no telhado. `x` é a fachada; `base` até onde desce a fundação.
func shop_block(s: float, x: float, y: float, side: float, w: float, floors: int, base: float) -> void:
	var b := solid(s)
	var out := track.outward(s) * side  # da pista para o prédio
	var n := -out
	var fwd := track.tangent(s)
	var right := Vector3.UP.cross(n)
	var o := p(s, x, y)
	var d := rng.randf_range(4.0, 5.5)
	var h := 3.3
	b.box(o + out * d * 0.5 + Vector3.UP * (base - y) * 0.5, Basis(out * d * 0.5, Vector3.UP * (y - base) * 0.5, fwd * w * 0.5), Color(0.36, 0.32, 0.33))
	b.box(o - out * 0.5 + Vector3.UP * 0.06, Basis(out * 0.9, Vector3.UP * 0.1, fwd * w * 0.52), Color(0.42, 0.38, 0.38))
	for f in floors:
		var wall: Color = WALLS[rng.randi() % WALLS.size()].darkened(rng.randf() * 0.15)
		var shift := 0.0 if f == 0 else rng.randf_range(-0.35, 0.35)
		var fw := w * (1.0 if f == 0 else rng.randf_range(0.84, 1.0))
		var push := 0.0 if f == 0 else rng.randf_range(-0.25, 0.5)
		var c := o + out * (d * 0.5 + push) + fwd * shift + Vector3.UP * (h * (f + 0.5))
		b.box(c, Basis(out * d * 0.5, Vector3.UP * h * 0.5, fwd * fw * 0.5), wall)
		b.box(c + Vector3.UP * h * 0.5, Basis(out * (d * 0.5 + 0.12), Vector3.UP * 0.11, fwd * (fw * 0.5 + 0.12)), wall.darkened(0.35))
		var face := c - out * (d * 0.5 + 0.03)
		# Vitrine embaixo, janelões em cima.
		var glass_h := 2.35 if f == 0 else 1.6
		var gw := fw * 0.88
		var gy := -h * 0.5 + (0.15 if f == 0 else 0.75)
		var u0 := float(rng.randi() % 4) * 0.25
		var q := face + Vector3.UP * gy
		var glow := Color.WHITE * rng.randf_range(0.75, 1.0) if rng.randf() < 0.85 else Color(0.25, 0.25, 0.32)
		_shops.quad(q - right * gw * 0.5, q + right * gw * 0.5, q + right * gw * 0.5 + Vector3.UP * glass_h, q - right * gw * 0.5 + Vector3.UP * glass_h,
				Color(glow, 1.0), false, Rect2(u0, 0, gw / 6.0, 1.0 if f == 0 else 0.72), n)
		if f == 0:
			add_light(o + n * 1.5 + Vector3.UP * 2.0, Color(1.4, 0.85, 0.45), 9.0)
			awning(s - fw * 0.5, s + fw * 0.5, x - side * 1.6, y + 2.65, x, y + 3.25, AWNINGS[rng.randi() % 3])
			for k in 3:
				lantern(o + n * 1.65 + fwd * (k - 1) * fw * 0.36 + Vector3.UP * 2.05, 0.2, PAPER[k % 2], 0.45)
			for k in 4:
				if rng.randf() < 0.6:
					person(o + n * rng.randf_range(0.5, 1.1) + fwd * rng.randf_range(-0.45, 0.45) * w + Vector3.UP * 0.16, n if rng.randf() < 0.7 else out)
		else:
			add_light(face + n * 1.4, Color(0.9, 0.55, 0.3), 6.5)
			if rng.randf() < 0.65:
				# Sacada: laje, grade, gente e um pano secando.
				var by := c - out * (d * 0.5 + 0.55) - Vector3.UP * (h * 0.5 - 0.1)
				b.box(by, Basis(out * 0.6, Vector3.UP * 0.07, fwd * fw * 0.45), Color(0.4, 0.36, 0.37))
				var edge := by - out * 0.55
				for ry: float in [0.5, 0.95]:
					_plate(b, edge + Vector3.UP * ry, fwd * fw * 0.45, Vector3.UP * 0.03, n, IRON)
				for k in 5:
					_plate(b, edge + fwd * fw * 0.45 * (k / 2.0 - 1.0) + Vector3.UP * 0.47, fwd * 0.03, Vector3.UP * 0.47, n, IRON)
				for k in 3:
					if rng.randf() < 0.55:
						person(by + fwd * rng.randf_range(-0.4, 0.4) * fw + Vector3.UP * 0.07, n)
				if rng.randf() < 0.6:
					var cl := edge - out * 0.04 + fwd * rng.randf_range(-0.25, 0.25) * fw
					var cloth: Color = AWNINGS[rng.randi() % 3][rng.randi() % 2]
					b.quad(cl - fwd * 0.7 + Vector3.UP * 0.05, cl + fwd * 0.7 + Vector3.UP * 0.05, cl + fwd * 0.7 + Vector3.UP * 0.95, cl - fwd * 0.7 + Vector3.UP * 0.95, cloth, true, Rect2(0, 0, 1, 1), n)
		# Os lados é que se vê chegando: janelas acesas, canos e caixas de ar.
		for e: float in [-1.0, 1.0]:
			var wallc := c + fwd * e * (fw * 0.5 + 0.02)
			for k in 2:
				var wc := wallc + out * (k - 0.5) * d * 0.42 + Vector3.UP * 0.15
				var lit := rng.randf() < 0.6
				var wcol: Color = [Color(1.0, 0.74, 0.4), Color(1.0, 0.6, 0.3), Color(0.45, 0.9, 0.95)][rng.randi() % 3] if lit else Color(0.16, 0.17, 0.24)
				# Janela em quadros, não em caixas: são milhares.
				_plate(b, wc + fwd * e * 0.04, out * 0.55, Vector3.UP * 0.6, fwd * e, Color(0.22, 0.18, 0.2))
				_plate(b, wc + fwd * e * 0.07, out * 0.47, Vector3.UP * 0.52, fwd * e, wcol, false)
				_plate(b, wc + fwd * e * 0.1, out * 0.03, Vector3.UP * 0.52, fwd * e, Color(0.2, 0.16, 0.18))
			if rng.randf() < 0.5:
				var ac := wallc + fwd * e * 0.25 + out * rng.randf_range(-0.3, 0.3) * d - Vector3.UP * 1.0
				b.box(ac, Basis(out * 0.45, Vector3.UP * 0.32, fwd * 0.25), Color(0.68, 0.67, 0.64))
				b.box(ac + fwd * e * 0.02, Basis(out * 0.24, Vector3.UP * 0.22, fwd * 0.25), Color(0.25, 0.24, 0.26))
	var roof := o + out * d * 0.5 + Vector3.UP * h * floors
	# Cano descendo a quina e letreiros em lâmina, perpendiculares à rua: é o que se lê de moto.
	var corner := 1.0 if rng.randf() < 0.5 else -1.0
	b.pipe(o + fwd * corner * (w * 0.5 + 0.14) + out * 0.5, roof - out * (d * 0.5 - 0.5) + fwd * corner * (w * 0.5 + 0.14), 0.12, TEAL, true, 6)
	if floors > 1:
		var v := pick_sign(true)
		var sz := sign_size(v, 1.1)
		var at := o + n * (sz.x * 0.5 + 0.7) - fwd * corner * w * 0.42 + Vector3.UP * (3.5 + sz.y * 0.5)
		sign_board(at, fwd, v, 1.1, true)
		for ry: float in [-0.35, 0.35]:
			b.beam(at + Vector3.UP * sz.y * ry, at + Vector3.UP * sz.y * ry + out * 1.6, 0.06, 0.06, Vector3.UP, IRON_DARK)
	var hz := pick_sign(false)
	if rng.randf() < 0.55:
		sign_board(o + n * 0.45 + Vector3.UP * (h * minf(floors, 2) + 0.2), n, hz)
	# Telhado: caixa-d'água, chaminé, antena, varal de fios.
	b.box(roof + Vector3.UP * 0.35, Basis(out * d * 0.5, Vector3.UP * 0.25, fwd * w * 0.48), Color(0.36, 0.32, 0.34))
	var kind := rng.randi() % 3
	if kind == 0:
		var tank := roof + fwd * w * 0.2 + out * 0.6
		for k in 4:
			b.beam(tank + Vector3(0.6 if k % 2 else -0.6, 0.5, 0.6 if k < 2 else -0.6), tank + Vector3(0.6 if k % 2 else -0.6, 1.6, 0.6 if k < 2 else -0.6), 0.1, 0.1, fwd, IRON_DARK)
		b.pipe(tank + Vector3.UP * 1.6, tank + Vector3.UP * 3.4, 0.95, Color(0.52, 0.4, 0.33), true, 9)
		b.pipe(tank + Vector3.UP * 3.4, tank + Vector3.UP * 3.9, 0.55, Color(0.4, 0.32, 0.3), true, 9)
	elif kind == 1:
		sign_board(roof - out * (d * 0.5 - 0.2) + Vector3.UP * (0.6 + sign_size(hz, 1.6).y * 0.5), n, hz, 1.6)
	var mast := roof - fwd * w * 0.3 + out * 0.8
	b.pipe(mast, mast + Vector3.UP * 3.6, 0.04, IRON, true, 3)
	for k in 3:
		_plate(b, mast + Vector3.UP * (2.4 + k * 0.45), fwd * (0.8 - k * 0.15), Vector3.UP * 0.025, n, IRON)
	b.box(mast + Vector3.UP * 3.7, Basis.from_scale(Vector3(0.1, 0.1, 0.1)), Color(1.0, 0.15, 0.1), false)


## Quadro fino de frente para `n` (o material não descarta o verso).
func _plate(b: SceneryBatch, c: Vector3, h: Vector3, v: Vector3, n: Vector3, color: Color, lit: bool = true) -> void:
	b.quad(c - h - v, c + h - v, c + h + v, c - h + v, color, lit, Rect2(0, 0, 1, 1), n)


## Casa de controle vermelha da concept art da Serra: telhado de zinco, janelão aceso com monitores,
## alto-falantes, antenas e varanda de grade amarela sobre estacas.
func control_house(s: float, x: float, y: float, side: float, below: float) -> void:
	var b := solid(s)
	var out := track.outward(s) * side
	var n := -out
	var fwd := track.tangent(s)
	var o := p(s, x, y) + out * 2.6
	var red := Color(0.72, 0.16, 0.13)
	b.box(o + Vector3.UP * 1.6, Basis(out * 2.4, Vector3.UP * 1.6, fwd * 4.0), red)
	for k in 17:
		b.box(o - out * 2.42 + fwd * (-3.9 + k * 0.49) + Vector3.UP * 1.6, Basis(out * 0.03, Vector3.UP * 1.6, fwd * 0.05), red.darkened(0.25))
	b.box(o + Vector3.UP * 3.35, Basis(out * 2.8, Vector3.UP * 0.13, fwd * 4.4), red.darkened(0.15))
	b.box(o + Vector3.UP * 3.52 + out * 0.4, Basis(out * 2.0, Vector3.UP * 0.07, fwd * 3.9), Color(0.93, 0.92, 0.97))
	b.box(o - out * 2.45 + Vector3.UP * 1.95, Basis(out * 0.05, Vector3.UP * 0.75, fwd * 2.7), Color(0.3, 0.08, 0.07))
	b.box(o - out * 2.5 + Vector3.UP * 1.95, Basis(out * 0.03, Vector3.UP * 0.63, fwd * 2.55), Color(1.0, 0.78, 0.42), false)
	for k in 5:
		b.box(o - out * 2.54 + Vector3.UP * 1.95 + fwd * (k - 2) * 1.05, Basis(out * 0.03, Vector3.UP * 0.63, fwd * 0.04), Color(0.3, 0.08, 0.07))
		if k < 4:
			b.box(o - out * 2.55 + Vector3.UP * 1.6 + fwd * (k - 1.5) * 1.05, Basis(out * 0.02, Vector3.UP * 0.2, fwd * 0.26), Color(0.4, 0.9, 0.9) if k % 2 else Color(0.2, 0.12, 0.1), false)
	add_light(o - out * 4.0 + Vector3.UP * 2.0, Color(1.5, 1.0, 0.5), 10.0)
	halo(o - out * 2.8 + Vector3.UP * 1.95, 8.0, Color(1.0, 0.7, 0.35) * 0.3, 4.0)
	# Varanda, estacas e grade.
	b.box(o - out * 3.3 - Vector3.UP * 0.05, Basis(out * 1.2, Vector3.UP * 0.1, fwd * 5.0), Color(0.42, 0.37, 0.36))
	for k in 9:
		var q := o - out * 4.4 + fwd * (k - 4) * 1.2
		b.beam(q, q + Vector3.UP * 1.0, 0.06, 0.06, fwd, Color(0.95, 0.72, 0.2))
	for ry: float in [0.55, 1.0]:
		b.beam(o - out * 4.4 - fwd * 4.9 + Vector3.UP * ry, o - out * 4.4 + fwd * 4.9 + Vector3.UP * ry, 0.06, 0.06, Vector3.UP, Color(0.95, 0.72, 0.2))
	for k: float in [-3.6, 0.0, 3.6]:
		for d: float in [-3.6, 2.0]:
			b.beam(o + fwd * k + out * d, o + fwd * k + out * d + Vector3.UP * (below - y), 0.3, 0.3, fwd, IRON_DARK)
	# Alto-falantes, giroflex e antenas no telhado.
	var mast := o - out * 1.4 + fwd * 1.5 + Vector3.UP * 3.4
	b.pipe(mast, mast + Vector3.UP * 1.9, 0.07, IRON_DARK, true, 5)
	for e: float in [-1.0, 1.0]:
		for k in 3:
			b.pipe(mast + Vector3.UP * 1.5 + fwd * e * (0.2 + k * 0.22), mast + Vector3.UP * 1.5 + fwd * e * (0.42 + k * 0.22), 0.12 + 0.12 * k, Color(0.4, 0.36, 0.34), true, 8)
	b.box(o - out * 1.6 - fwd * 0.6 + Vector3.UP * 3.8, Basis.from_scale(Vector3(0.16, 0.22, 0.16)), Color(1.0, 0.6, 0.15), false)
	halo(o - out * 1.6 - fwd * 0.6 + Vector3.UP * 3.8, 3.0, Color(1.0, 0.55, 0.15) * 0.7)
	for k in 3:
		var a := o + fwd * (-3.4 + k * 0.7) + out * 0.8 + Vector3.UP * 3.4
		b.pipe(a, a + Vector3.UP * (4.5 - k), 0.04, IRON_DARK, true, 3)
		b.beam(a + Vector3.UP * (3.8 - k) - out * 0.7, a + Vector3.UP * (3.8 - k) + out * 0.7, 0.05, 0.05, Vector3.UP, IRON_DARK)


# --- Estruturas sobre a pista ----------------------------------------------------------------------

## Ponte vermelha do relógio, de x0 a x1, com público, lâmpadas e o relógio dourado nas duas faces.
func clock_bridge(s: float, x0: float, x1: float, deck: float, foot0: float, foot1: float) -> void:
	var b := solid(s)
	var fwd := track.tangent(s)
	var out := track.outward(s)
	var top := deck + 3.8
	var depth := 3.2
	var xc := (x0 + x1) * 0.5
	var span := x1 - x0
	for e: Array in [[x0, foot0], [x1, foot1]]:
		box(s, e[0], (deck + e[1]) * 0.5, Vector3(1.3, deck - e[1], depth), RED.darkened(0.35))
		for k: float in [-0.5, 0.5]:
			box(s, e[0], (deck + e[1]) * 0.5, Vector3(1.45, 0.3, depth + 0.2), RED.darkened(0.5))
			b.beam(p(s, e[0], deck - 0.3) + fwd * depth * k, p(s, e[0] + signf(xc - e[0]) * 3.0, deck - 0.3) + fwd * depth * k - Vector3.UP * 0.01, 0.2, 0.2, fwd, RED.darkened(0.2))
			b.beam(p(s, e[0], deck - 3.2) + fwd * depth * k * 0.9, p(s, e[0] + signf(xc - e[0]) * 3.0, deck - 0.5) + fwd * depth * k * 0.9, 0.22, 0.22, fwd, RED.darkened(0.2))
	box(s, xc, deck - 0.35, Vector3(span, 0.7, depth + 0.4), RED.darkened(0.2))
	box(s, xc, top + 0.25, Vector3(span, 0.5, depth + 0.6), RED.darkened(0.15))
	var posts := int(span / 2.4)
	for side: float in [-1.0, 1.0]:
		var z := fwd * side * depth * 0.5
		for k in posts + 1:
			var x := x0 + span * k / posts
			b.beam(p(s, x, deck) + z, p(s, x, top) + z, 0.22, 0.22, fwd, RED)
			for ry: float in [0.15, 0.95]:  # rebites
				b.box(p(s, x, deck + ry) + z * 1.08, Basis.from_scale(Vector3(0.07, 0.07, 0.07)), GOLD.darkened(0.2))
			if k < posts:
				var xn := x0 + span * (k + 1) / posts
				var mid := p(s, (x + xn) * 0.5, top - 0.9) + z
				b.beam(p(s, x, top - 0.2) + z, mid, 0.14, 0.14, fwd, RED.lightened(0.1))
				b.beam(mid, p(s, xn, top - 0.2) + z, 0.14, 0.14, fwd, RED.lightened(0.1))
				var zz := z * 1.02
				b.quad(p(s, x, deck) + zz, p(s, xn, deck) + zz, p(s, xn, deck + 1.0) + zz, p(s, x, deck + 1.0) + zz, RED.darkened(0.25), true, Rect2(0, 0, 1, 1), fwd * side)
		b.beam(p(s, x0, top - 0.2) + z, p(s, x1, top - 0.2) + z, 0.3, 0.3, Vector3.UP, RED)
		var people := int(span / 0.65)
		for k in people:
			if rng.randf() < 0.65:
				person(p(s, x0 + 1.0 + (span - 2.0) * k / people, deck) + z * 0.55, fwd * side)
		# Relógio, com moldura dourada e a luz dele.
		var n := fwd * side
		var c := p(s, xc, top + 1.9) + n * (depth * 0.5 + 0.45)
		var right := Vector3.UP.cross(n)
		_clock.quad(c - right * 2.0 - Vector3.UP * 2.0, c + right * 2.0 - Vector3.UP * 2.0, c + right * 2.0 + Vector3.UP * 2.0, c - right * 2.0 + Vector3.UP * 2.0,
				Color.WHITE, false, Rect2(0, 0, 1, 1), n)
		b.box(c - n * 0.2, Basis(right * 2.15, Vector3.UP * 2.15, n * 0.18), GOLD)
		b.box(c - n * 0.25 + Vector3.UP * 2.6, Basis(right * 1.1, Vector3.UP * 0.4, n * 0.25), GOLD)
		halo(c + n * 0.2, 8.0, Color(1.0, 0.8, 0.5) * 0.35)
		add_light(c + n * 1.5, Color(1.0, 0.85, 0.6), 7.0)
		lantern_string(p(s, x0 + 1.0, deck - 0.5) + z * 1.3, p(s, x1 - 1.0, deck - 0.5) + z * 1.3, 0.7, 2.0, 0.26)
	for k in 7:
		var x := lerpf(x0 + 2.0, x1 - 2.0, k / 6.0)
		box(s, x, deck - 0.85, Vector3(0.4, 0.25, 0.4), LAMP, false)
		add_light(p(s, x, deck - 1.2), Color(1.3, 0.85, 0.45), 11.0)
		halo(p(s, x, deck - 0.9), 2.4, Color(1.0, 0.7, 0.35) * 0.5)
	for x: float in [x0, xc - 5.0, xc + 5.0, x1]:
		b.pipe(p(s, x, top + 0.5), p(s, x, top + 2.4), 0.12, GOLD, true, 5)
		b.box(p(s, x, top + 2.6), Basis.from_scale(Vector3(0.18, 0.25, 0.18)), GOLD)


## Arco de ferro treliçado sobre a pista, com luminárias penduradas.
func arch(s: float, x0: float, x1: float, foot0: float, foot1: float, leg_top: float, apex: float, tint: Color = IRON) -> void:
	var b := solid(s)
	var along := track.tangent(s)
	var xc := (x0 + x1) * 0.5
	var hs := (x1 - x0) * 0.5
	for e: Array in [[x0, foot0], [x1, foot1]]:
		box(s, e[0], (leg_top + e[1]) * 0.5, Vector3(0.9, leg_top - e[1], 0.7), tint)
		box(s, e[0], e[1] + 0.5, Vector3(1.5, 1.0, 1.3), CONCRETE.darkened(0.25))
		box(s, e[0], leg_top + 0.1, Vector3(1.4, 0.4, 1.0), tint.darkened(0.15))
		for k in 3:  # cintas nas pernas
			box(s, e[0], lerpf(e[1] + 1.4, leg_top - 0.4, k / 2.0), Vector3(0.98, 0.12, 0.78), tint.darkened(0.25))
	var steps := 12
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for k in steps + 1:
		var t := PI * (1.0 - float(k) / steps)
		outer.append(p(s, xc + hs * cos(t), leg_top + (apex - leg_top) * sin(t)))
		inner.append(p(s, xc + (hs - 1.1) * cos(t), leg_top + (apex - leg_top - 1.2) * sin(t)))
	for k in steps:
		b.beam(outer[k], outer[k + 1], 0.45, 0.55, along, tint)
		b.beam(inner[k], inner[k + 1], 0.3, 0.32, along, tint)
		b.beam(outer[k], inner[k], 0.18, 0.18, along, tint.darkened(0.1))
		b.beam(outer[k] if k % 2 else inner[k], inner[k + 1] if k % 2 else outer[k + 1], 0.14, 0.14, along, tint.darkened(0.15))
	for x: float in [xc - hs * 0.5, xc + hs * 0.5]:
		var ty := leg_top + (apex - leg_top - 1.2) * sqrt(1.0 - 0.25)
		b.pipe(p(s, x, ty), p(s, x, ty - 1.6), 0.03, IRON_DARK, true, 3)
		box(s, x, ty - 1.65, Vector3(0.9, 0.3, 0.9), IRON_DARK)
		box(s, x, ty - 1.87, Vector3(0.55, 0.16, 0.55), LAMP, false)
		halo(p(s, x, ty - 1.95), 3.6, Color(1.0, 0.72, 0.38) * 0.6)
		add_light(p(s, x, ty - 2.2), Color(1.6, 1.05, 0.55), 15.0)


## Cano grosso azul-petróleo com flanges e apoios até `ground`.
func pipeline(s0: float, s1: float, x: float, y: float, radius: float, ground: float) -> void:
	var n := maxi(1, ceili((s1 - s0) / 5.0))
	for i in n:
		var u0 := lerpf(s0, s1, float(i) / n)
		var u1 := lerpf(s0, s1, float(i + 1) / n)
		var b := solid(u0)
		b.pipe(p(u0, x, y), p(u1, x, y), radius, TEAL, true, 10)
		b.pipe(p(u0, x, y), p(u0 + 0.35, x, y), radius * 1.2, TEAL.darkened(0.3), true, 10)
		if i % 2 == 0 and ground < y:
			box(u0, x, (y + ground) * 0.5 - radius * 0.5, Vector3(0.3, y - ground, 0.3), IRON_DARK)
			box(u0, x, y - radius, Vector3(radius * 2.4, 0.2, 0.5), IRON_DARK)


# --- Cidade ao fundo e céu -------------------------------------------------------------------------

## Torre com janelas acesas, recuo no topo, faixa de neon e luz de aviso.
func tower(base: Vector3, size: Vector2, h: float, tint: Color) -> void:
	var yaw := rng.randf() * TAU
	var bx := Vector3(cos(yaw), 0, sin(yaw))
	var bz := Vector3(-sin(yaw), 0, cos(yaw))
	var b := _solid[chunk_at(base)]
	var y := 0.0
	for tier: Array in [[1.0, 0.68], [0.72, 0.24], [0.42, 0.08]]:
		var hx := bx * size.x * 0.5 * float(tier[0])
		var hz := bz * size.y * 0.5 * float(tier[0])
		var o := base + Vector3.UP * y
		var up := Vector3.UP * h * float(tier[1])
		var corners: Array[Vector3] = [o - hx - hz, o + hx - hz, o + hx + hz, o - hx + hz]
		for k in 4:
			var c0 := corners[k]
			var c1 := corners[(k + 1) % 4]
			_windows.quad(c0, c1, c1 + up, c0 + up, tint.darkened(0.12 * (k % 2)), false, Rect2(rng.randi() % 16 / 16.0, rng.randi() % 16 / 16.0, roundf(c0.distance_to(c1) / 3.0) / 16.0, roundf(up.y / 3.6) / 16.0))
		b.quad(corners[0] + up, corners[1] + up, corners[2] + up, corners[3] + up, Color(tint * 0.12, 1.0), false)
		y += up.y
	var tip := base + Vector3.UP * (h + 1.0)
	b.box(tip + Vector3.UP * 4.0, Basis.from_scale(Vector3(0.4, 5.0, 0.4)), Color(0.12, 0.12, 0.16), false)
	b.box(tip + Vector3.UP * 9.0, Basis.from_scale(Vector3(0.8, 0.8, 0.8)), Color(1.0, 0.15, 0.1), false)
	halo(tip + Vector3.UP * 9.0, 14.0, Color(1.0, 0.15, 0.1) * 0.6)
	if rng.randf() < 0.6:
		var col: Color = NEON[rng.randi() % NEON.size()]
		var e := base + (bx * size.x + bz * size.y) * 0.51
		var y0 := h * rng.randf_range(0.2, 0.35)
		var y1 := h * rng.randf_range(0.5, 0.67)
		b.beam(e + Vector3.UP * y0, e + Vector3.UP * y1, 1.1, 1.1, bx, col, false)
		halo(e + Vector3.UP * (y0 + y1) * 0.5, 12.0, col * 0.35, (y1 - y0) + 14.0)


## Um corpo de prédio só: quatro fachadas de janelas e o telhado. `along`: rumo da largura; `clean`: 0 a 1,
## quanto o telhado fica limpo.
func tower_box(base: Vector3, along: Vector3, size: Vector2, h: float, tint: Color, clean: float = 1.0) -> void:
	var bx := Vector3(along.x, 0, along.z).normalized()
	var bz := Vector3(-bx.z, 0, bx.x)
	var hx := bx * size.x * 0.5
	var hz := bz * size.y * 0.5
	var up := Vector3.UP * h
	var corners: Array[Vector3] = [base - hx - hz, base + hx - hz, base + hx + hz, base - hx + hz]
	for k in 4:
		var c0 := corners[k]
		var c1 := corners[(k + 1) % 4]
		_windows.quad(c0, c1, c1 + up, c0 + up, tint.darkened(0.12 * (k % 2)), false, Rect2(rng.randi() % 16 / 16.0, rng.randi() % 16 / 16.0, roundf(c0.distance_to(c1) / 3.0) / 16.0, roundf(h / 3.6) / 16.0))
	var b := _solid[chunk_at(base + up)]
	b.quad(corners[0] + up, corners[1] + up, corners[2] + up, corners[3] + up, CONCRETE * 0.4)
	if rng.randf() > clean:
		b.box(base + up + hx * 0.4 + Vector3.UP * 1.4, Basis(bx * 1.6, Vector3.UP * 1.4, bz * 1.6), CONCRETE * 0.6)
		b.beam(base + up - hx * 0.5, base + up - hx * 0.5 + Vector3.UP * 6.0, 0.18, 0.18, bx, IRON)


## Fila de carros voadores de `a` a `b`: lanternas vermelhas num sentido, faróis no outro.
func sky_lane(a: Vector3, b: Vector3, cars: int, speed: float) -> void:
	for k in cars:
		var back := k % 2 == 0
		var from := (b if back else a) + Vector3(0, rng.randf_range(-3, 3) + (4.0 if back else 0.0), 0)
		var path := (a - b) if back else (b - a)
		var dir := path.normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var size := rng.randf_range(0.8, 1.5)
		_traffic.append([from, Basis(side * size, Vector3.UP * size * 0.45, dir * size * 2.6), path, Color(0.13, 0.12, 0.17), rng.randf(), speed])
		var fi := _traffic.size() - 1
		for e: Array in [[1.0, Color(1.0, 0.9, 0.65)], [-1.0, Color(1.0, 0.16, 0.12)]]:
			_traffic.append([from + dir * size * 2.6 * float(e[0]), Basis(side * size * 0.95, Vector3.UP * size * 0.25, dir * 0.3), path, e[1], _traffic[fi][4], speed])


# --- Montagem --------------------------------------------------------------------------------------

## `shade(ponto, normal, cor)` pinta a luz do mapa; `look` é o acabamento dele.
func commit(host: Node3D, shade: Callable, look: Dictionary, halo_power: float = 1.0) -> void:
	for step in commit_steps(host, shade, look, halo_power):
		step.call()


## O mesmo em partes (ADR-99).
func commit_steps(host: Node3D, shade: Callable, look: Dictionary, halo_power: float = 1.0) -> Array[Callable]:
	var material := SceneLook.scenery(look)
	var steps: Array[Callable] = []
	for i in CHUNKS:
		steps.append(func() -> void: _add(host, _solid[i].commit(shade, 0.0, true), material, "Street%d" % i))
	steps.append_array([_commit_boards.bind(host, shade), _commit_crowd.bind(host, shade), _commit_effects.bind(host, halo_power)])
	return steps


func _commit_boards(host: Node3D, shade: Callable) -> void:
	_add(host, _fence.commit(shade, 0.4), SceneLook.picture(ArenaTextures.fence(), true), "Fence")
	_add(host, _banners.commit(shade, 0.4), SceneLook.picture(ArenaTextures.banner_atlas(), true), "StreetBanners")
	_add(host, _signs.commit(Callable()), SceneLook.picture(_atlas.texture), "Signs")
	_add(host, _shops.commit(Callable()), SceneLook.picture(ArenaTextures.shopfront()), "Shopfronts")
	_add(host, _windows.commit(Callable()), SceneLook.picture(ArenaTextures.windows()), "CityWindows")
	_add(host, _clock.commit(Callable()), SceneLook.picture(ArenaTextures.clock_face(), true), "Clocks")


func _commit_crowd(host: Node3D, shade: Callable) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/tracks/crowd.gdshader")
	for i in CHUNKS:
		var transforms: Array = _crowd[i][0]
		if transforms.is_empty():
			continue
		var colors := PackedColorArray()
		for k in transforms.size():
			var t: Transform3D = transforms[k]
			var l: Color = shade.call(t.origin + Vector3.UP * 1.2, t.basis.z, Color.WHITE)
			var coat: Color = _crowd[i][1][k]
			colors.append(Color(coat.r * l.r, coat.g * l.g, coat.b * l.b, minf((l.r + l.g + l.b) / 3.0 * 0.7, 1.0)))
		add_crowd(host, transforms, colors, material, "Crowd%d" % i)


func _commit_effects(host: Node3D, halo_power: float) -> void:
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	if not _halos.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for h: Array in _halos:
			for c: Vector2 in corners:
				st.set_color(h[2])
				st.set_uv(c * 0.5 + Vector2(0.5, 0.5))
				st.set_uv2(c * (h[1] as Vector2))
				st.add_vertex(h[0])
		var m := _shader(HALO_SHADER)
		m.set_shader_parameter("power", halo_power)
		_add(host, st.commit(), m, "Halos").extra_cull_margin = 60.0
	if not _screens.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: Array in _screens:
			var col: Color = q[3]
			col.a = q[4]
			for c: Vector2 in corners:
				st.set_color(col)
				st.set_uv(Vector2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5))
				st.set_uv2(Vector2(1.0, (q[2] as Vector3).length() / (q[1] as Vector3).length()))
				st.add_vertex((q[0] as Vector3) + (q[1] as Vector3) * c.x + (q[2] as Vector3) * c.y)
		_add(host, st.commit(), _shader(LED_SHADER), "Screens")
	if not _traffic.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t: Array in _traffic:
			var b: Basis = t[1]
			for f: Array in [[b.y, b.x, b.z], [-b.y, b.x, b.z], [b.x, b.z, b.y], [-b.x, b.z, b.y], [b.z, b.x, b.y], [-b.z, b.x, b.y]]:
				for c: Vector2 in corners:
					st.set_color(t[3])
					st.set_normal(t[2])
					st.set_uv(Vector2(t[4], t[5]))
					st.add_vertex((t[0] as Vector3) + (f[0] as Vector3) + (f[1] as Vector3) * c.x + (f[2] as Vector3) * c.y)
		_add(host, st.commit(), _shader(TRAFFIC_SHADER), "SkyTraffic").extra_cull_margin = 1500.0


func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(code)
	return m


func _add(host: Node3D, mesh: ArrayMesh, material: Material, node_name: String) -> MeshInstance3D:
	if mesh.get_surface_count() == 0:
		return null
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(node)
	return node
