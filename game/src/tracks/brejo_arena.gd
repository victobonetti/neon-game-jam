extends Node3D
## O BREJO (ADR-67; sucata, LED e neon no ADR-70): o mapa do 3º ato. Não há concept art de pântano; ele leva a linguagem das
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

const AMBIENT := Color(0.62, 0.68, 0.74)  ## ADR-83: hora azul, não mais noite fechada
const AURORA := Color(0.2, 0.55, 0.42)  ## luz verde de cima
const LAMP := Color(1.0, 0.55, 0.2)
const ASPHALT := Color(0.72, 0.71, 0.72)
const MUD := Color(0.36, 0.33, 0.3)
const WOOD := Color(0.5, 0.42, 0.35)
const BARK := Color(0.42, 0.38, 0.35)
const LEAF := Color(0.28, 0.42, 0.34)
const MOSS := Color(0.45, 0.5, 0.42)
const STEEL_RED := Color(0.82, 0.18, 0.13)
const WATER := Color(0.42, 0.56, 0.6)
const LINE := Color(0.9, 0.86, 0.7)
## Acabamento (ADR-83): madeira, lata e folhas desbotadas pela névoa verde-azulada.
const LOOK := {"pale": 0.42, "lift": 0.26, "veil": Vector3(0.75, 0.85, 0.87), "grain": 0.2, "gain": 1.1}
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
	_build_junk()
	_build_screens()
	_build_track_panels()
	_build_hut_neon()
	_build_trees()
	_build_markings()
	_build_floor()
	_build_puddles()
	_commit()
	_commit_cyber()
	_build_sky()
	_build_fireflies()


# --- Ambiente ----------------------------------------------------------------------------------

## Hora azul (ADR-83): céu e névoa verde-azulados e claros, luz fria e macia. A aurora e as
## estrelas não pegam névoa (shader próprio).
static func make_environment(parent: Node) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.58, 0.71, 0.77)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.74, 0.8)
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.72, 0.77)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	SceneLook.reflect_sky(env, Color(0.45, 0.6, 0.7), Color(0.75, 0.86, 0.88), Color(0.2, 0.28, 0.3))
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var moon := DirectionalLight3D.new()
	moon.name = "Aurora"
	moon.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	moon.light_color = Color(0.78, 0.95, 0.95)
	moon.light_energy = 0.85
	parent.add_child(moon)


func _p(s: float, x: float, y: float) -> Vector3:
	var w := track.to_world(s, x)
	return Vector3(w.x, y, w.z)


## Luz pintada: quase nada de ambiente, a aurora de cima e as poças laranja dos postes.
func shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var l := AMBIENT + AURORA * (maxf(0.0, n.y) * 0.55)
	l += LAMP * (lamp_glow(p) * 0.9)
	l += sign_glow(p)  # telas de LED e neon (ADR-70)
	return Color(minf(base.r * l.r * 1.25, 1.0), minf(base.g * l.g * 1.25, 1.0), minf(base.b * l.b * 1.25, 1.0), base.a)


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
			var c := WATER.lerp(Color(0.5, 0.65, 0.65), rng.randf() * 0.5)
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
		_hut_s.append(s)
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


# --- Sucata cyberpunk (ADR-70) -------------------------------------------------------------------
## O brejo é o quintal da cidade: contêineres e carros afundados, canos e tambores enferrujados,
## torres de antena com luz de aviso, cabos caídos, outdoors de LED quebrados e neon queimado.

const RUST := Color(0.46, 0.22, 0.1)
const RUST_DARK := Color(0.26, 0.13, 0.07)
const PATINA := Color(0.2, 0.36, 0.33)
const CONTAINER_PAINT: Array[Color] = [Color(0.55, 0.16, 0.12), Color(0.16, 0.3, 0.45), Color(0.55, 0.42, 0.14), Color(0.22, 0.4, 0.26)]
const NEON: Array[Color] = [Color(1.0, 0.2, 0.65), Color(0.15, 0.95, 1.0), Color(0.75, 0.3, 1.0), Color(1.0, 0.55, 0.1)]
const SIGN_REACH := 22.0

var _junk := SceneryBatch.new()
var _hut_s: PackedFloat32Array = []
## Telas de LED: centro, direita (meia largura), cima (meia altura), cor, semente. Viram uma
## malha só com o shader de LED.
var _screens: Array = []
## Neon e luzes que piscam: caixa + cor + fase (0 = acesa fixa; > 0 = falhando).
var _flickers: Array = []
## Brilho que as telas jogam no cenário (luz pintada): [posição, cor].
var _signs: Array = []


## Ponto na água longe da pista e das palafitas. `side` −1 dentro, +1 fora.
func _spot(side: float, near: float, far: float) -> Vector3:
	for attempt in 30:
		var s := rng.randf() * track.length()
		var x := side * (track.half_width + rng.randf_range(near, far))
		var p := _p(s, x, WATER_Y)
		if absf(track.project(p).y) < track.half_width + near * 0.8:
			continue
		var ok := true
		for hs in _hut_s:
			if absf(wrapf(s - hs, -track.length() * 0.5, track.length() * 0.5)) < 10.0 and side > 0.0:
				ok = false
		if ok:
			return p
	return Vector3.INF


func _build_junk() -> void:
	# Contêineres meio afundados e tortos, com nervuras e ferrugem escorrendo.
	for i in 30:
		var p := _spot(-1.0 if i % 3 != 0 else 1.0, 3.5 if i < 12 else 8.0, 18.0 if i < 12 else 45.0)
		if p == Vector3.INF:
			continue
		var paint: Color = CONTAINER_PAINT[rng.randi() % CONTAINER_PAINT.size()].lerp(RUST, rng.randf_range(0.2, 0.7))
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.35, 0.35)))
		var c := p + Vector3.UP * rng.randf_range(-0.2, 0.9)
		_junk.box(c, basis * Basis.from_scale(Vector3(1.2, 1.3, 3.0)), paint)
		for k in 7:
			var z := -2.6 + 0.87 * k
			_junk.box(c + basis * Vector3(0, 0, z), basis * Basis.from_scale(Vector3(1.24, 1.32, 0.06)), paint.darkened(0.35))
		_junk.box(c + basis * Vector3(1.21, -0.2, rng.randf_range(-2.0, 2.0)), basis * Basis.from_scale(Vector3(0.02, 0.9, 0.5)), RUST_DARK)
		if i % 4 == 0:  # um adesivo de neon ainda aceso, ou quase
			_flicker_box(c + basis * Vector3(1.23, 0.4, 0.0), basis * Basis.from_scale(Vector3(0.03, 0.08, 1.6)), NEON[i % NEON.size()], 0.6 if i % 8 == 0 else 0.0)
	# Carcaças de carro: casco, cabine amassada, rodas sumidas, um farol ainda piscando.
	for i in 14:
		var p := _spot(-1.0 if i % 2 == 0 else 1.0, 3.0, 16.0)
		if p == Vector3.INF:
			continue
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.5, 0.5) if i % 3 == 0 else 0.0))
		var c := p + Vector3.UP * 0.45
		var body := Color(0.3, 0.32, 0.36).lerp(RUST, rng.randf_range(0.3, 0.8))
		_junk.box(c, basis * Basis.from_scale(Vector3(0.9, 0.35, 2.1)), body)
		_junk.box(c + basis * Vector3(0, 0.5, 0.25), basis * Basis.from_scale(Vector3(0.78, 0.25, 0.95)), body.darkened(0.25))
		if i % 3 == 0:
			_flicker_box(c + basis * Vector3(0.55, 0.05, -2.12), basis * Basis.from_scale(Vector3(0.14, 0.08, 0.04)), Color(0.9, 1.0, 1.0), 0.8)
	# Tambores e canos saindo da água.
	for i in 40:
		var p := _spot(-1.0 if rng.randf() < 0.6 else 1.0, 4.0, 35.0)
		if p == Vector3.INF:
			continue
		if i % 2 == 0:
			var tilt := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			var col := [RUST, PATINA, Color(0.6, 0.45, 0.1).lerp(RUST, 0.5)][i % 3] as Color
			_junk.pipe(p + Vector3.UP * 0.3, p + Vector3.UP * 1.2 + tilt, 0.32, col, true, 7)
			_junk.pipe(p + Vector3.UP * 0.75 + tilt * 0.5, p + Vector3.UP * 0.8 + tilt * 0.5, 0.34, col.darkened(0.4), true, 7)
		else:
			var a := p + Vector3.UP * rng.randf_range(-0.3, 0.3)
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.2), rng.randf_range(-1, 1)).normalized()
			var b := a + dir * rng.randf_range(2.0, 6.0)
			_junk.pipe(a, b, rng.randf_range(0.18, 0.45), RUST.darkened(rng.randf() * 0.4), true, 6)
			_junk.pipe(b - dir * 0.05, b + dir * 0.12, rng.randf_range(0.5, 0.6), RUST_DARK, true, 6)  # flange
	# Torres de antena enferrujadas com luz vermelha de aviso piscando.
	for i in 5:
		var p := _spot(-1.0 if i % 2 == 0 else 1.0, 25.0, 70.0)
		if p == Vector3.INF:
			continue
		var h := rng.randf_range(22.0, 34.0)
		var lean := Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
		var legs: Array[Vector3] = [Vector3(-1.2, 0, -1.2), Vector3(1.2, 0, -1.2), Vector3(1.2, 0, 1.2), Vector3(-1.2, 0, 1.2)]
		var top := p + Vector3.UP * h + lean
		for k in 4:
			_junk.beam(p + legs[k], top + legs[k] * 0.2, 0.14, 0.14, Vector3.UP, RUST)
		var y := 2.0
		while y < h - 2.0:
			var t := y / h
			for k in 4:
				var a := p.lerp(top, t) + legs[k] * lerpf(1.0, 0.2, t)
				var b := p.lerp(top, t + 2.5 / h) + legs[(k + 1) % 4] * lerpf(1.0, 0.2, t + 2.5 / h)
				_junk.beam(a, b, 0.06, 0.06, Vector3.UP, RUST_DARK)
			y += 2.5
		_junk.box(top + Vector3.UP * 0.8, Basis.from_scale(Vector3(0.9, 0.06, 0.9)), RUST_DARK)  # pratos
		_junk.pipe(top, top + Vector3.UP * 3.5, 0.06, RUST_DARK)
		_flicker_box(top + Vector3.UP * 3.6, Basis.from_scale(Vector3(0.28, 0.28, 0.28)), Color(1.0, 0.1, 0.08), 0.15)
		_flicker_box(p.lerp(top, 0.5) + Vector3.UP * 0.3, Basis.from_scale(Vector3(0.2, 0.2, 0.2)), Color(1.0, 0.1, 0.08), 0.35)
	# Cabos caídos entre os postes de luz: catenária baixa, alguns arrebentados até a água.
	for i in _lamp_s.size():
		var s0 := _lamp_s[i]
		var s1 := _lamp_s[(i + 1) % _lamp_s.size()]
		if i % 3 == 2:
			_cable(_p(s0, track.half_width + 0.9, track.bank_height + 6.0), _p(s0 + 6.0, track.half_width + 5.0, WATER_Y), 0.5)
			continue
		if absf(s1 - s0) > LAMP_EVERY * 1.5:
			continue
		_cable(_p(s0, track.half_width + 0.9, track.bank_height + 5.9), _p(s1, track.half_width + 0.9, track.bank_height + 5.9), 2.2)
	# Barreira de aço enferrujada por dentro, emendada no guarda-corpo de madeira.
	var s := 0.0
	while s < track.length():
		if rng.randf() < 0.55:
			_ribbon(s, s + 8.0, Vector2(-track.half_width - 0.5, 0.35), Vector2(-track.half_width - 0.5, 0.62), RUST.lerp(Color(0.45, 0.45, 0.48), rng.randf() * 0.5), 0.3, _junk)
		s += 8.0


## Ferrugem e tinta precisam aparecer no escuro: um pouco mais de luz que o resto.
func _junk_shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var c := shade(p, n, base)
	return Color(minf(c.r + base.r * 0.3, 1.0), minf(c.g + base.g * 0.3, 1.0), minf(c.b + base.b * 0.3, 1.0), base.a)


## Painéis de LED pequenos na beira da pista, em postes enferrujados, virados para quem vem.
## Uns pendurados tortos por uma corrente só, uns quase apagados.
func _build_track_panels() -> void:
	var s := 18.0
	var k := 0
	while s < track.length() - 10.0:
		var side := -1.0 if k % 2 == 0 else 1.0
		var hw := track.half_width
		var x := side * (hw + 1.6)
		var ground := 0.0 if side < 0.0 else track.bank_height
		var fwd := track.tangent(s)
		var out := track.outward(s)
		# Virado para quem chega (no sentido de s) e um pouco para dentro da pista.
		var face := (-fwd * 0.75 - out * side * 0.65).normalized()
		var right := face.cross(Vector3.UP).normalized()
		var base := _p(s, x, ground)
		var top := base + Vector3.UP * 3.0
		_junk.beam(base, top, 0.12, 0.12, fwd, RUST)
		var center := top - Vector3.UP * 0.2 + face * 0.2
		var r := right * 1.4
		var u := Vector3.UP * 0.7
		if k % 3 == 1:  # pendurado torto
			var tilt := rng.randf_range(0.3, 0.6) * (1.0 if rng.randf() < 0.5 else -1.0)
			r = r.rotated(face, tilt)
			u = u.rotated(face, tilt)
			center -= Vector3.UP * 0.5
			_cable(top + right * 1.2, center + r + u, 0.05)
		else:
			_junk.beam(top - right * 1.5, top + right * 1.5, 0.08, 0.08, Vector3.UP, RUST_DARK)
		_junk.box(center - face * 0.08, Basis(r * 1.06, u * 1.12, face * 0.06), Color(0.1, 0.1, 0.11))
		_screens.append([center, r, u, NEON[(k + 2) % NEON.size()], fmod(0.13 + k * 0.071, 1.0)])
		_signs.append([center + face * 1.5, NEON[(k + 2) % NEON.size()] * 0.35])
		s += 52.0
		k += 1


func _cable(a: Vector3, b: Vector3, sag: float) -> void:
	var n := 8
	var prev := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		_junk.pipe(prev, p, 0.03, Color(0.06, 0.06, 0.07), false, 4)
		prev = p


## Outdoors de LED em torres de aço enferrujado, de frente para a pista; um caído na água.
func _build_screens() -> void:
	var st := track.section_starts()
	var spots := [[st[0] + 75.0, 1.0], [st[2] + 70.0, 1.0], [st[1] + track.arc_length() * 0.25, -1.0],
			[st[3] + track.arc_length() * 0.75, -1.0], [st[0] + 20.0, -1.0], [st[2] + 135.0, -1.0]]
	for i in spots.size():
		var s: float = spots[i][0]
		var side: float = spots[i][1]
		var x := side * (track.half_width + 13.0)
		var fwd := track.tangent(s)
		var face := -track.outward(s) * side  # de frente para a pista
		var w := rng.randf_range(4.5, 6.5)
		var h := w * 0.5
		var base := _p(s, x, WATER_Y)
		var center := base + Vector3.UP * rng.randf_range(9.0, 12.0)
		var tilt := rng.randf_range(-0.08, 0.08)
		var right := fwd.rotated(face, tilt) * w
		var up := Vector3.UP.rotated(face, tilt) * h
		# Torre: duas colunas, passarela e moldura.
		for k: float in [-0.6, 0.6]:
			_junk.beam(base + fwd * w * k, center - up + fwd * w * k - face * 0.5, 0.35, 0.35, face, RUST)
		_junk.box(center - up - Vector3.UP * 0.3 - face * 0.4, Basis(fwd * w * 1.05, Vector3.UP * 0.08, face * 0.7), RUST_DARK)
		_junk.box(center - face * 0.25, Basis(fwd * (w + 0.35), Vector3.UP * (h + 0.35), face * 0.2), Color(0.12, 0.12, 0.13))
		_screens.append([center + face * 0.02, right, up, NEON[i % NEON.size()], float(i) / spots.size() + 0.05])
		_signs.append([center + face * 3.0, NEON[i % NEON.size()]])
		_reflections.append([center, face, w, NEON[i % NEON.size()]])
	# Um outdoor tombado, meio afundado e ainda falhando.
	var p := _spot(-1.0, 18.0, 30.0)
	if p != Vector3.INF:
		var b := Basis.from_euler(Vector3(-1.1, rng.randf() * TAU, 0.2))
		var c := p + Vector3.UP * 1.2
		_junk.box(c - b.z * 0.25, Basis(b.x * 5.3, b.y * 2.8, b.z * 0.2), Color(0.12, 0.12, 0.13))
		_screens.append([c + b.z * 0.02, b.x * 5.0, b.y * 2.5, NEON[1], 0.93])
		_signs.append([c + b.z * 2.0, NEON[1]])
	# Letreiros de LED nos pórticos vermelhos (faixa corrida por cima da pista).
	for gs: float in [6.0, track.straight * 0.5]:
		var c := _p(gs, 0.0, 8.7)
		var fwd := track.tangent(gs)
		var right := track.outward(gs) * 5.0
		_screens.append([c - fwd * 0.3, right, Vector3.UP * 0.55, NEON[3], 0.71])
		_screens.append([c + fwd * 0.3, -right, Vector3.UP * 0.55, NEON[0], 0.37])


## Neon nas palafitas: letreiros de bar, um aceso, outro morrendo.
func _build_hut_neon() -> void:
	for i in _hut_s.size():
		var s := _hut_s[i]
		var c := _p(s, track.half_width + 9.0, 2.4)
		var fwd := track.tangent(s)
		var out := track.outward(s)
		var col: Color = NEON[(i + 1) % NEON.size()]
		var phase := 0.0 if i % 2 == 0 else 0.55
		var front := c - out * 1.86 + Vector3.UP * 2.35
		_flicker_box(front, Basis(out * 0.03, Vector3.UP * 0.05, fwd * 1.6), col, phase)
		_flicker_box(front - Vector3.UP * 0.35, Basis(out * 0.03, Vector3.UP * 0.05, fwd * 1.6), col, phase)
		for k in 4:
			_flicker_box(front + fwd * (-1.2 + 0.8 * k) - Vector3.UP * 0.17, Basis(out * 0.03, Vector3.UP * 0.12, fwd * 0.05), col, phase)
		# Telhado de zinco enferrujado por cima do original e um ar-condicionado velho.
		_junk.box(c + Vector3.UP * 2.9 + fwd * 0.6, Basis(out * 1.4, Vector3.UP * 0.05, fwd * 1.2), RUST)
		_junk.box(c + out * 1.95 + Vector3.UP * 1.6, Basis(out * 0.3, Vector3.UP * 0.35, fwd * 0.45), Color(0.4, 0.4, 0.38).lerp(RUST, 0.5))
		_signs.append([front - out * 2.0, col * 0.6])


func _flicker_box(center: Vector3, basis: Basis, color: Color, phase: float) -> void:
	_flickers.append([center, basis, color, phase])


## 0 a 1 por cor: quanto as telas e o neon pintam o ponto.
func sign_glow(p: Vector3) -> Color:
	var out := Color(0, 0, 0)
	for sg: Array in _signs:
		var d := p.distance_to(sg[0])
		if d < SIGN_REACH:
			var k := 1.0 - d / SIGN_REACH
			out += (sg[1] as Color) * (k * k * 0.9)
	return out


const LED_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying vec4 v_col;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { v_col = COLOR; }
void fragment() {
	float seed = v_col.a * 91.0;
	float t = TIME;
	vec2 grid = vec2(64.0, 32.0) * vec2(1.0, UV2.y);
	vec2 uv = UV;
	// Falha: uma faixa da tela escorrega de lado de vez em quando.
	float glitch = step(0.93, hash(vec2(floor(t * 7.0), seed)));
	float band = step(abs(uv.y - hash(vec2(floor(t * 7.0), seed + 1.0))), 0.08);
	uv.x = fract(uv.x + glitch * band * 0.2);
	vec2 cell = floor(uv * grid);
	vec2 f = fract(uv * grid);
	float led = smoothstep(0.55, 0.25, length(f - 0.5));
	// Conteúdo: letreiro correndo em blocos + um anel pulsando (logo).
	float scroll = floor(cell.x + t * 9.0 + seed * 13.0);
	float rowband = step(0.3, fract(cell.y / 7.0 + 0.1));
	float glyph = step(0.5, hash(vec2(floor(scroll / 1.0), floor(cell.y / 2.0) + seed))) * rowband;
	vec2 c = (uv - vec2(0.2 + 0.6 * hash(vec2(seed, 3.0)), 0.5)) * vec2(2.0, 1.0);
	float ring = smoothstep(0.06, 0.0, abs(length(c) - 0.25 - 0.06 * sin(t * 3.0 + seed)));
	float mode = step(0.5, hash(vec2(floor(t * 0.25), seed)));
	float content = max(glyph * (0.5 + 0.5 * mode), ring * (1.0 - mode * 0.6));
	// Quebrada: blocos inteiros mortos, pixels mortos, rachadura e a tela piscando.
	float dead = step(hash(floor(uv * vec2(5.0, 3.0)) + seed * 3.1), 0.2);
	float px = step(0.06, hash(cell + seed));
	float crack = smoothstep(0.015, 0.0, abs(uv.y - 0.5 - 0.35 * sin(uv.x * 6.0 + seed) * hash(vec2(seed, 9.0))));
	float flick = 0.35 + 0.65 * step(0.12, hash(vec2(floor(t * 14.0), seed)));
	vec3 col = v_col.rgb * content * led * px * (1.0 - dead) * flick;
	col += v_col.rgb * glitch * band * hash(cell + floor(t * 20.0)) * 0.8;
	col = mix(col, vec3(0.0), crack);
	ALBEDO = col * 1.5 + vec3(0.012, 0.014, 0.02) * led;
}
"""

const FLICKER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float phase = COLOR.a;
	float on = 1.0;
	if (phase > 0.01) {
		// Falhando: apaga em pulsos irregulares; as luzes de aviso só piscam devagar.
		float rate = phase < 0.4 ? 1.2 : 9.0 + phase * 10.0;
		on = phase < 0.4 ? step(0.5, fract(TIME * rate + phase * 7.0)) : step(0.3, hash(vec2(floor(TIME * rate), phase * 50.0)));
	}
	ALBEDO = COLOR.rgb * mix(0.08, 1.6, on);
}
"""

const REFLECT_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	float wave = 0.6 + 0.4 * sin(UV.y * 40.0 - TIME * 3.0 + UV.x * 5.0);
	float edge = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x);
	ALBEDO = COLOR.rgb * (1.0 - UV.y) * edge * wave * 0.35;
}
"""

var _reflections: Array = []


func _commit_cyber() -> void:
	_add(_junk.commit(_junk_shade, 0.0, true), SceneLook.scenery(LOOK), "Junk")
	# Telas de LED (uma malha). UV2.y = proporção da tela para os LEDs ficarem redondos.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sc: Array in _screens:
		var c: Vector3 = sc[0]
		var r: Vector3 = sc[1]
		var u: Vector3 = sc[2]
		var col: Color = sc[3]
		col.a = sc[4]
		var aspect := u.length() / maxf(0.01, r.length())
		var corners := [[c - r - u, Vector2(0, 1)], [c + r - u, Vector2(1, 1)], [c + r + u, Vector2(1, 0)], [c - r + u, Vector2(0, 0)]]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_uv(corners[idx][1])
			st.set_uv2(Vector2(1.0, aspect))
			st.add_vertex(corners[idx][0])
	if not _screens.is_empty():
		_add_shader_mesh(st.commit(), LED_SHADER, "LedScreens")
	# Neon e luzes que falham (uma malha).
	var fl := SurfaceTool.new()
	fl.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in _flickers:
		var col: Color = f[2]
		col.a = f[3]
		_st_box(fl, f[0], f[1], col)
	if not _flickers.is_empty():
		_add_shader_mesh(fl.commit(), FLICKER_SHADER, "Neon")
	# Reflexo colorido das telas na água.
	var rf := SurfaceTool.new()
	rf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Array in _reflections:
		var c: Vector3 = r[0]
		var face: Vector3 = r[1]
		var w: float = r[2]
		var side := face.cross(Vector3.UP).normalized() * w * 0.9
		var o := Vector3(c.x, WATER_Y + 0.03, c.z)
		var corners := [[o - side, Vector2(0, 0)], [o + side, Vector2(1, 0)], [o + side + face * 14.0, Vector2(1, 1)], [o - side + face * 14.0, Vector2(0, 1)]]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			rf.set_color(r[3])
			rf.set_uv(corners[idx][1])
			rf.add_vertex(corners[idx][0])
	if not _reflections.is_empty():
		_add_shader_mesh(rf.commit(), REFLECT_SHADER, "Reflections")


static func _st_box(st: SurfaceTool, c: Vector3, b: Basis, color: Color) -> void:
	var x := b.x
	var y := b.y
	var z := b.z
	var faces := [[c + y, x, -z], [c - y, x, z], [c + x, -z, y], [c - x, z, y], [c + z, x, y], [c - z, -x, y]]
	for f: Array in faces:
		var o: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		for p: Vector3 in [o - u - v, o + u - v, o + u + v, o - u - v, o + u + v, o - u + v]:
			st.set_color(color)
			st.add_vertex(p)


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
		_scenery.pad(c, w, w * 0.8, h * 0.075, rng.randf() * TAU, leaf)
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
uniform float wet = 0.5;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float fine = texture(detail_tex, world_pos.xz * 0.6).r;
	vec4 wide = texture(detail_tex, world_pos.xz * 0.045);
	ALBEDO = COLOR.rgb * (1.0 + (fine - 0.5) * 0.3 + (wide.g - 0.5) * 0.5);
	EMISSION = lamp * COLOR.a * 0.22 + ALBEDO * 0.3;
	ROUGHNESS = clamp(wet + (wide.b - 0.5) * 0.6, 0.15, 0.9);
	SPECULAR = 0.4;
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
	var shader := ShaderCache.from_code(FLOOR_SHADER)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("lamp", LAMP)
	m.set_shader_parameter("detail_tex", SceneLook.detail())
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
	ALBEDO = vec3(0.12, 0.18, 0.2);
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
	var shader := ShaderCache.from_code(PUDDLE_SHADER)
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
	ALBEDO = c * rays * fade * ends * 0.3;
}
"""

const STAR_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
void fragment() {
	ALBEDO = COLOR.rgb * 0.5;
}
"""

const CONE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
void fragment() {
	ALBEDO = vec3(1.0, 0.6, 0.25) * (1.0 - UV.y) * 0.05;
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
	var shader := ShaderCache.from_code(AURORA_SHADER)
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
	var shader := ShaderCache.from_code(code)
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
	var glow := ShaderCache.from_code(FIREFLY_SHADER)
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
	_add(_scenery.commit(lit, 0.0, true), SceneLook.scenery(LOOK), "Scenery")
	_add(_far.commit(lit), SceneLook.picture(), "Far")
	_add(_glow.commit(Callable()), SceneLook.picture(), "Glow")
	_add(_banners.commit(lit, 0.15), SceneLook.picture(ArenaTextures.banner_atlas(), true), "Banners")


func _add(mesh: ArrayMesh, material: Material, node_name: String) -> void:
	if mesh.get_surface_count() == 0:
		return
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
