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
const AMBIENT := Color(0.38, 0.32, 0.44)
const TUNNEL_AMBIENT := Color(0.14, 0.12, 0.16)
const LAMP := Color(1.0, 0.62, 0.3)

const ASPHALT := Color(0.34, 0.33, 0.36)
const CONCRETE := Color(0.7, 0.68, 0.66)
const CONCRETE_DARK := Color(0.5, 0.48, 0.5)
const STEEL_RED := Color(0.86, 0.2, 0.14)
const STONE := Color(0.5, 0.46, 0.44)
const ROCK := Color(0.42, 0.38, 0.4)
const SNOW := Color(0.95, 0.94, 0.98)
const PINE := Color(0.16, 0.3, 0.26)
const PINE_LIGHT := Color(0.26, 0.42, 0.34)
const ICE := Color(0.72, 0.9, 1.0)
const WATER := Color(0.3, 0.5, 0.6)
const LINE := Color(0.95, 0.92, 0.8)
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
	_build_lake()
	_build_mountain()
	_build_tunnel()
	_build_promontory()
	_build_lamps()
	_build_far()
	_build_causeway()
	_build_floor()
	_build_markings()
	_commit()
	_build_windsocks()
	_build_snow()


## Céu do pôr do sol, névoa rosada e o sol baixo (luz para as motos e pilotos).
static func make_environment(parent: Node) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.24, 0.48)
	sky_mat.sky_horizon_color = Color(0.98, 0.62, 0.5)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.85, 0.7, 0.75)
	sky_mat.ground_horizon_color = Color(0.98, 0.7, 0.6)
	sky_mat.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.55, 0.65)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.95, 0.7, 0.66)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.15
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = SUN
	sun.light_energy = 1.1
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
	# Meio-fio interno baixo, do lado da represa, aberto nas duas junções do desvio (ADR-52).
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


## Trechos de s com meio-fio: a pista inteira menos as bocas do desvio.
func _curb_spans() -> Array[Vector2]:
	var r := track.ramp
	var out: Array[Vector2] = []
	if r == null:
		out.append(Vector2(0.0, track.length()))
		return out
	var a0 := r.dam_s() - 2.0
	var a1 := r.dam_s() + SerraRamp.CURVE_RADIUS + 6.0
	var b0 := r.slope_s() - SerraRamp.CURVE_RADIUS - 6.0
	var b1 := r.slope_s() + 2.0
	out.append(Vector2(0.0, a0))
	out.append(Vector2(a1, b0))
	out.append(Vector2(b1, track.length()))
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
	# Casinha de controle no meio da barragem, do lado de dentro (concept art: a cabine azul).
	var mid: float = st[0] + track.straight * 0.5
	_box(mid, -hw - 3.2, 1.6, Vector3(4.0, 3.2, 5.0), Color(0.36, 0.48, 0.62))
	_box(mid, -hw - 3.2, 3.35, Vector3(4.6, 0.3, 5.6), CONCRETE_DARK)
	_box(mid, -hw - 1.15, 2.0, Vector3(0.06, 1.0, 3.2), Color(1.0, 0.82, 0.5), _glow, false)


# --- Represa congelada no meio do estádio ------------------------------------------------------

func _build_lake() -> void:
	var length := track.length()
	var hw := track.half_width
	_ribbon(0.0, length, Vector2(-hw - 0.5, 0.8), Vector2(-hw - 5.0, -2.4), Color(0.78, 0.78, 0.82), null, 0.08)
	# Espelho d'água meio congelado: leque a partir do centro do estádio.
	var center := Vector3(0.0, -2.4, 0.0)
	var n := int(length / 8.0)
	for i in n:
		var u0 := length * i / n
		var u1 := length * (i + 1) / n
		var a := _p(u0, -hw - 5.0, -2.4)
		var b := _p(u1, -hw - 5.0, -2.4)
		var c := WATER.lerp(ICE, 0.35 + 0.3 * rng.randf())
		_scenery.quad(center, b, a, a, c, true, Rect2(0, 0, 1, 1), Vector3.UP)
	# Placas de gelo boiando.
	for k in 24:
		var p := Vector3(rng.randf_range(-24.0, 24.0), -2.35, rng.randf_range(-track.straight * 0.5, track.straight * 0.5))
		var r := rng.randf_range(1.5, 4.0)
		var ang := rng.randf() * TAU
		var u := Vector3(cos(ang), 0.0, sin(ang)) * r
		var v := Vector3(-sin(ang), 0.0, cos(ang)) * r * 0.6
		_scenery.quad(p - u - v, p + u - v, p + u + v, p - u + v, SNOW, true, Rect2(0, 0, 1, 1), Vector3.UP)


# --- Salto da represa: desvio, aterro e rampas no centro (ADR-52) -----------------------------

func _build_causeway() -> void:
	var r := track.ramp
	if r == null:
		return
	var step := 2.0
	var n := int(r.length() / step)
	var half := SerraRamp.ROAD_HALF
	var cols := [-half, -half * 0.5, 0.0, half * 0.5, half]
	for i in n:
		var u0 := r.length() * i / n
		var u1 := r.length() * (i + 1) / n
		var um := (u0 + u1) * 0.5
		if not r.has_surface(um):
			continue
		var c := r.causeway_at(um)
		var on_kick := r.height(um) > 0.02
		for j in cols.size() - 1:
			var w0: float = cols[j]
			var w1: float = cols[j + 1]
			var base := ASPHALT.darkened(rng.randf() * 0.1)
			if on_kick:
				# Rampa listrada amarela e preta: dá para ler de longe que é salto.
				base = Color(0.95, 0.78, 0.15) if (int(c / 1.5) + j) % 2 == 0 else Color(0.12, 0.12, 0.14)
			_scenery.quad(r.to_world(u0, w0), r.to_world(u1, w0), r.to_world(u1, w1), r.to_world(u0, w1), base)
		# Guarda-corpo dos dois lados.
		for side in [-1.0, 1.0]:
			var a := r.to_world(u0, side * (half + 0.15))
			var b := r.to_world(u1, side * (half + 0.15))
			_scenery.quad(a, b, b + Vector3.UP * 0.25, a + Vector3.UP * 0.25, CONCRETE_DARK)
			_scenery.beam(a + Vector3.UP * 1.0, b + Vector3.UP * 1.0, 0.1, 0.1, Vector3.UP, STEEL_RED)
			if i % 2 == 0:
				_scenery.beam(a, a + Vector3.UP * 1.0, 0.1, 0.1, r.tangent(u0), STEEL_RED.darkened(0.2))
			# Lateral da rampa até o piso.
			if on_kick:
				var a2 := r.to_world(u0, side * half)
				var b2 := r.to_world(u1, side * half)
				_scenery.quad(Vector3(a2.x, -0.2, a2.z), Vector3(b2.x, -0.2, b2.z), b2, a2, CONCRETE_DARK)
		# Pilares até a água.
		if i % 4 == 0:
			var p := r.to_world(um, 0.0)
			_scenery.box(Vector3(p.x, (SerraRamp.WATER_Y - 0.5 + p.y) * 0.5, p.z),
					Basis(r.right(um) * (half - 0.6), Vector3.UP * (p.y - SerraRamp.WATER_Y + 0.5) * 0.5, r.tangent(um) * 0.8), CONCRETE)
	# Bocas das rampas: parede listrada de vermelho e branco caindo até a água.
	for dir in [1, -1]:
		var lip := r.lip_u(dir)
		var top := r.height(lip - dir * 0.05)
		var stripes := 6
		for k in stripes:
			var w0 := lerpf(-half, half, float(k) / stripes)
			var w1 := lerpf(-half, half, float(k + 1) / stripes)
			var a := r.to_world(lip, w0)
			var b := r.to_world(lip, w1)
			a.y = top
			b.y = top
			_glow.quad(Vector3(a.x, SerraRamp.WATER_Y, a.z), Vector3(b.x, SerraRamp.WATER_Y, b.z), b, a,
					KERB_RED if k % 2 == 0 else SNOW, false)
		# Luzes âmbar na boca: o ponto de decolagem.
		for w in [-half + 0.3, half - 0.3]:
			var p := r.to_world(lip, w)
			p.y = top + 0.15
			_glow.box(p, Basis.IDENTITY.scaled(Vector3(0.18, 0.12, 0.18)), Color(1.0, 0.7, 0.2), false)
	# Água aberta no vão (o gelo quebrado em volta).
	var g0 := r.lip_u(1)
	var g1 := r.lip_u(-1)
	var c0 := r.to_world(g0, -half - 3.0)
	var c1 := r.to_world(g1, -half - 3.0)
	var c2 := r.to_world(g1, half + 3.0)
	var c3 := r.to_world(g0, half + 3.0)
	_scenery.quad(Vector3(c0.x, SerraRamp.WATER_Y + 0.03, c0.z), Vector3(c1.x, SerraRamp.WATER_Y + 0.03, c1.z),
			Vector3(c2.x, SerraRamp.WATER_Y + 0.03, c2.z), Vector3(c3.x, SerraRamp.WATER_Y + 0.03, c3.z), Color(0.1, 0.2, 0.3), true,
			Rect2(0, 0, 1, 1), Vector3.UP)
	for k in 16:
		var p := r.to_world(rng.randf_range(g0, g1), rng.randf_range(-half - 5.0, half + 5.0))
		p.y = SerraRamp.WATER_Y + 0.05
		var sz := rng.randf_range(0.4, 1.4)
		var ang := rng.randf() * TAU
		var u := Vector3(cos(ang), 0.0, sin(ang)) * sz
		var v2 := Vector3(-sin(ang), 0.0, cos(ang)) * sz * 0.7
		_scenery.quad(p - u - v2, p + u - v2, p + u + v2, p - u + v2, SNOW, true, Rect2(0, 0, 1, 1), Vector3.UP)
	# Placas "SALTO" na faixa de dentro antes de cada junção, e as setas pintadas no chão.
	for entry in [[r.dam_s(), 1], [r.slope_s(), -1]]:
		var js: float = entry[0]
		var dir: int = entry[1]
		for k in 5:
			var s := js - dir * (12.0 + k * 9.0)
			var x0 := SerraRamp.ENTRY_X
			# Faixa amarela tracejada separando a faixa do salto.
			_glow.quad(_p(s, x0 - 0.12, 0.035), _p(s + 4.0, x0 - 0.12, 0.035), _p(s + 4.0, x0 + 0.12, 0.035), _p(s, x0 + 0.12, 0.035),
					Color(0.95, 0.75, 0.15), false)
			# Seta: ponta para o sentido de quem vem e um pouco para dentro.
			var tip := _p(s + dir * 2.2, -8.8, 0.04)
			_glow.quad(_p(s, -10.2, 0.04), _p(s, -7.4, 0.04), tip, tip, Color(0.95, 0.75, 0.15), false)
		var sign_s := js - dir * 40.0
		var post_a := _p(sign_s, -track.half_width - 0.8, 0.0)
		var post_b := _p(sign_s, -track.half_width - 0.8, 4.2)
		_scenery.pipe(post_a, post_b, 0.1, CONCRETE_DARK)
		var fwd := track.tangent(sign_s) * dir
		var right := track.outward(sign_s)  # para o lado da pista; a seta aponta para o desvio
		var board := post_b + right * 1.6
		var bw := right * 1.8
		var bh := Vector3.UP * 0.7
		_glow.quad(board - bw - bh, board + bw - bh, board + bw + bh, board - bw + bh, Color(0.95, 0.75, 0.15), false)
		# Seta preta virando para a esquerda (para dentro, para o aterro).
		var face := board - fwd * 0.03
		_glow.quad(face - right * 1.2 - Vector3.UP * 0.12, face + right * 0.6 - Vector3.UP * 0.12,
				face + right * 0.6 + Vector3.UP * 0.12, face - right * 1.2 + Vector3.UP * 0.12, Color(0.08, 0.08, 0.1), false)
		var head := face - right * 1.5
		_glow.quad(head + right * 0.5 + Vector3.UP * 0.45, head, head + right * 0.5 - Vector3.UP * 0.45, head + right * 0.5 - Vector3.UP * 0.45,
				Color(0.08, 0.08, 0.1), false)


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
	# Rocha do lado de dentro, descendo do túnel até a represa.
	_ribbon(g0, g1, Vector2(-hw - 0.5, ROOF_Y + 0.6), Vector2(-hw - 6.0, -2.4), ROCK, null, 0.12)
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
			crow.append(ArenaLight.pastel(shade(p + n * 0.05, n, base), 0.6))
		grid.append(row)
		tint.append(crow)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for i in segments:
		for j in columns.size() - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				verts.append(grid[i + corner.x][j + corner.y])
				colors.append(tint[i + corner.x][j + corner.y])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = "Floor"
	node.mesh = mesh
	node.material_override = _material()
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
	_add(_scenery.commit(lit, 0.6), _material(), "Scenery")
	_add(_far.commit(lit, 0.35), _material(), "Far")
	_add(_glow.commit(Callable()), _material(), "Glow")
	_add(_banners.commit(lit, 0.6), _material(ArenaTextures.banner_atlas(), true), "Banners")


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
