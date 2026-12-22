extends Node3D
## O BREJO (ADR-66): o mapa do 3º ato. Não há concept art de pântano; ele leva a linguagem das
## artes originais (arena.webp, serra.webp) para um bosque alagado à noite:
## - aterro de asfalto velho e molhado sobre água preta, com guarda-corpo de madeira e postes de
##   luz de sódio (as poças de luz laranja da arte);
## - pórtico de aço vermelho atravessando a reta de largada, com os pendões do leão e do sol;
## - palafitas de torcida com janelas acesas;
## - ciprestes com raízes de escora e barba-de-velho pendurada, vaga-lumes;
## - AURORA BOREAL verde e violeta ondulando no céu estrelado.
## Escuro de verdade: o asfalto é iluminado de fato (material com luz) para os FARÓIS das motos
## aparecerem; o resto tem a luz pintada nos vértices (ADR-15), bem baixa.

const STEP := 4.0
const WATER_Y := -0.9
const LAMP_EVERY := 42.0
const LAMP_REACH := 15.0

const AMBIENT := Color(0.1, 0.11, 0.17)
const AURORA := Color(0.2, 0.55, 0.42)  ## luz verde de cima
const LAMP := Color(1.0, 0.55, 0.2)
const ASPHALT := Color(0.22, 0.22, 0.25)
const MUD := Color(0.18, 0.15, 0.12)
const WOOD := Color(0.36, 0.26, 0.18)
const BARK := Color(0.24, 0.2, 0.17)
const LEAF := Color(0.12, 0.2, 0.14)
const MOSS := Color(0.45, 0.5, 0.42)
const STEEL_RED := Color(0.82, 0.18, 0.13)
const WATER := Color(0.03, 0.06, 0.07)
const LINE := Color(0.9, 0.86, 0.7)
const WINDOW := Color(1.0, 0.72, 0.38)

var track: BrejoTrack
var rng := RandomNumberGenerator.new()
var follow: Node3D  ## quem os vaga-lumes acompanham
var _scenery := SceneryBatch.new()
var _far := SceneryBatch.new()
var _glow := SceneryBatch.new()
var _banners := SceneryBatch.new()
var _lamp_s: PackedFloat32Array = []  ## s dos postes (para as poças de luz)
var _fireflies: CPUParticles3D
var _spray: CPUParticles3D
var _aurora_mat: ShaderMaterial


func build(p_track: RingTrack) -> void:
	track = p_track as BrejoTrack
	rng.seed = 3301
	_place_lamps()
	_build_water()
	_build_banks()
	_build_rail()
	_build_lamps()
	_build_gantry()
	_build_huts()
	_build_trees()
	_build_markings()
	_build_floor()
	_build_puddles()
	_commit()
	_build_sky()
	_build_fireflies()


# --- Ambiente ----------------------------------------------------------------------------------

## Noite: fundo azul-quase-preto, névoa verde-escura baixa, lua fria e fraca. A aurora e as
## estrelas não pegam névoa (shader próprio).
static func make_environment(parent: Node) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.03, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.4, 0.5)
	env.ambient_light_energy = 0.32
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.09, 0.09)
	env.fog_density = 0.0085
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var moon := DirectionalLight3D.new()
	moon.name = "Aurora"
	moon.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	moon.light_color = Color(0.45, 0.85, 0.7)
	moon.light_energy = 0.16
	parent.add_child(moon)


func _p(s: float, x: float, y: float) -> Vector3:
	var w := track.to_world(s, x)
	return Vector3(w.x, y, w.z)


## Luz pintada: quase nada de ambiente, a aurora de cima e as poças laranja dos postes.
func shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var l := AMBIENT + AURORA * (maxf(0.0, n.y) * 0.55)
	l += LAMP * (lamp_glow(p) * 1.6)
	return Color(minf(base.r * l.r * 1.6, 1.0), minf(base.g * l.g * 1.6, 1.0), minf(base.b * l.b * 1.6, 1.0), base.a)


## 0 a 1: quanto um poste de sódio ilumina o ponto `p` (só os perto em s).
func lamp_glow(p: Vector3) -> float:
	var q := track.project(p)
	var best := 0.0
	var length := track.length()
	for ls in _lamp_s:
		var ds := absf(wrapf(q.x - ls, -length * 0.5, length * 0.5))
		if ds > LAMP_REACH + 6.0:
			continue
		var lamp := _p(ls, track.half_width - 0.5, 0.0)
		var d := Vector2(p.x - lamp.x, p.z - lamp.z).length()
		var k := clampf(1.0 - d / LAMP_REACH, 0.0, 1.0)
		best = maxf(best, k * k)
	return best


func _place_lamps() -> void:
	var s := 12.0
	while s < track.length() - 10.0:
		_lamp_s.append(s)
		s += LAMP_EVERY


# --- Água, margens e guarda-corpo ----------------------------------------------------------------

func _build_water() -> void:
	# Lâmina de água preta em anéis: some na névoa.
	var radii := [0.0, 60.0, 140.0, 260.0, 480.0, 900.0]
	var sectors := 24
	for r in radii.size() - 1:
		for k in sectors:
			var a0 := TAU * k / sectors
			var a1 := TAU * (k + 1) / sectors
			var r0: float = radii[r]
			var r1: float = radii[r + 1]
			var c := WATER.lerp(Color(0.04, 0.1, 0.09), rng.randf() * 0.5)
			_far.quad(Vector3(cos(a0) * r0, WATER_Y, sin(a0) * r0), Vector3(cos(a0) * r1, WATER_Y, sin(a0) * r1),
					Vector3(cos(a1) * r1, WATER_Y, sin(a1) * r1), Vector3(cos(a1) * r0, WATER_Y, sin(a1) * r0), c, false)
	# Vitórias-régias e juncos perto do aterro.
	for i in 260:
		var s := rng.randf() * track.length()
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var x := side * (track.half_width + rng.randf_range(4.0, 26.0))
		var c := _p(s, x, WATER_Y + 0.02)
		var r := rng.randf_range(0.3, 0.9)
		var a := rng.randf() * TAU
		if rng.randf() < 0.6:
			_scenery.quad(c + Vector3(cos(a), 0, sin(a)) * r, c + Vector3(cos(a + 1.6), 0, sin(a + 1.6)) * r,
					c + Vector3(cos(a + 3.2), 0, sin(a + 3.2)) * r, c + Vector3(cos(a + 4.8), 0, sin(a + 4.8)) * r,
					Color(0.16, 0.3, 0.16).darkened(rng.randf() * 0.3))
		else:
			for k in 3:
				var o := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				_scenery.beam(c + o, c + o + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(1.0, 1.8), rng.randf_range(-0.2, 0.2)),
						0.04, 0.04, Vector3.UP, Color(0.3, 0.34, 0.2))


func _build_banks() -> void:
	var length := track.length()
	var hw := track.half_width
	var top := track.bank_height
	# Margem de dentro: barro descendo até a água. Margem de fora: depois do guarda-corpo.
	_ribbon(0.0, length, Vector2(-hw, 0.0), Vector2(-hw - 1.2, -0.2), MUD.lightened(0.05))
	_ribbon(0.0, length, Vector2(-hw - 1.2, -0.2), Vector2(-hw - 4.5, WATER_Y - 0.1), MUD, 0.2)
	_ribbon(0.0, length, Vector2(hw, top), Vector2(hw + 1.4, top), MUD.lightened(0.05))
	_ribbon(0.0, length, Vector2(hw + 1.4, top), Vector2(hw + 6.0, WATER_Y - 0.1), MUD, 0.2)


func _build_rail() -> void:
	var length := track.length()
	var hw := track.half_width
	var top := track.bank_height
	var s := 0.0
	while s < length:
		# Postes de madeira tortos e duas tábuas.
		var lean := Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06))
		_scenery.beam(_p(s, hw + 0.3, top), _p(s, hw + 0.3, top + 1.1) + lean, 0.14, 0.14, track.tangent(s), WOOD.darkened(rng.randf() * 0.2))
		_scenery.beam(_p(s, -hw - 0.6, -0.1), _p(s, -hw - 0.6, 0.8) + lean, 0.12, 0.12, track.tangent(s), WOOD.darkened(0.15 + rng.randf() * 0.2))
		s += 4.0
	_ribbon(0.0, length, Vector2(hw + 0.3, top + 0.95), Vector2(hw + 0.3, top + 1.1), WOOD)
	_ribbon(0.0, length, Vector2(hw + 0.3, top + 0.5), Vector2(hw + 0.3, top + 0.62), WOOD.darkened(0.1))
	_ribbon(0.0, length, Vector2(-hw - 0.6, 0.66), Vector2(-hw - 0.6, 0.78), WOOD.darkened(0.15))


func _ribbon(s0: float, s1: float, a: Vector2, b: Vector2, color: Color, jitter: float = 0.0, target: SceneryBatch = null) -> void:
	var batch := target if target != null else _scenery
	var n := maxi(1, ceili((s1 - s0) / STEP))
	for i in n:
		var u0 := lerpf(s0, s1, float(i) / n)
		var u1 := lerpf(s0, s1, float(i + 1) / n)
		var c := color.darkened(rng.randf() * jitter) if jitter > 0.0 else color
		batch.quad(_p(u0, a.x, a.y), _p(u1, a.x, a.y), _p(u1, b.x, b.y), _p(u0, b.x, b.y), c)


# --- Postes, pórtico e palafitas -----------------------------------------------------------------

func _build_lamps() -> void:
	var hw := track.half_width
	var top := track.bank_height
	for s in _lamp_s:
		var base := _p(s, hw + 0.9, top)
		var head := _p(s, hw - 0.6, top + 6.2)
		_scenery.pipe(base, _p(s, hw + 0.9, top + 6.4), 0.1, Color(0.25, 0.24, 0.26))
		_scenery.beam(_p(s, hw + 0.9, top + 6.4), head, 0.1, 0.1, Vector3.UP, Color(0.25, 0.24, 0.26))
		_glow.box(head - Vector3.UP * 0.12, Basis.IDENTITY.scaled(Vector3(0.38, 0.1, 0.38)), Color(1.0, 0.72, 0.4), false)
		# Cone de luz na névoa: dois planos cruzados, aditivos (no `_glow` com alfa baixo não dá:
		# vai no céu, que é aditivo).
		_light_cones.append([head - Vector3.UP * 0.2, _p(s, hw - 1.6, 0.0)])


var _light_cones: Array = []


func _build_gantry() -> void:
	var hw := track.half_width
	for s: float in [6.0, track.straight * 0.5]:
		var y := 7.0
		# Duas torres de treliça vermelha e a viga com os pendões.
		for side: float in [-1.0, 1.0]:
			var x := side * (hw + 1.6)
			var foot := _p(s, x, -0.2 if side < 0.0 else track.bank_height)
			var top := _p(s, x, y + 1.0)
			for k in 4:
				var o := Vector3(0.45 if k % 2 == 0 else -0.45, 0, 0.45 if k < 2 else -0.45)
				_scenery.beam(foot + o, top + o, 0.14, 0.14, Vector3.FORWARD, STEEL_RED)
			var h := foot.y
			while h < y:
				_scenery.beam(Vector3(foot.x - 0.45, h, foot.z), Vector3(foot.x + 0.45, h + 1.0, foot.z), 0.08, 0.08, Vector3.UP, STEEL_RED.darkened(0.2))
				h += 1.0
		var a := _p(s, -hw - 1.6, y)
		var b := _p(s, hw + 1.6, y)
		_scenery.beam(a, b, 0.5, 0.8, Vector3.UP, STEEL_RED)
		_scenery.beam(a + Vector3.UP * 1.0, b + Vector3.UP * 1.0, 0.3, 0.3, Vector3.UP, STEEL_RED.darkened(0.15))
		var k := 0
		var x := -hw + 2.5
		while x < hw - 1.0:
			_banner(s, x, y - 0.4, 1.4, k % 2 == 0)
			k += 1
			x += 4.2
		# Lanternas no pórtico.
		for xl: float in [-hw + 0.5, -hw * 0.33, hw * 0.33, hw - 0.5]:
			_glow.box(_p(s, xl, y - 0.5), Basis.IDENTITY.scaled(Vector3(0.22, 0.3, 0.22)), WINDOW, false)


func _banner(s: float, x: float, top_y: float, width: float, lion: bool) -> void:
	var fwd := track.tangent(s)
	var right := track.outward(s)
	var c := _p(s, x, top_y)
	var h := width * 1.8
	var uv := Rect2(0.0, 0.0, 0.5, 1.0) if lion else Rect2(0.5, 0.0, 0.5, 1.0)
	_banners.quad(c - right * width * 0.5 - Vector3.UP * h, c + right * width * 0.5 - Vector3.UP * h,
			c + right * width * 0.5, c - right * width * 0.5, Color(0.9, 0.9, 0.9), true, uv, -fwd)


func _build_huts() -> void:
	var hw := track.half_width
	var st := track.section_starts()
	for s: float in [st[0] + 50.0, st[0] + 115.0, st[2] + 40.0, st[2] + 100.0, st[1] + track.arc_length() * 0.5]:
		var x := hw + 9.0
		var floor_y := 2.4
		var c := _p(s, x, floor_y)
		var fwd := track.tangent(s)
		var out := track.outward(s)
		# Palafitas.
		for k in 4:
			var o := fwd * (2.2 if k % 2 == 0 else -2.2) + out * (1.6 if k < 2 else -1.6)
			_scenery.beam(c + o + Vector3.UP * (WATER_Y - floor_y), c + o, 0.18, 0.18, fwd, WOOD.darkened(0.3))
		# Casa de tábuas, telhado de zinco, janelas acesas viradas para a pista.
		_scenery.box(c + Vector3.UP * 1.3, Basis(out * 1.8, Vector3.UP * 1.3, fwd * 2.6), WOOD.darkened(0.1))
		_scenery.box(c + Vector3.UP * 2.75, Basis(out * 2.1, Vector3.UP * 0.12, fwd * 2.9), Color(0.4, 0.42, 0.44))
		for w in 3:
			_glow.box(c - out * 1.82 + Vector3.UP * 1.5 + fwd * (-1.6 + 1.6 * w), Basis(out * 0.03, Vector3.UP * 0.4, fwd * 0.5), WINDOW, false)
		# Varanda com a torcida (silhuetas) e um pendão.
		_scenery.box(c - out * 2.6 + Vector3.UP * 0.05, Basis(out * 0.8, Vector3.UP * 0.08, fwd * 2.6), WOOD)
		for p in 4:
			var head := c - out * 2.7 + fwd * (-1.8 + 1.2 * p) + Vector3.UP * 1.2
			_scenery.box(head - Vector3.UP * 0.45, Basis(out * 0.18, Vector3.UP * 0.4, fwd * 0.2), Color(0.1, 0.1, 0.12))
			_scenery.box(head, Basis.IDENTITY.scaled(Vector3(0.12, 0.12, 0.12)), Color(0.14, 0.12, 0.12))


# --- Árvores -------------------------------------------------------------------------------------

func _build_trees() -> void:
	var length := track.length()
	var placed := 0
	var tries := 0
	while placed < 170 and tries < 2000:
		tries += 1
		var s := rng.randf() * length
		var side := -1.0 if rng.randf() < 0.45 else 1.0
		var x := side * (track.half_width + rng.randf_range(7.0, 70.0))
		var p := _p(s, x, WATER_Y)
		# Longe da pista (o miolo é o pântano entre as retas) e das palafitas.
		var q := track.project(p)
		if absf(q.y) < track.half_width + 6.0:
			continue
		_cypress(p, rng.randf_range(9.0, 18.0))
		placed += 1
	# Troncos mortos caídos na água.
	for i in 30:
		var s := rng.randf() * length
		var x := (-1.0 if rng.randf() < 0.5 else 1.0) * (track.half_width + rng.randf_range(5.0, 30.0))
		var a := _p(s, x, WATER_Y + 0.1)
		var b := a + Vector3(rng.randf_range(-4, 4), rng.randf_range(0.2, 1.2), rng.randf_range(-4, 4))
		_scenery.pipe(a, b, rng.randf_range(0.15, 0.3), BARK.darkened(0.3))


## Cipreste do brejo: raízes de escora, tronco que afina, copa em camadas chatas e barba-de-velho.
func _cypress(base: Vector3, h: float) -> void:
	var r := h * 0.035
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf() * 0.6
		var foot := base + Vector3(cos(a), 0, sin(a)) * r * 3.2
		_scenery.pipe(foot, base + Vector3.UP * h * 0.12, r * 0.45, BARK.darkened(0.2), true, 4)
	var top := base + Vector3(rng.randf_range(-0.6, 0.6), h, rng.randf_range(-0.6, 0.6))
	_scenery.pipe(base, base.lerp(top, 0.5), r, BARK, true, 5)
	_scenery.pipe(base.lerp(top, 0.5), top, r * 0.6, BARK.darkened(0.1), true, 5)
	for k in 4:
		var t := 0.55 + 0.13 * k
		var c := base.lerp(top, t) + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
		var w := h * (0.32 - 0.05 * k) * rng.randf_range(0.8, 1.2)
		var leaf := LEAF.darkened(rng.randf() * 0.3)
		_scenery.box(c, Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(w, h * 0.05, w * 0.8)), leaf)
		# Barba-de-velho pendurada da camada.
		for m in 3:
			var a := rng.randf() * TAU
			var o := c + Vector3(cos(a) * w * 0.7, -h * 0.04, sin(a) * w * 0.7)
			var len := rng.randf_range(1.2, 3.0)
			var side := Vector3(-sin(a), 0, cos(a)) * 0.25
			_scenery.quad(o - side, o + side, o + side * 0.3 - Vector3.UP * len, o - side * 0.3 - Vector3.UP * len,
					MOSS.darkened(rng.randf() * 0.3))


# --- Chão --------------------------------------------------------------------------------------

## Faixas pintadas, já gastas.
func _build_markings() -> void:
	var length := track.length()
	var s := 0.0
	while s < length - 3.0:
		if rng.randf() > 0.15:
			_scenery.quad(_p(s, -0.15, 0.03), _p(s + 3.0, -0.15, 0.03), _p(s + 3.0, 0.15, 0.03), _p(s, 0.15, 0.03), LINE.darkened(rng.randf() * 0.4))
		s += 8.0


## Asfalto com LUZ DE VERDADE (shader com luz): os faróis e os postes aparecem nele, e ele
## brilha molhado. A cor de base vai no vértice; a poça de luz dos postes, no alfa (vira brilho).
const FLOOR_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 lamp : source_color = vec3(1.0, 0.55, 0.2);
uniform float wet = 0.35;
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = lamp * COLOR.a * 0.55 + COLOR.rgb * 0.08;
	ROUGHNESS = wet;
	SPECULAR = 0.7;
}
"""


func _build_floor() -> void:
	var length := track.length()
	var segments := int(length / 2.0)
	var columns: Array[float] = []
	for j in 17:
		columns.append(lerpf(-track.half_width, track.half_width, j / 16.0))
	var noise := RandomNumberGenerator.new()
	noise.seed = 91
	var grid: Array[PackedVector3Array] = []
	var tint: Array[PackedColorArray] = []
	for i in segments + 1:
		var s := length * i / segments
		var row := PackedVector3Array()
		var crow := PackedColorArray()
		for x in columns:
			var p := track.to_world(s, x)
			var base := ASPHALT.darkened(noise.randf() * 0.25)
			if noise.randf() < 0.08:
				base = base.lerp(MUD, 0.6)  # remendos de barro
			row.append(p)
			crow.append(Color(base.r, base.g, base.b, lamp_glow(p)))
		grid.append(row)
		tint.append(crow)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for i in segments:
		for j in columns.size() - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var s := length * (i + corner.x) / segments
				verts.append(grid[i + corner.x][j + corner.y])
				colors.append(tint[i + corner.x][j + corner.y])
				normals.append(track.surface_normal(s, columns[j + corner.y]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Floor"
	node.mesh = mesh
	var shader := Shader.new()
	shader.code = FLOOR_SHADER
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("lamp", LAMP)
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Poças: espelho escuro com luz (reflete os faróis) e um verde de aurora.
const PUDDLE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform float time_scale = 1.0;
void fragment() {
	float ripple = sin((UV.x * 18.0 + UV.y * 7.0) + TIME * 2.0) * 0.5 + 0.5;
	ALBEDO = vec3(0.02, 0.04, 0.05);
	ROUGHNESS = 0.04 + ripple * 0.06;
	SPECULAR = 1.0;
	METALLIC = 0.2;
	EMISSION = vec3(0.05, 0.22, 0.16) * (0.4 + 0.6 * ripple * (1.0 - UV.y));
}
"""


func _build_puddles() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in track.puddles:
		var n := maxi(2, int(r.size.x / 2.0))
		for i in n:
			var u0 := r.position.x + r.size.x * i / n
			var u1 := r.position.x + r.size.x * (i + 1) / n
			var k0 := sin(PI * float(i) / n) * 0.5 + 0.5
			var k1 := sin(PI * float(i + 1) / n) * 0.5 + 0.5
			var mid := r.position.y + r.size.y * 0.5
			var a := _p(u0, mid - r.size.y * 0.5 * k0, 0.0) + Vector3.UP * (track.height(mid) + 0.035)
			var b := _p(u1, mid - r.size.y * 0.5 * k1, 0.0) + Vector3.UP * (track.height(mid) + 0.035)
			var c := _p(u1, mid + r.size.y * 0.5 * k1, 0.0) + Vector3.UP * (track.height(mid) + 0.035)
			var d := _p(u0, mid + r.size.y * 0.5 * k0, 0.0) + Vector3.UP * (track.height(mid) + 0.035)
			var v0 := float(i) / n
			var v1 := float(i + 1) / n
			for pair: Array in [[a, Vector2(0, v0)], [b, Vector2(0, v1)], [c, Vector2(1, v1)], [a, Vector2(0, v0)], [c, Vector2(1, v1)], [d, Vector2(1, v0)]]:
				st.set_normal(Vector3.UP)
				st.set_uv(pair[1])
				st.add_vertex(pair[0])
	var node := MeshInstance3D.new()
	node.name = "Puddles"
	node.mesh = st.commit()
	var shader := Shader.new()
	shader.code = PUDDLE_SHADER
	var m := ShaderMaterial.new()
	m.shader = shader
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Céu: estrelas, aurora e cones de luz ----------------------------------------------------------

const AURORA_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform float phase = 0.0;
varying float v_band;
void vertex() {
	float w = sin(UV.x * 9.0 + TIME * 0.35 + phase) * 18.0 + sin(UV.x * 23.0 - TIME * 0.6) * 6.0;
	VERTEX.xz += normalize(VERTEX.xz) * w * (0.3 + UV.y);
	v_band = UV.x;
}
void fragment() {
	float rays = 0.55 + 0.45 * sin(v_band * 140.0 + TIME * 1.3 + phase * 3.0) * sin(v_band * 37.0 - TIME * 0.7);
	float fade = smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.45, 1.0, UV.y));
	float ends = smoothstep(0.0, 0.12, v_band) * (1.0 - smoothstep(0.88, 1.0, v_band));
	vec3 green = vec3(0.15, 1.0, 0.55);
	vec3 violet = vec3(0.6, 0.25, 1.0);
	vec3 c = mix(green, violet, smoothstep(0.25, 0.9, UV.y));
	ALBEDO = c * rays * fade * ends * 0.75;
}
"""

const STAR_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""

const CONE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	ALBEDO = vec3(1.0, 0.6, 0.25) * (1.0 - UV.y) * 0.12;
}
"""


func _build_sky() -> void:
	# Estrelas: pontinhos numa cúpula longe.
	var stars := SurfaceTool.new()
	stars.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 700:
		var a := rng.randf() * TAU
		var e := asin(rng.randf_range(0.08, 1.0))
		var dir := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var c := dir * 900.0
		var sz := rng.randf_range(0.8, 2.2)
		var right := dir.cross(Vector3.UP).normalized() * sz
		var up := right.cross(dir).normalized() * sz
		var col := Color(0.8, 0.85, 1.0) * rng.randf_range(0.4, 1.0)
		for v in [c - right - up, c + right - up, c + right + up, c - right - up, c + right + up, c - right + up]:
			stars.set_color(col)
			stars.add_vertex(v)
	_add_shader_mesh(stars.commit(), STAR_SHADER, "Stars")
	# Aurora: cortinas em arco, altas e longe, que ondulam (shader).
	var shader := Shader.new()
	shader.code = AURORA_SHADER
	for k in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var center := rng.randf_range(0.0, TAU)
		var span := rng.randf_range(1.2, 2.0)
		var radius := rng.randf_range(420.0, 640.0)
		var bottom := rng.randf_range(110.0, 170.0)
		var height := rng.randf_range(160.0, 260.0)
		var n := 64
		for i in n:
			var t0 := float(i) / n
			var t1 := float(i + 1) / n
			var a0 := center + (t0 - 0.5) * span
			var a1 := center + (t1 - 0.5) * span
			var p0 := Vector3(cos(a0) * radius, bottom, sin(a0) * radius)
			var p1 := Vector3(cos(a1) * radius, bottom, sin(a1) * radius)
			var q0 := p0 * 1.08 + Vector3.UP * height
			var q1 := p1 * 1.08 + Vector3.UP * height
			q0.y = bottom + height
			q1.y = bottom + height
			for pair: Array in [[p0, Vector2(t0, 0)], [p1, Vector2(t1, 0)], [q1, Vector2(t1, 1)], [p0, Vector2(t0, 0)], [q1, Vector2(t1, 1)], [q0, Vector2(t0, 1)]]:
				st.set_uv(pair[1])
				st.add_vertex(pair[0])
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("phase", k * 1.7)
		var node := MeshInstance3D.new()
		node.name = "Aurora%d" % k
		node.mesh = st.commit()
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 400.0
		add_child(node)
	# Cones de luz dos postes na névoa.
	var cones := SurfaceTool.new()
	cones.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Array in _light_cones:
		var top: Vector3 = c[0]
		var ground: Vector3 = c[1]
		for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var w := axis * 3.2
			for pair: Array in [[top, Vector2(0.5, 0)], [ground - w, Vector2(0, 1)], [ground + w, Vector2(1, 1)]]:
				cones.set_uv(pair[1])
				cones.add_vertex(pair[0])
	_add_shader_mesh(cones.commit(), CONE_SHADER, "LightCones")


func _add_shader_mesh(mesh: ArrayMesh, code: String, node_name: String) -> void:
	var shader := Shader.new()
	shader.code = code
	var m := ShaderMaterial.new()
	m.shader = shader
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 500.0
	add_child(node)


# --- Vaga-lumes e respingo ------------------------------------------------------------------------

## Pontinho que brilha (borda suave) e encara a câmera; perto demais da câmera some, para
## não virar um borrão na sua cara.
const FIREFLY_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float near = smoothstep(2.0, 5.0, -VERTEX.z);
	ALBEDO = vec3(0.75, 1.0, 0.3) * COLOR.rgb * pow(max(0.0, 1.0 - d), 2.0) * near * 1.5;
}
"""


func _build_fireflies() -> void:
	_fireflies = CPUParticles3D.new()
	_fireflies.name = "Fireflies"
	_fireflies.amount = 120
	_fireflies.lifetime = 5.0
	_fireflies.preprocess = 5.0
	_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies.emission_box_extents = Vector3(40.0, 3.0, 40.0)
	_fireflies.direction = Vector3.UP
	_fireflies.spread = 180.0
	_fireflies.initial_velocity_min = 0.1
	_fireflies.initial_velocity_max = 0.5
	_fireflies.gravity = Vector3.ZERO
	_fireflies.local_coords = false
	# Pisca: acende, apaga quase, acende de novo e some (no COLOR, que o shader usa).
	var blink := Gradient.new()
	blink.offsets = PackedFloat32Array([0.0, 0.3, 0.6, 0.8, 1.0])
	blink.colors = PackedColorArray([Color.BLACK, Color.WHITE, Color(0.15, 0.15, 0.15), Color.WHITE, Color.BLACK])
	_fireflies.color_ramp = blink
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	var glow := Shader.new()
	glow.code = FIREFLY_SHADER
	var m := ShaderMaterial.new()
	m.shader = glow
	quad.material = m
	_fireflies.mesh = quad
	add_child(_fireflies)
	_spray = CPUParticles3D.new()
	_spray.name = "Spray"
	_spray.amount = 60
	_spray.lifetime = 0.5
	_spray.emitting = false
	_spray.local_coords = false
	_spray.direction = Vector3(0, 1, 0.6)
	_spray.spread = 35.0
	_spray.initial_velocity_min = 3.0
	_spray.initial_velocity_max = 6.0
	_spray.gravity = Vector3(0, -12, 0)
	var drop := QuadMesh.new()
	drop.size = Vector2(0.08, 0.08)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.albedo_color = Color(0.55, 0.75, 0.75)
	drop.material = dm
	_spray.mesh = drop
	add_child(_spray)


## Respingo atrás da moto do jogador na água (a sessão avisa a cada tick).
func set_splash(on: bool) -> void:
	if _spray != null:
		_spray.emitting = on


func _process(_delta: float) -> void:
	if follow != null and is_instance_valid(follow):
		_fireflies.global_position = follow.global_position + Vector3.UP * 1.5
		var back := follow.global_transform.basis.z
		_spray.global_position = follow.global_position + back * 1.0 + Vector3.UP * 0.2
		_spray.direction = back * 0.6 + Vector3.UP


# --- Montagem ----------------------------------------------------------------------------------

func _commit() -> void:
	var lit := shade
	_add(_scenery.commit(lit, 0.15), _material(), "Scenery")
	_add(_far.commit(lit, 0.0), _material(), "Far")
	_add(_glow.commit(Callable()), _material(), "Glow")
	_add(_banners.commit(lit, 0.15), _material(ArenaTextures.banner_atlas(), true), "Banners")


func _material(texture: Texture2D = null, scissor: bool = false) -> StandardMaterial3D:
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
