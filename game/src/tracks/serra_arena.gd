extends Node3D
## A SERRA (ADR-50): o segundo mapa, a partir da concept art `serra.webp` (e do teto de ferro
## de `arena.webp` só na galeria). Estrada de barragem no alto da montanha, ao pôr do sol:
## - reta da BARRAGEM: parapeito de concreto, contrafortes descendo para o mar de nuvens,
##   postes de luz e a represa congelada do lado de dentro;
## - grampo NORTE: entra na montanha — galeria de aço vermelho, túnel de pedra em arco, lâmpadas;
## - reta da ENCOSTA: pinheiros nevados subindo o morro e as placas de gelo no asfalto;
## - grampo SUL: promontório aberto com a casa de controle, a biruta e os estandartes.
## Ao fundo: picos nevados furando o mar de nuvens rosa e o sol baixo.
## Tudo gerado em código a partir do SerraTrack, com a luz pintada nos vértices (ADR-15) e o
## tom pastel (ADR-35). Coordenadas da pista: `s` ao longo, `x` lateral (+ = fora), `y` altura.

const STEP := 4.0  ## m entre fatias das faixas que acompanham a pista
const ROOF_Y := 7.5
const LAMP_SPACING := 9.0
const GALLERY := 0.22  ## fração do grampo norte coberta pela galeria em cada ponta
const CLOUD_Y := -48.0

const SUN_DIR := Vector3(0.78, 0.3, -0.55)  ## para onde está o sol (normalizado no uso)
const SUN := Color(1.0, 0.6, 0.4)
const SKY := Color(0.36, 0.38, 0.6)
const AMBIENT := Color(0.62, 0.57, 0.66)
const TUNNEL_AMBIENT := Color(0.34, 0.31, 0.36)
const LAMP := Color(1.0, 0.62, 0.3)

const ASPHALT := Color(0.56, 0.55, 0.58)
const CONCRETE := Color(0.7, 0.68, 0.66)
const CONCRETE_DARK := Color(0.5, 0.48, 0.5)
const STEEL_RED := Color(0.86, 0.2, 0.14)
const STONE := Color(0.5, 0.46, 0.44)
const ROCK := Color(0.42, 0.38, 0.4)
const SNOW := Color(0.95, 0.94, 0.98)
const PINE := Color(0.16, 0.3, 0.26)
const PINE_LIGHT := Color(0.26, 0.42, 0.34)
const ICE := Color(0.72, 0.9, 1.0)
const FIELD_SNOW := Color(0.8, 0.78, 0.88)  ## neve do platô: um tom abaixo, para o relevo aparecer
const WATER := Color(0.3, 0.5, 0.6)
const LINE := Color(0.95, 0.92, 0.8)
## Acabamento (ADR-83): pedra e concreto pálidos, rosados pelo fim de tarde.
const LOOK := {"pale": 0.4, "lift": 0.24, "veil": Vector3(0.93, 0.87, 0.9), "grain": 0.2, "gain": 1.2}
const LOOK_FAR := {"pale": 0.35, "lift": 0.26, "veil": Vector3(0.93, 0.8, 0.82), "grain": 0.1, "stains": 0.35, "gain": 1.1}
const KERB_RED := Color(0.85, 0.16, 0.14)

var track: SerraTrack
var weather: SerraWeather
var rng := RandomNumberGenerator.new()
var _scenery := SceneryBatch.new()
var _far := SceneryBatch.new()
var _glow := SceneryBatch.new()  ## lâmpadas e janelas: cor cheia, sem luz pintada
var _banners := SceneryBatch.new()
var _socks: Array[Node3D] = []
var _snow: CPUParticles3D
var _wind := 0.0
## Quem a neve acompanha (a moto do jogador).
var follow: Node3D


func build(p_track: RingTrack) -> void:
	track = p_track as SerraTrack
	weather = SerraWeather.new(track)
	rng.seed = 2049
	_build_edges()
	_build_dam()
	_build_field()
	_build_mountain()
	_build_tunnel()
	_build_promontory()
	_build_lamps()
	_build_far()
	_build_gorge()
	_build_floor()
	_build_markings()
	_commit()
	_build_windsocks()
	_build_snow()


## Céu do pôr do sol, névoa rosada e o sol baixo (luz para as motos e pilotos).
static func make_environment(parent: Node) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.62, 0.7, 0.88)
	sky_mat.sky_horizon_color = Color(0.99, 0.79, 0.72)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.85, 0.7, 0.75)
	sky_mat.ground_horizon_color = Color(0.98, 0.8, 0.74)
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.68, 0.78)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.95, 0.8, 0.79)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.15
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = SUN.lerp(Color.WHITE, 0.6)  # luz das motos: mais branca, para a cor da equipe não virar rosa
	sun.light_energy = 1.35
	parent.add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -SUN_DIR.normalized(), Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-60.0, 40.0, 0.0)
	fill.light_color = SKY
	fill.light_energy = 0.35
	parent.add_child(fill)


## Biruta e neve: 0 parado, 1 rajada cheia (a sessão chama a cada quadro).
func set_wind(amount: float) -> void:
	_wind = amount


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for sock in _socks:
		# Murcha pendurada sem vento; esticada para o abismo (+x do mundo) na rajada.
		var droop := lerpf(1.25, 0.08, _wind) + sin(t * (3.0 + 6.0 * _wind)) * (0.05 + 0.08 * _wind)
		var swing := sin(t * 1.7) * 0.3 * (1.0 - _wind)
		sock.rotation = Vector3(0.0, swing, -droop)
	if _snow != null:
		_snow.gravity = Vector3(26.0 * _wind, -1.6, -3.0 * _wind)
		if follow != null:
			_snow.global_position = follow.global_position + Vector3.UP * 5.0


# --- Coordenadas e luz -------------------------------------------------------------------------

func _p(s: float, x: float, y: float) -> Vector3:
	var w := track.to_world(s, x)
	return Vector3(w.x, y, w.z)


func _starts() -> PackedFloat32Array:
	return track.section_starts()


func _north_range() -> Vector2:
	var st := _starts()
	return Vector2(st[1], st[2])


## Coberto pelo túnel ou pela galeria do grampo norte.
func _covered(p: Vector3) -> bool:
	if p.y > ROOF_Y + 0.1 or p.z > -track.straight * 0.5:
		return false
	var r := Vector2(p.x, p.z + track.straight * 0.5).length()
	return r > track.radius - track.half_width - 1.5 and r < track.radius + track.half_width + 1.5


func shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var l: Color
	if _covered(p):
		l = TUNNEL_AMBIENT
		var s := track.project(p).x - _north_range().x
		var gap := absf(fposmod(s, LAMP_SPACING) - LAMP_SPACING * 0.5)
		var near := clampf(1.0 - gap / 4.5, 0.0, 1.0)
		l += LAMP * (near * near * 0.9 + 0.15)
		# Galeria: lado aberto deixa entrar o fim de tarde.
		var u := s / track.arc_length()
		if u < GALLERY or u > 1.0 - GALLERY:
			l += AMBIENT * 0.6
	else:
		var sun := maxf(0.0, n.dot(SUN_DIR.normalized()))
		l = AMBIENT + SUN * (sun * 1.15) + SKY * (maxf(0.0, n.y) * 0.5)
	return Color(minf(base.r * l.r, 1.0), minf(base.g * l.g, 1.0), minf(base.b * l.b, 1.0), base.a)


## Faixa ao longo da pista entre dois pontos do perfil (x, y), de s0 a s1.
func _ribbon(s0: float, s1: float, a: Vector2, b: Vector2, color: Color, target: SceneryBatch = null,
		jitter: float = 0.0) -> void:
	var batch := target if target != null else _scenery
	var n := maxi(1, ceili((s1 - s0) / STEP))
	for i in n:
		var u0 := lerpf(s0, s1, float(i) / n)
		var u1 := lerpf(s0, s1, float(i + 1) / n)
		var c := color.darkened(rng.randf() * jitter) if jitter > 0.0 else color
		batch.quad(_p(u0, a.x, a.y), _p(u1, a.x, a.y), _p(u1, b.x, b.y), _p(u0, b.x, b.y), c)


func _box(s: float, x: float, y: float, size: Vector3, color: Color, target: SceneryBatch = null, lit: bool = true) -> void:
	var batch := target if target != null else _scenery
	var out := track.outward(s)
	var fwd := track.tangent(s)
	batch.box(_p(s, x, y), Basis(out * size.x * 0.5, Vector3.UP * size.y * 0.5, fwd * size.z * 0.5), color, lit)


# --- Bordas da pista ---------------------------------------------------------------------------

func _build_edges() -> void:
	var length := track.length()
	var hw := track.half_width
	var top := track.bank_height
	# Borda de dentro aberta para o platô (ADR-62): mureta só onde a fenda encosta na pista.
	for span: Vector2 in _curb_spans():
		_ribbon(span.x, span.y, Vector2(-hw, 0.0), Vector2(-hw, 0.8), CONCRETE)
		_ribbon(span.x, span.y, Vector2(-hw, 0.8), Vector2(-hw - 0.5, 0.8), CONCRETE)
	# Parapeito externo, em cima da rampa.
	_ribbon(0.0, length, Vector2(hw, top), Vector2(hw, top + 1.1), CONCRETE_DARK)
	_ribbon(0.0, length, Vector2(hw, top + 1.1), Vector2(hw + 0.6, top + 1.1), CONCRETE)
	# Zebras vermelhas e brancas na parte de dentro dos dois grampos.
	var st := _starts()
	for k in [1, 3]:
		var s0: float = st[k]
		var n := int(track.arc_length() / 3.0)
		for i in n:
			var u0 := s0 + i * 3.0
			var c := KERB_RED if i % 2 == 0 else SNOW
			_scenery.quad(_p(u0, -hw, 0.03), _p(u0 + 3.0, -hw, 0.03), _p(u0 + 3.0, -hw + 1.2, 0.03), _p(u0, -hw + 1.2, 0.03), c)


## Trechos de s com mureta na borda de dentro: no anel, a volta toda; na Serra, só as bocas
## da fenda (o resto é aberto para o platô).
func _curb_spans() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var f := track.field
	if f == null:
		out.append(Vector2(0.0, track.length()))
		return out
	var step := 0.5
	var start := -1.0
	var s := 0.0
	while s <= track.length():
		var g := f.guarded(s)
		if g and start < 0.0:
			start = s
		elif not g and start >= 0.0:
			out.append(Vector2(start - 0.6, s + 0.6))
			start = -1.0
		s += step
	return out


# --- Reta da barragem --------------------------------------------------------------------------

func _build_dam() -> void:
	var st := _starts()
	var s0: float = st[0] - 6.0
	var s1: float = st[1] + 6.0
	var hw := track.half_width
	var top := track.bank_height
	# Face da barragem: desce inclinada do parapeito até sumir nas nuvens.
	_ribbon(s0, s1, Vector2(hw + 0.6, top + 1.1), Vector2(hw + 4.0, -20.0), CONCRETE, null, 0.06)
	_ribbon(s0, s1, Vector2(hw + 4.0, -20.0), Vector2(hw + 10.0, CLOUD_Y - 4.0), CONCRETE_DARK, null, 0.06)
	# Contrafortes a cada 17 m e a faixa de juntas.
	var s := st[0] + 8.0
	while s < st[1] - 4.0:
		var out := track.outward(s)
		var fwd := track.tangent(s)
		for level in 3:
			var y := -6.0 - level * 14.0
			var depth := 3.0 + level * 2.5
			var c := _p(s, hw + 1.6 + level * 2.6 + depth * 0.5, y)
			_scenery.box(c, Basis(out * depth * 0.5, Vector3.UP * 7.2, fwd * 1.6), CONCRETE.darkened(0.08 * level))
		s += 17.0
	_ribbon(s0, s1, Vector2(hw + 1.2, -3.5), Vector2(hw + 1.25, -4.1), CONCRETE_DARK)


# --- Miolo livre: platô de neve, fenda e cristas de salto (ADR-62) ------------------------------

## Até onde vai o platô em z, na coluna x (encosta na borda de dentro das retas e dos grampos).
func _field_reach(x: float) -> float:
	var r := track.radius - track.half_width
	return track.straight * 0.5 + sqrt(maxf(0.0, r * r - x * x))


## Cor da neve num ponto: manchas de rocha longe da fenda, crosta de gelo azul na crista.
func _snow_at(x: float, z: float) -> Color:
	var f := track.field
	var d := f.gap_distance(x, z)
	var patch := sin(x * 0.31 + z * 0.07) * sin(z * 0.19 - x * 0.05) + 0.4 * sin(x * 0.9 + z * 1.3)
	var c := FIELD_SNOW.darkened(0.03 + 0.07 * (0.5 + 0.5 * sin(x * 1.7 + z * 2.3)))
	if patch > 0.75 and d > SerraField.RUN + 4.0:
		c = c.lerp(ROCK, 0.55)
	if d < SerraField.RUN:
		# Crista soprada pelo vento: listras azuladas que apontam para a boca.
		var streak := 0.5 + 0.5 * sin(x * 2.1 + d * 0.4)
		c = c.lerp(ICE, 0.2 + 0.25 * streak * (1.0 - d / SerraField.RUN))
	if d < 0.8:
		c = ICE.darkened(0.1)
	return c


func _build_field() -> void:
	var f := track.field
	if f == null:
		return
	var r := track.radius - track.half_width
	var cols := 48
	var rows := 46
	for i in cols:
		var x0 := lerpf(-r, r, float(i) / cols)
		var x1 := lerpf(-r, r, float(i + 1) / cols)
		for side: int in [-1, 1]:
			# Linhas mais juntas perto da boca, onde a crista sobe.
			for k in rows:
				var v0 := pow(float(k) / rows, 1.7)
				var v1 := pow(float(k + 1) / rows, 1.7)
				var a := _field_point(x0, side, v0)
				var b := _field_point(x1, side, v0)
				var c := _field_point(x1, side, v1)
				var d := _field_point(x0, side, v1)
				var mid := (a + b + c + d) * 0.25
				var n := (b - a).cross(d - a).normalized()
				if n.y < 0.0:
					n = -n  # a margem sul é montada no sentido contrário: a face olha para cima igual
				_scenery.quad(a, b, c, d, _snow_at(mid.x, mid.z), true, Rect2(0, 0, 1, 1), n)
	# Montes de neve e pedras baixas espalhados (só enfeite, rentes ao chão).
	for k in 70:
		var x := rng.randf_range(-r + 6.0, r - 6.0)
		var z := rng.randf_range(-_field_reach(x) + 8.0, _field_reach(x) - 8.0)
		if f.gap_distance(x, z) < SerraField.RUN + 2.0:
			continue
		var p := Vector3(x, f.height(x, z) - 0.15, z)
		var sz := rng.randf_range(0.4, 1.1)
		var color := ROCK if rng.randf() < 0.4 else SNOW.darkened(0.06)
		_scenery.box(p, Basis.from_euler(Vector3(rng.randf() * 0.3, rng.randf() * TAU, rng.randf() * 0.3)).scaled(Vector3(sz * 1.6, sz * 0.35, sz)), color)


## Ponto da malha do platô: coluna x, margem `side` (−1 norte, +1 sul), `v` de 0 (boca) a 1 (pista).
func _field_point(x: float, side: int, v: float) -> Vector3:
	var f := track.field
	var edge := f.center_z(x) + side * f.half_gap(x)
	var z := lerpf(edge, side * _field_reach(x), v)
	return Vector3(x, f.height(x, z), z)


func _build_gorge() -> void:
	var f := track.field
	if f == null:
		return
	var r := track.radius - track.half_width
	var n := 64
	var cloud := Color(0.98, 0.78, 0.8)
	for i in n:
		var x0 := lerpf(-r, r, float(i) / n)
		var x1 := lerpf(-r, r, float(i + 1) / n)
		for side: int in [-1, 1]:
			# Paredes de rocha: três degraus irregulares até sumir nas nuvens.
			var prev0 := _field_point(x0, side, 0.0)
			var prev1 := _field_point(x1, side, 0.0)
			var levels := [-3.5, -11.0, SerraField.DEPTH]
			for lv in levels.size():
				var y: float = levels[lv]
				var in0 := side * (0.6 + 0.9 * sin(x0 * 0.7 + lv * 1.7 + side))
				var in1 := side * (0.6 + 0.9 * sin(x1 * 0.7 + lv * 1.7 + side))
				var a := Vector3(x0, y, prev0.z - in0)
				var b := Vector3(x1, y, prev1.z - in1)
				var c := ROCK.darkened(0.12 + 0.16 * lv).lerp(Color(0.45, 0.3, 0.45), 0.2 * lv)
				var wn := (prev1 - prev0).cross(a - prev0).normalized()
				if wn.z * side > 0.0:
					wn = -wn  # a parede olha para dentro da fenda
				_scenery.quad(prev0, prev1, b, a, c, true, Rect2(0, 0, 1, 1), wn)
				prev0 = a
				prev1 = b
		# Mar de nuvens no fundo da fenda: quem cai some nele.
		var top0 := f.center_z(x0) - f.half_gap(x0) - 2.0
		var bot0 := f.center_z(x0) + f.half_gap(x0) + 2.0
		var top1 := f.center_z(x1) - f.half_gap(x1) - 2.0
		var bot1 := f.center_z(x1) + f.half_gap(x1) + 2.0
		var y := -15.0 + 0.6 * sin(x0 * 0.4)
		_glow.quad(Vector3(x0, y, top0), Vector3(x1, y, top1), Vector3(x1, y, bot1), Vector3(x0, y, bot0),
				cloud.darkened(0.05 * (i % 3)), false)
	# Cristais de gelo acesos nas paredes (o brilho frio do fundo da fenda).
	for k in 40:
		var x := rng.randf_range(-r + 2.0, r - 2.0)
		var side := -1 if rng.randf() < 0.5 else 1
		var z := f.center_z(x) + side * (f.half_gap(x) - rng.randf_range(0.2, 1.4))
		var y := rng.randf_range(-12.0, -2.0)
		var sz := rng.randf_range(0.2, 0.6)
		var color := Color(0.4, 0.95, 1.0) if rng.randf() < 0.7 else Color(1.0, 0.45, 0.85)
		_glow.box(Vector3(x, y, z), Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(sz, sz * 2.2, sz)), color, false)
	# Cabeceiras da fenda: a rocha embaixo da borda da pista, nas duas bocas.
	for sx: float in [-1.0, 1.0]:
		var x := sx * r
		var z0 := f.center_z(x) - f.half_gap(x) - 0.5
		var z1 := f.center_z(x) + f.half_gap(x) + 0.5
		_scenery.quad(Vector3(x, 0.0, z0), Vector3(x, 0.0, z1), Vector3(x, SerraField.DEPTH, z1), Vector3(x, SerraField.DEPTH, z0), ROCK.darkened(0.2))
	# Luzes âmbar na boca das cristas (onde decola) e bandeirinhas onde a crista começa.
	var x := -r + 4.0
	while x < r - 3.0:
		for side: int in [-1, 1]:
			var lip := _field_point(x, side, 0.0)
			_glow.box(lip + Vector3(0.0, 0.12, side * 0.4), Basis.IDENTITY.scaled(Vector3(0.16, 0.12, 0.16)), Color(1.0, 0.7, 0.2), false)
		x += 4.5
	for k in 12:
		var fx := lerpf(-r + 6.0, r - 6.0, (k + 0.5) / 12.0)
		for side: int in [-1, 1]:
			var z := f.center_z(fx) + side * (f.half_gap(fx) + SerraField.RUN + 1.5)
			var base := Vector3(fx, f.height(fx, z), z)
			_scenery.pipe(base, base + Vector3.UP * 2.2, 0.04, CONCRETE_DARK)
			var flag := base + Vector3.UP * 2.0
			_glow.quad(flag, flag + Vector3(0.7, -0.15, 0.0), flag + Vector3(0.7, -0.4, 0.0), flag + Vector3(0.0, -0.5, 0.0),
					Color(1.0, 0.45, 0.12) if k % 2 == 0 else Color(1.0, 0.85, 0.2), false)


# --- Encosta: morro nevado com pinheiros -------------------------------------------------------

## Altura do morro a `d` m além do parapeito (lado de fora).
func _slope_y(d: float) -> float:
	return track.bank_height + 1.1 + d * 0.55 + maxf(0.0, d - 30.0) * 0.5


func _build_mountain() -> void:
	var st := _starts()
	var s0: float = st[1] - 4.0
	var s1: float = st[3] + 4.0
	var hw := track.half_width
	var cols := [0.6, 8.0, 20.0, 34.0, 52.0, 75.0]
	for j in cols.size() - 1:
		var d0: float = cols[j]
		var d1: float = cols[j + 1]
		var c := ROCK.lerp(SNOW, clampf(j / 3.0, 0.0, 1.0) * 0.85)
		_ribbon(s0, s1, Vector2(hw + d0, _slope_y(d0)), Vector2(hw + d1, _slope_y(d1)), c, null, 0.12)
	# Pinheiros nevados ao longo da encosta e nos ombros dos grampos.
	for k in 230:
		var s := rng.randf_range(s0, s1)
		var d := rng.randf_range(2.5, 60.0)
		_pine(_p(s, hw + d, _slope_y(d) - 0.3), rng.randf_range(4.0, 9.0))
	# Rochas soltas.
	for k in 40:
		var s := rng.randf_range(s0, s1)
		var d := rng.randf_range(1.0, 40.0)
		var p := _p(s, hw + d, _slope_y(d))
		var r := rng.randf_range(0.8, 2.2)
		_scenery.box(p, Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(r, r * 0.7, r)), ROCK)


## Pinheiro: tronco e três "saias" de quatro faces, a de cima polvilhada de neve.
func _pine(base: Vector3, h: float, target: SceneryBatch = null) -> void:
	var batch := target if target != null else _scenery
	batch.box(base + Vector3.UP * h * 0.1, Basis(Vector3.RIGHT * 0.18, Vector3.UP * h * 0.1, Vector3.BACK * 0.18), Color(0.3, 0.2, 0.16))
	var ang := rng.randf() * TAU
	for tier in 3:
		var y0 := h * (0.15 + tier * 0.25)
		var r := h * (0.34 - tier * 0.09)
		var color := PINE if tier < 2 else PINE_LIGHT.lerp(SNOW, 0.55)
		_pyramid(batch, base + Vector3.UP * y0, r, h * 0.42, ang + tier * 0.4, color)


func _pyramid(batch: SceneryBatch, c: Vector3, r: float, h: float, ang: float, color: Color) -> void:
	var apex := c + Vector3.UP * h
	for k in 4:
		var a0 := ang + TAU * k / 4.0
		var a1 := ang + TAU * (k + 1) / 4.0
		var p0 := c + Vector3(cos(a0), 0.0, sin(a0)) * r
		var p1 := c + Vector3(cos(a1), 0.0, sin(a1)) * r
		batch.quad(p1, p0, apex, apex, color if k % 2 == 0 else color.darkened(0.12))


# --- Grampo norte: galeria vermelha e túnel de pedra -------------------------------------------

func _build_tunnel() -> void:
	var nr := _north_range()
	var arc := track.arc_length()
	var hw := track.half_width
	var top := track.bank_height
	var g0 := nr.x + arc * GALLERY
	var g1 := nr.y - arc * GALLERY
	# Teto inteiro (laje) e a massa da montanha por cima.
	_ribbon(nr.x, nr.y, Vector2(hw + 0.6, ROOF_Y), Vector2(-hw - 1.0, ROOF_Y), CONCRETE_DARK)
	_ribbon(nr.x, nr.y, Vector2(-hw - 1.0, ROOF_Y + 0.6), Vector2(hw + 0.6, ROOF_Y + 0.6), SNOW.darkened(0.1))
	_ribbon(nr.x, nr.y, Vector2(-hw - 1.0, ROOF_Y), Vector2(-hw - 1.0, ROOF_Y + 0.6), CONCRETE_DARK)
	# Parede de fora (rocha) até o teto.
	_ribbon(nr.x, nr.y, Vector2(hw + 0.6, top + 1.1), Vector2(hw + 0.6, ROOF_Y), STONE, null, 0.1)
	# Túnel de pedra: parede de dentro fechada e abóbada.
	_ribbon(g0, g1, Vector2(-hw - 0.5, 0.8), Vector2(-hw - 0.5, ROOF_Y - 1.6), STONE, null, 0.1)
	_ribbon(g0, g1, Vector2(-hw - 0.5, ROOF_Y - 1.6), Vector2(-hw + 2.5, ROOF_Y - 0.05), STONE.darkened(0.1))
	_ribbon(g0, g1, Vector2(hw + 0.6, ROOF_Y - 1.6), Vector2(hw - 2.4, ROOF_Y - 0.05), STONE.darkened(0.1))
	# Rocha do lado de dentro, descendo do túnel até a neve do platô (ADR-62).
	_ribbon(g0, g1, Vector2(-hw - 0.5, ROOF_Y + 0.6), Vector2(-hw - 1.1, 2.6), ROCK, null, 0.12)
	_ribbon(g0, g1, Vector2(-hw - 1.1, 2.6), Vector2(-hw - SerraField.WALL_REACH, 0.0), ROCK.darkened(0.1), null, 0.12)
	# Pórticos de pedra em arco nas bocas do túnel.
	for s in [g0, g1]:
		_portal(s)
	# Galeria: colunas e vigas de aço vermelho, abertas para a represa.
	for range_s: Vector2 in [Vector2(nr.x, g0), Vector2(g1, nr.y)]:
		var s: float = range_s.x + 1.5
		while s < range_s.y - 1.0:
			var out := track.outward(s)
			_scenery.beam(_p(s, -hw - 0.7, 0.0), _p(s, -hw - 0.7, ROOF_Y), 0.45, 0.45, out, STEEL_RED)
			_scenery.beam(_p(s, -hw - 0.7, ROOF_Y - 0.3), _p(s, hw + 0.5, ROOF_Y - 0.3), 0.35, 0.5, Vector3.UP, STEEL_RED.darkened(0.15))
			_scenery.beam(_p(s, -hw - 0.7, ROOF_Y - 2.0), _p(s + 3.0, -hw - 0.7, ROOF_Y - 0.4), 0.2, 0.2, out, STEEL_RED.darkened(0.25))
			s += 6.0
		_ribbon(range_s.x, range_s.y, Vector2(-hw - 0.7, ROOF_Y - 0.9), Vector2(-hw - 0.7, ROOF_Y), STEEL_RED)


func _portal(s: float) -> void:
	# Fachada de pedra com a boca em arco (concept art): a parede vai do arco até acima do teto,
	# com pilares nas laterais e uma cornija.
	var hw := track.half_width
	var top_y := ROOF_Y + 3.0
	var n := 10
	for k in n:
		var a0 := PI * k / n
		var a1 := PI * (k + 1) / n
		var x0 := -cos(a0) * (hw + 0.6)
		var x1 := -cos(a1) * (hw + 0.6)
		var y0 := 0.8 + sin(a0) * (ROOF_Y - 1.0)
		var y1 := 0.8 + sin(a1) * (ROOF_Y - 1.0)
		var c := STONE.lightened(0.06 * (k % 2))
		_scenery.quad(_p(s, x0, y0), _p(s, x1, y1), _p(s, x1, top_y), _p(s, x0, top_y), c)
		# Aduelas: blocos salientes marcando o arco.
		var mid := _p(s, (x0 + x1) * 0.5, (y0 + y1) * 0.5 + 0.35)
		_scenery.box(mid, Basis(track.outward(s) * 0.7, Vector3.UP * 0.45, track.tangent(s) * 0.5), STONE.lightened(0.15))
	for x in [-hw - 2.0, hw + 1.8]:
		_box(s, x, top_y * 0.5, Vector3(2.4, top_y, 1.4), STONE.darkened(0.08))
	_box(s, 0.0, top_y + 0.4, Vector3(hw * 2.0 + 6.0, 0.8, 1.8), STONE.lightened(0.1))


# --- Grampo sul: promontório com biruta e estandartes ------------------------------------------

func _build_promontory() -> void:
	var st := _starts()
	var s0: float = st[3]
	var s1: float = track.length()
	var hw := track.half_width
	var top := track.bank_height
	# Plataforma de rocha nevada e o penhasco para as nuvens.
	_ribbon(s0 - 4.0, s1 + 4.0, Vector2(hw + 0.6, top + 1.1), Vector2(hw + 9.0, top + 0.8), SNOW.darkened(0.05), null, 0.08)
	_ribbon(s0 - 4.0, s1 + 4.0, Vector2(hw + 9.0, top + 0.8), Vector2(hw + 14.0, CLOUD_Y - 4.0), ROCK, null, 0.15)
	# Estandartes do leão (Ren) e do sol (Aoi) em mastros no parapeito.
	var n := 6
	for i in n:
		var s := lerpf(s0 + 8.0, s1 - 8.0, float(i) / (n - 1))
		_banner(s, hw + 1.6, top + 7.5, 1.6, i % 2 == 0)
	# Pinheiros no promontório.
	for k in 26:
		var s := rng.randf_range(s0, s1)
		_pine(_p(s, hw + rng.randf_range(3.0, 8.5), top + 0.8), rng.randf_range(3.5, 6.5))


func _banner(s: float, x: float, top_y: float, width: float, lion: bool) -> void:
	var out := track.outward(s)
	var right := track.tangent(s)
	var c := _p(s, x, top_y)
	_scenery.pipe(_p(s, x, track.bank_height + 1.1), c + Vector3.UP * 0.6, 0.09, Color(0.85, 0.62, 0.2))
	var h := width * 2.0
	var uv := Rect2(0.0, 0.0, 0.5, 1.0) if lion else Rect2(0.5, 0.0, 0.5, 1.0)
	var o := c - out * 0.12
	_banners.quad(o - right * width * 0.5 - Vector3.UP * h, o + right * width * 0.5 - Vector3.UP * h,
			o + right * width * 0.5, o - right * width * 0.5, Color(1.5, 1.5, 1.5), true, uv, -out)
	_scenery.beam(c - right * width * 0.62, c + right * width * 0.62, 0.1, 0.1, Vector3.UP, Color(0.85, 0.62, 0.2))


# --- Iluminação: postes na barragem e lâmpadas no túnel ----------------------------------------

func _build_lamps() -> void:
	var st := _starts()
	var hw := track.half_width
	var top := track.bank_height
	var s := st[0] + 10.0
	while s < st[1] - 4.0:
		var base := _p(s, hw + 0.3, top + 1.1)
		var head := _p(s, hw - 1.2, top + 7.2)
		_scenery.pipe(base, _p(s, hw + 0.3, top + 7.4), 0.12, CONCRETE_DARK)
		_scenery.beam(_p(s, hw + 0.3, top + 7.4), head, 0.12, 0.12, Vector3.UP, CONCRETE_DARK)
		_glow.box(head - Vector3.UP * 0.12, Basis.IDENTITY.scaled(Vector3(0.35, 0.1, 0.35)), Color(1.0, 0.82, 0.55), false)
		s += 34.0
	var nr := _north_range()
	s = nr.x + LAMP_SPACING * 0.5
	while s < nr.y:
		_box(s, 0.0, ROOF_Y - 0.12, Vector3(3.0, 0.16, 0.7), Color(1.0, 0.7, 0.38), _glow, false)
		s += LAMP_SPACING


# --- Fundo: mar de nuvens e picos nevados ------------------------------------------------------

func _build_far() -> void:
	var sun_flat := Vector2(SUN_DIR.x, SUN_DIR.z).normalized()
	# Mar de nuvens: anéis de faces planas, mais quentes do lado do sol.
	var radii := [0.0, 140.0, 320.0, 650.0, 1200.0, 2200.0]
	var sectors := 28
	for r in radii.size() - 1:
		for k in sectors:
			var a0 := TAU * k / sectors
			var a1 := TAU * (k + 1) / sectors
			var r0: float = radii[r]
			var r1: float = radii[r + 1]
			var mid := Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5))
			var warm := clampf(mid.dot(sun_flat) * 0.5 + 0.5, 0.0, 1.0)
			var c := Color(0.95, 0.84, 0.9).lerp(Color(1.0, 0.72, 0.55), warm * (0.3 + 0.15 * r))
			c = c.darkened(rng.randf() * 0.05)
			var y0 := CLOUD_Y + rng.randf_range(-1.0, 1.0)
			_far.quad(Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a0) * r1, CLOUD_Y, sin(a0) * r1),
					Vector3(cos(a1) * r1, CLOUD_Y, sin(a1) * r1), Vector3(cos(a1) * r0, y0, sin(a1) * r0), c, false)
	# Rolos de nuvem.
	for k in 70:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(90.0, 900.0)
		var p := Vector3(cos(ang) * dist, CLOUD_Y + rng.randf_range(0.5, 4.0), sin(ang) * dist)
		var sz := rng.randf_range(10.0, 40.0)
		var warm := clampf(Vector2(cos(ang), sin(ang)).dot(sun_flat) * 0.5 + 0.5, 0.0, 1.0)
		var c := Color(1.0, 0.93, 0.95).lerp(Color(1.0, 0.75, 0.6), warm * 0.6)
		_far.box(p, Basis.from_euler(Vector3(0.0, rng.randf() * TAU, 0.0)).scaled(Vector3(sz, sz * 0.18, sz * 0.6)), c, false)
	# Picos: cones de 7 lados com chapéu de neve; mais altos atrás da encosta (−x).
	for k in 22:
		var ang := TAU * k / 22.0 + rng.randf_range(-0.1, 0.1)
		var dir := Vector2(cos(ang), sin(ang))
		var behind := clampf(-dir.x, 0.0, 1.0)
		var dist := rng.randf_range(420.0, 780.0) - behind * 120.0
		var h := rng.randf_range(90.0, 160.0) + behind * 160.0
		var r := h * rng.randf_range(0.7, 1.0)
		_peak(Vector3(dir.x * dist, CLOUD_Y - 10.0, dir.y * dist), r, h)
	# Morro atrás do túnel: o grampo norte some dentro dele.
	_peak(Vector3(-90.0, -20.0, -track.straight * 0.5 - 260.0), 150.0, 170.0)
	_peak(Vector3(-300.0, -20.0, 20.0), 150.0, 200.0)


func _peak(base: Vector3, r: float, h: float) -> void:
	var sides := 7
	var snow_t := 0.62
	var rot := rng.randf() * TAU
	for k in sides:
		var a0 := rot + TAU * k / sides
		var a1 := rot + TAU * (k + 1) / sides
		var j0 := 1.0 + rng.randf_range(-0.12, 0.12)
		var b0 := base + Vector3(cos(a0), 0.0, sin(a0)) * r * j0
		var b1 := base + Vector3(cos(a1), 0.0, sin(a1)) * r
		var apex := base + Vector3.UP * h
		var m0 := b0.lerp(apex, snow_t)
		var m1 := b1.lerp(apex, snow_t)
		_far.quad(b1, b0, m0, m1, ROCK.darkened(0.15 * (k % 2)))
		_far.quad(m1, m0, apex, apex, SNOW.darkened(0.08 * (k % 2)))


# --- Chão --------------------------------------------------------------------------------------

func _build_floor() -> void:
	var length := track.length()
	var segments := int(length / 2.0)
	var columns: Array[float] = []
	for j in 17:
		columns.append(lerpf(-track.half_width, track.half_width, j / 16.0))
	var noise := RandomNumberGenerator.new()
	noise.seed = 77
	var grid: Array[PackedVector3Array] = []
	var tint: Array[PackedColorArray] = []
	for i in segments + 1:
		var s := length * i / segments
		var row := PackedVector3Array()
		var crow := PackedColorArray()
		for x in columns:
			var p := track.to_world(s, x)
			var n := track.surface_normal(s, x)
			var base := ASPHALT.darkened(noise.randf() * 0.12)
			if x > track.bank_start:
				base = base.lerp(CONCRETE_DARK, 0.4)
			row.append(p)
			crow.append(ArenaLight.pastel(shade(p + n * 0.05, n, base), 0.9))
		grid.append(row)
		tint.append(crow)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for i in segments:
		for j in columns.size() - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				verts.append(grid[i + corner.x][j + corner.y])
				colors.append(tint[i + corner.x][j + corner.y])
				uvs.append(Vector2(length * (i + corner.x) / segments, columns[j + corner.y]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Floor"
	node.mesh = mesh
	node.material_override = SceneLook.road(Color(0.93, 0.76, 0.76), 0.4)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Faixas pintadas e as placas de gelo (bem visíveis: são uma regra do mapa).
func _build_markings() -> void:
	var length := track.length()
	var s := 0.0
	while s < length - 3.0:
		_scenery.quad(_p(s, -0.15, 0.03), _p(s + 3.0, -0.15, 0.03), _p(s + 3.0, 0.15, 0.03), _p(s, 0.15, 0.03), LINE)
		s += 8.0
	for x in [-track.half_width + 1.6, track.bank_start - 0.3]:
		_ribbon(0.0, length, Vector2(x - 0.12, 0.025), Vector2(x + 0.12, 0.025), LINE.darkened(0.1))
	for r in weather.ice_rects():
		var n := maxi(1, int(r.size.x / 2.0))
		for i in n:
			var u0 := r.position.x + r.size.x * i / n
			var u1 := r.position.x + r.size.x * (i + 1) / n
			# Bordas irregulares: cada fatia com largura sorteada.
			var shrink0 := rng.randf_range(0.0, 0.8) if i > 0 else 0.6
			var shrink1 := rng.randf_range(0.0, 0.8) if i < n - 1 else 0.6
			var y0 := r.position.y
			_glow.quad(_p(u0, y0 + shrink0, 0.04), _p(u1, y0 + shrink1, 0.04), _p(u1, y0 + r.size.y - shrink1, 0.04),
					_p(u0, y0 + r.size.y - shrink0, 0.04), ICE.darkened(rng.randf() * 0.1), false)
		# Brilho: listras brancas na diagonal.
		for k in 4:
			var u := r.position.x + r.size.x * (k + 0.5) / 4.0
			_glow.quad(_p(u - 0.6, r.position.y + 1.0, 0.05), _p(u + 0.4, r.position.y + 1.0, 0.05),
					_p(u + 1.4, r.end.y - 1.0, 0.05), _p(u + 0.4, r.end.y - 1.0, 0.05), SNOW, false)


# --- Biruta e neve -----------------------------------------------------------------------------

func _build_windsocks() -> void:
	var st := _starts()
	var hw := track.half_width
	var top := track.bank_height
	for s in [st[0] + track.straight * 0.25, st[0] + track.straight * 0.75, st[3] + track.arc_length() * 0.5]:
		var pole_base := _p(s, hw + 1.0, top + 1.1)
		var pole := MeshInstance3D.new()
		pole.mesh = LowPoly.frustum(Vector3.ZERO, Vector3.UP * 6.0, 0.08, 0.06, 6)
		pole.material_override = LowPoly.material(Color(0.9, 0.88, 0.85))
		add_child(pole)
		pole.position = pole_base
		var sock := Node3D.new()
		add_child(sock)
		sock.position = pole_base + Vector3.UP * 6.0
		# Cone listrado laranja e branco apontando para +x (para onde o vento sopra).
		for k in 4:
			var part := MeshInstance3D.new()
			part.mesh = LowPoly.frustum(Vector3(0.45 * k, 0, 0), Vector3(0.45 * (k + 1), 0, 0), 0.32 - 0.05 * k, 0.27 - 0.05 * k, 6)
			part.material_override = LowPoly.material(Color(1.0, 0.45, 0.12) if k % 2 == 0 else Color(0.96, 0.94, 0.92))
			sock.add_child(part)
		_socks.append(sock)


func _build_snow() -> void:
	_snow = CPUParticles3D.new()
	_snow.name = "Snow"
	_snow.amount = 220
	_snow.lifetime = 4.0
	_snow.preprocess = 4.0
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(28.0, 6.0, 28.0)
	_snow.direction = Vector3.DOWN
	_snow.spread = 20.0
	_snow.initial_velocity_min = 0.5
	_snow.initial_velocity_max = 1.5
	_snow.gravity = Vector3(0.0, -1.6, 0.0)
	_snow.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.97, 1.0)
	quad.material = m
	_snow.mesh = quad
	add_child(_snow)


# --- Montagem ----------------------------------------------------------------------------------

func _commit() -> void:
	var lit := shade
	_add(_scenery.commit(lit, 0.0, true), SceneLook.scenery(LOOK), "Scenery")
	_add(_far.commit(lit, 0.0, true), SceneLook.scenery(LOOK_FAR), "Far")
	_add(_glow.commit(Callable()), SceneLook.picture(), "Glow")
	_add(_banners.commit(lit, 0.6), SceneLook.picture(ArenaTextures.banner_atlas(), true), "Banners")


func _add(mesh: ArrayMesh, material: Material, node_name: String) -> void:
	if mesh.get_surface_count() == 0:
		return
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
