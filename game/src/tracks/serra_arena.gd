extends Node3D
## A SERRA (ADR-50): o segundo mapa, a partir da concept art `serra.webp` (e do teto de ferro
## de `arena.webp` só na galeria). Estrada de barragem no alto da montanha, ao pôr do sol:
## - reta da BARRAGEM: parapeito de concreto, contrafortes descendo para o mar de nuvens,
##   postes de luz e a represa congelada do lado de dentro;
## - grampo NORTE: entra na montanha — galeria de aço vermelho, túnel de pedra em arco, lâmpadas;
## - reta da ENCOSTA: pinheiros nevados subindo o morro e as placas de gelo no asfalto;
## - grampo SUL: promontório aberto com a casa de controle, a biruta e os estandartes.
## Ao fundo: picos nevados furando o mar de nuvens, o sol enorme e a cidade: torres acesas que
## atravessam as nuvens e filas de carros voadores.
## ADR-87: arquibancadas na barragem, vila de neon na encosta, ponte do relógio, casa de controle e
## teleférico, com as peças do Coliseu (`StreetKit`).
## Tudo gerado em código a partir do SerraTrack, com a luz pintada nos vértices (ADR-15) e o
## tom pastel (ADR-35). Coordenadas da pista: `s` ao longo, `x` lateral (+ = fora), `y` altura.

const STEP := 4.0  ## m entre fatias das faixas que acompanham a pista
const ROOF_Y := 7.5
const LAMP_SPACING := 9.0
const GALLERY := 0.22  ## fração do grampo norte coberta pela galeria em cada ponta
const CLOUD_Y := -48.0

const SUN_DIR := Vector3(0.78, 0.3, -0.55)  ## de onde vem a luz do sol (normalizado no uso)
const SUN_DISC := Vector3(0.52, 0.25, -0.82)  ## onde ele aparece no céu: no fim da reta da barragem
const SUN := Color(1.0, 0.5, 0.3)
const SKY := Color(0.3, 0.3, 0.56)
const AMBIENT := Color(0.5, 0.45, 0.58)
const TUNNEL_AMBIENT := Color(0.24, 0.21, 0.3)
const LAMP := Color(1.0, 0.62, 0.3)

const ASPHALT := Color(0.42, 0.4, 0.44)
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
const LOOK := {"pale": 0.24, "lift": 0.15, "veil": Vector3(0.74, 0.6, 0.76), "grain": 0.26, "gain": 1.15}
const LOOK_FAR := {"pale": 0.2, "lift": 0.26, "veil": Vector3(0.7, 0.5, 0.66), "grain": 0.1, "stains": 0.35, "gain": 1.05}
const KERB_RED := Color(0.85, 0.16, 0.14)

var track: SerraTrack
var weather: SerraWeather
var rng := RandomNumberGenerator.new()
var _scenery := SceneryBatch.new()
var _far := SceneryBatch.new()
var _glow := SceneryBatch.new()  ## lâmpadas e janelas: cor cheia, sem luz pintada
var _banners := SceneryBatch.new()
var _socks: Array[Node3D] = []
var _kit: StreetKit
var _houses: Array[Vector2] = []  ## (s, distância do parapeito) dos prédios da encosta
var _cabins: Array = []  ## teleférico: [nó, de, até, fase]
var _snow: CPUParticles3D
var _wind := 0.0
## Quem a neve acompanha (a moto do jogador).
var follow: Node3D


func build(p_track: RingTrack) -> void:
	track = p_track as SerraTrack
	weather = SerraWeather.new(track)
	rng.seed = 2049
	_kit = StreetKit.new(track, 2050)
	_build_stands()
	_build_village()
	_build_overlook()
	_build_neon_tunnel()
	_build_city()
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
	_build_cable_car()
	_build_windsocks()
	_build_snow()


## Céu do pôr do sol, névoa rosada e o sol baixo (luz para as motos e pilotos).
static func make_environment(parent: Node) -> void:
	var sky_mat := SceneLook.sky({"top": Color(0.27, 0.24, 0.47), "middle": Color(0.62, 0.37, 0.55), "horizon": Color(1.0, 0.5, 0.4),
			"ground": Color(0.6, 0.4, 0.55), "disc": Color(1.0, 0.42, 0.16), "disc_dir": SUN_DISC, "disc_size": 0.19, "cloud": Color(0.42, 0.29, 0.5), "clouds": 0.75})
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.62, 0.78)
	env.ambient_light_energy = 0.85
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.5, 0.64)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = SUN.lerp(Color.WHITE, 0.5)  # luz das motos: mais branca, para a cor da equipe não virar rosa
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
	for c: Array in _cabins:
		var k := 0.5 - 0.5 * cos(t * 0.05 + float(c[3]) * PI)
		var node: Node3D = c[0]
		node.position = _cable_at(c[1], c[2], k)
		node.rotation.x = sin(t * 0.9 + float(c[3])) * 0.04 + _wind * 0.12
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
		l = AMBIENT + SUN * (sun * 1.0) + SKY * (maxf(0.0, n.y) * 0.45)
	if _kit != null:
		l += _kit.light_at(p, n) * 0.8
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


# --- Cyberpunk na serra (ADR-87) ----------------------------------------------------------------

## Barragem: arquibancadas em balanço sobre o abismo, com vãos para se ver o sol, a ponte do relógio
## (com o pé de dentro na boca da fenda, onde ninguém anda), postes e estandartes.
func _build_stands() -> void:
	var st := _starts()
	var hw := track.half_width
	var y := track.bank_height + 1.1
	var k := 0
	for span: Vector2 in [Vector2(6.0, 34.0), Vector2(46.0, 74.0), Vector2(97.0, 122.0), Vector2(134.0, 160.0)]:
		_kit.stand(st[0] + span.x, st[0] + span.y, hw + 0.7, y + 0.6, 1.0, 6, k, y - 9.0)
		k += 1
	for s: float in [2.0, 40.0, 80.0, 91.0, 128.0, 165.0]:
		_kit.lamp(st[0] + s, hw + 0.9, y, 7.0)
	for spec: Array in [[36.5, true], [43.5, false], [125.0, false], [131.0, true]]:
		_kit.banner_tower(st[0] + spec[0], hw + 1.6, y - 1.0, 12.5, 1.0, spec[1])
	for z: float in [st[0] + track.straight * 0.5, st[2] + track.straight * 0.5 - 1.1]:
		_kit.clock_bridge(z, -hw - 1.6, hw + 2.2, 9.4, -9.0, -6.0 if z < st[1] else y)
	# Passarela de grade entre uma arquibancada e outra, com gente encostada.
	for span: Vector2 in [Vector2(-2.0, 6.0), Vector2(34.0, 46.0), Vector2(74.0, 84.0), Vector2(87.0, 97.0), Vector2(122.0, 134.0), Vector2(160.0, 170.0)]:
		_kit.ribbon(st[0] + span.x, st[0] + span.y, Vector2(hw + 0.6, y), Vector2(hw + 3.4, y), CONCRETE_DARK)
		_kit.fence(st[0] + span.x, st[0] + span.y, hw + 0.7, y, 1.0, 1.1)
		_kit.rail(st[0] + span.x, st[0] + span.y, hw + 3.3, y + 1.0, 0.05, StreetKit.IRON)
		_kit.crowd_row(st[0] + span.x, st[0] + span.y, hw + 1.4, y, 1.0, 0.8, 0.6)
	# Neon corrido na aba do parapeito, a linha que se segue de longe.
	for seg in 34:
		var s0 := st[0] + seg * 5.0
		_kit.neon_line(_p(s0 + 0.3, hw - 0.06, y - 0.25), _p(s0 + 4.7, hw - 0.06, y - 0.25), StreetKit.NEON[1] if seg % 8 < 4 else StreetKit.NEON[0], 0.4 if seg % 2 else 0.0)


## Encosta: uma vila de sobrados subindo o morro em dois terraços, calçadão com público, cano grosso,
## telões e cordões de lanterna de um lado ao outro da rua.
func _build_village() -> void:
	var st := _starts()
	var hw := track.half_width
	var y := track.bank_height + 1.1
	var s0 := st[2]
	# Calçadão.
	_kit.ribbon(s0 + 2.0, s0 + 168.0, Vector2(hw + 0.6, y), Vector2(hw + 5.4, y + 0.02), CONCRETE_DARK)
	_kit.fence(s0 + 2.0, s0 + 168.0, hw + 0.7, y, 1.0, 1.2)
	_kit.crowd_row(s0 + 2.0, s0 + 168.0, hw + 1.4, y, 1.0, 0.7, 0.7)
	_kit.crowd_row(s0 + 2.0, s0 + 168.0, hw + 2.2, y, 1.0, 0.8, 0.4)
	var s := s0 + 7.0
	var k := 0
	while s < s0 + 164.0:
		var w := _kit.rng.randf_range(6.0, 8.5)
		if absf(s - s0 - 84.0) > 6.5 and k % 5 != 3:
			_kit.shop_block(s, hw + 5.4, y, 1.0, w, 2 + _kit.rng.randi() % 3, y - 1.0)
			_houses.append(Vector2(s, 8.0))
		elif k % 5 == 3:
			# Um vão: escada de neve e telão num mastro.
			var n := -track.outward(s)
			_kit.screen(_p(s, hw + 9.0, y + 7.2), (n + track.tangent(s) * -0.45).normalized(), 7.0, 4.0, StreetKit.NEON[k % 4])
			_kit.box(s, hw + 9.6, y + 2.6, Vector3(0.5, 5.4, 0.5), StreetKit.IRON_DARK)
			_houses.append(Vector2(s, 8.0))
		s += w + 0.8
		k += 1
	# Segundo terraço, mais alto e mais ralo.
	s = s0 + 12.0
	while s < s0 + 160.0:
		_kit.shop_block(s, hw + 19.0, _slope_y(20.5), 1.0, _kit.rng.randf_range(6.0, 8.0), 2 + _kit.rng.randi() % 2, _slope_y(18.0) - 1.0)
		_houses.append(Vector2(s, 21.0))
		s += _kit.rng.randf_range(11.0, 19.0)
	_kit.pipeline(s0 - 2.0, s0 + 172.0, hw + 15.5, _slope_y(15.5) + 1.6, 0.8, _slope_y(15.5) - 1.0)
	for d: float in [12.0, 48.0, 120.0, 156.0]:
		_kit.lamp(s0 + d, hw + 0.9, y, 7.0)
	s = s0 + 4.0
	while s < s0 + 160.0:
		_kit.lantern_string(_p(s, hw + 1.0, y + 5.2), _p(s + 12.0, hw + 1.0, y + 5.2), 0.9, 1.9, 0.27, 0.8)
		_kit.solid(s).pipe(_p(s, hw + 1.0, y), _p(s, hw + 1.0, y + 5.3), 0.05, StreetKit.IRON_DARK, true, 4)
		s += 12.0


## A encosta está livre em (s, d além do parapeito)? Falso em cima de uma casa ou do calçadão.
func _free_slope(s: float, d: float) -> bool:
	if track.section_at(s) == 2 and d < 7.0:
		return false
	for h in _houses:
		if absf(s - h.x) < 6.5 and absf(d - h.y) < 7.0:
			return false
	return not (track.section_at(s) == 2 and absf(d - 15.5) < 2.0)


## Grampo sul: mirante com a casa de controle da concept art, barracas e uma arquibancada virada para as nuvens.
func _build_overlook() -> void:
	var st := _starts()
	var hw := track.half_width
	var y := track.bank_height + 1.1
	var s0 := st[3]
	var arc := track.arc_length()
	_kit.fence(s0 + 2.0, s0 + arc - 2.0, hw + 0.7, y, 1.0, 1.2)
	_kit.crowd_row(s0 + 2.0, s0 + arc - 2.0, hw + 1.5, y, 1.0, 0.8, 0.6)
	_kit.stand(s0 + 14.0, s0 + 36.0, hw + 2.4, y + 0.6, 1.0, 5, 1, y - 6.0)
	_kit.control_house(s0 + 50.0, hw + 4.2, y + 0.4, 1.0, y - 5.0)
	_kit.stand(s0 + 64.0, s0 + 86.0, hw + 2.4, y + 0.6, 1.0, 5, 0, y - 6.0)
	for f: float in [0.055, 0.7, 0.78, 0.86, 0.94]:
		_kit.shop_block(s0 + arc * f, hw + 4.4, y, 1.0, 6.5, 2 + int(f * 10.0) % 2, y - 6.0)
	for f: float in [0.04, 0.3, 0.44, 0.66, 0.9]:
		_kit.lamp(s0 + arc * f, hw + 1.0, y, 7.0)
	for f: float in [0.3, 0.62]:
		_kit.banner_tower(s0 + arc * f, hw + 3.4, y - 0.4, 12.0, 1.0, f < 0.5)


## Grampo norte: linhas de neon acompanhando a curva, canos no teto e letreiros nas paredes e na boca.
func _build_neon_tunnel() -> void:
	var nr := _north_range()
	var hw := track.half_width
	var arc := track.arc_length()
	var step := 3.0
	var s := nr.x
	var k := 0
	while s < nr.y - step:
		_kit.neon_line(_p(s + 0.15, hw + 0.45, 4.7), _p(s + step - 0.15, hw + 0.45, 4.7), StreetKit.NEON[1], 0.55 if k % 2 else 0.0)
		_kit.neon_line(_p(s + 0.15, hw + 0.3, 5.4), _p(s + step - 0.15, hw + 0.3, 5.4), StreetKit.NEON[0], 0.0 if k % 2 else 0.55)
		k += 1
		s += step
	# Costelas de aço na parede e quadros de força com luz.
	s = nr.x + 4.5
	k = 0
	while s < nr.y - 2.0:
		var b := _kit.solid(s)
		b.beam(_p(s, hw + 0.35, 3.6), _p(s, hw + 0.35, ROOF_Y), 0.4, 0.4, track.tangent(s), STEEL_RED.darkened(0.1))
		b.beam(_p(s, hw + 0.3, ROOF_Y - 1.4), _p(s, hw - 2.2, ROOF_Y - 0.1), 0.25, 0.25, track.tangent(s), STEEL_RED.darkened(0.2))
		_kit.box(s + 2.2, hw + 0.45, 4.2, Vector3(0.4, 1.0, 0.8), StreetKit.WALLS[k % 5])
		_kit.box(s + 2.2, hw + 0.22, 4.4, Vector3(0.06, 0.18, 0.4), StreetKit.NEON[k % 4], false)
		s += LAMP_SPACING
		k += 1
	_kit.pipeline(nr.x + 1.0, nr.y - 1.0, hw - 2.8, ROOF_Y - 0.75, 0.4, ROOF_Y)
	_kit.pipeline(nr.x + 1.0, nr.y - 1.0, hw - 3.9, ROOF_Y - 0.55, 0.22, ROOF_Y)
	for f in 9:
		var at := nr.x + arc * (f + 0.7) / 9.6
		var i := _kit.pick_sign(false)
		_kit.sign_board(_p(at, hw + 0.2, 6.2), -track.outward(at), i, 0.8)
		if f % 2 == 0:  # pendurado do teto, de frente para quem vem dos dois lados
			_kit.sign_board(_p(at + 4.0, -4.5 + f, ROOF_Y - 1.0), track.tangent(at + 4.0), _kit.pick_sign(false), 0.75, true)
	for e: Array in [[nr.x, -1.0], [nr.y, 1.0]]:
		var n := track.tangent(e[0]) * float(e[1])
		_kit.sign_board(_p(e[0], 0.0, ROOF_Y + 2.6) + n * 1.2, n, 9 if e[1] < 0.0 else 13, 2.2)
		_kit.screen(_p(e[0], hw - 3.0, ROOF_Y + 3.2) + n * 1.2, n, 6.5, 3.6, StreetKit.NEON[2])
		_kit.screen(_p(e[0], -hw + 3.0, ROOF_Y + 3.2) + n * 1.2, n, 6.5, 3.6, StreetKit.NEON[3])
		_kit.box(e[0], 0.0, ROOF_Y + 0.9, Vector3(hw * 2.0 + 2.0, 0.6, 1.6), STEEL_RED)


## A cidade no vale: torres que furam as nuvens dos dois lados do sol, luzes de rua e trânsito no ar.
func _build_city() -> void:
	var sun := atan2(SUN_DISC.z, SUN_DISC.x)
	for i in 64:
		var a := TAU * i / 64.0 + _kit.rng.randf_range(-0.04, 0.04)
		var off := absf(wrapf(a - sun, -PI, PI))
		if off < 0.2 or absf(wrapf(a - PI, -PI, PI)) < 0.75:
			continue  # o sol fica livre; atrás da encosta há só montanha
		var r := _kit.rng.randf_range(300.0, 560.0)
		var h := _kit.rng.randf_range(70.0, 170.0) * (0.75 if off < 0.5 else 1.0)
		var w := _kit.rng.randf_range(18.0, 34.0)
		_kit.tower(Vector3(cos(a) * r, CLOUD_Y - 8.0, sin(a) * r), Vector2(w, w * _kit.rng.randf_range(0.7, 1.1)), h, Color(0.86, 0.72, 0.86))
	for i in 260:
		var a := sun + _kit.rng.randf_range(-1.5, 1.5)
		var r := _kit.rng.randf_range(260.0, 620.0)
		_kit.halo(Vector3(cos(a) * r, CLOUD_Y + 3.0, sin(a) * r), _kit.rng.randf_range(3.0, 9.0), Color(1.0, 0.66, 0.3) if i % 5 else Color(0.4, 0.9, 1.0))
	for lane: Array in [[Vector3(260, 34, 420), Vector3(300, 30, -520), 26], [Vector3(-420, 62, -330), Vector3(460, 54, -300), 22], [Vector3(190, 14, 520), Vector3(330, 20, -420), 20]]:
		_kit.sky_lane(lane[0], lane[1], lane[2], 38.0)


## Teleférico: cabo do alto da vila até a barragem, por cima do platô, com duas cabines acesas.
func _build_cable_car() -> void:
	var st := _starts()
	var hw := track.half_width
	var a := _p(st[2] + 125.0, hw + 15.0, 27.0)
	var b := _p(st[0] + 45.0, hw + 9.0, 25.0)
	var cable := SceneryBatch.new()
	for q: Array in [[a, 11.0], [b, -4.0]]:
		var top: Vector3 = q[0]
		for k in 4:
			var o := Vector3(0.9 if k % 2 else -0.9, 0, 0.9 if k < 2 else -0.9)
			cable.beam(Vector3(top.x, q[1], top.z) + o * 1.6, top + o * 0.6, 0.25, 0.25, Vector3.FORWARD, STEEL_RED)
		var y: float = q[1]
		while y < top.y - 2.0:
			cable.beam(Vector3(top.x - 1.2, y, top.z - 1.2), Vector3(top.x + 1.2, y + 2.6, top.z - 1.2), 0.12, 0.12, Vector3.FORWARD, STEEL_RED.darkened(0.2))
			cable.beam(Vector3(top.x + 1.2, y, top.z + 1.2), Vector3(top.x - 1.2, y + 2.6, top.z + 1.2), 0.12, 0.12, Vector3.FORWARD, STEEL_RED.darkened(0.2))
			y += 2.6
		cable.box(top + Vector3.UP * 0.4, Basis.from_scale(Vector3(1.6, 0.35, 1.6)), STEEL_RED.darkened(0.3))
	for dz: float in [-1.3, 1.3]:
		for k in 12:
			cable.pipe(_cable_at(a, b, k / 12.0) + Vector3(0, 0, dz), _cable_at(a, b, (k + 1) / 12.0) + Vector3(0, 0, dz), 0.05, Color(0.12, 0.1, 0.12), true, 3)
	_add(cable.commit(shade, 0.0, true), SceneLook.scenery(LOOK), "Cable")
	var cabin := SceneryBatch.new()
	cabin.box(Vector3(0, -2.6, 0), Basis.from_scale(Vector3(1.5, 1.1, 1.0)), Color(0.75, 0.17, 0.14), true, false)
	cabin.box(Vector3(0, -2.35, 0), Basis.from_scale(Vector3(1.53, 0.45, 1.03)), Color(1.0, 0.78, 0.45), false)
	for x: float in [-1.5, -0.5, 0.5, 1.5]:
		cabin.box(Vector3(x, -2.35, 0), Basis.from_scale(Vector3(0.05, 0.47, 1.05)), Color(0.3, 0.08, 0.07))
	cabin.box(Vector3(0, -1.42, 0), Basis.from_scale(Vector3(1.6, 0.08, 1.1)), Color(0.9, 0.88, 0.95))
	cabin.beam(Vector3(0, -1.4, 0), Vector3.ZERO, 0.12, 0.12, Vector3.FORWARD, Color(0.25, 0.22, 0.25))
	cabin.box(Vector3(0, 0, 0), Basis.from_scale(Vector3(0.5, 0.12, 0.12)), Color(0.25, 0.22, 0.25))
	cabin.box(Vector3(0, -3.75, 0), Basis.from_scale(Vector3(1.3, 0.05, 0.06)), StreetKit.NEON[1], false, false)
	var mesh := cabin.commit(func(_p: Vector3, n: Vector3, c: Color) -> Color: return c * (0.75 + 0.3 * n.y))
	for k in 2:
		var node := MeshInstance3D.new()
		node.name = "Cabin%d" % k
		node.mesh = mesh
		node.material_override = SceneLook.picture()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		var dz := Vector3(0, 0, 1.3 if k else -1.3)
		_cabins.append([node, a + dz, b + dz, k * 1.0])


func _cable_at(a: Vector3, b: Vector3, t: float) -> Vector3:
	return a.lerp(b, t) - Vector3.UP * 5.0 * 4.0 * t * (1.0 - t)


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
	var cloud := Color(0.72, 0.48, 0.64)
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
		if not _free_slope(s, d):
			continue
		_pine(_p(s, hw + d, _slope_y(d) - 0.3), rng.randf_range(4.0, 9.0))
	# Chalés com a luz acesa entre os pinheiros.
	for k in 34:
		var s := rng.randf_range(s0 + 6.0, s1 - 6.0)
		var d := rng.randf_range(27.0, 62.0) if track.section_at(s) == 2 else rng.randf_range(14.0, 60.0)
		_chalet(_p(s, hw + d, _slope_y(d)), -track.outward(s))
	# Rochas soltas.
	for k in 40:
		var s := rng.randf_range(s0, s1)
		var d := rng.randf_range(1.0, 40.0)
		if not _free_slope(s, d):
			continue
		var p := _p(s, hw + d, _slope_y(d))
		var r := rng.randf_range(0.8, 2.2)
		_scenery.box(p, Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(r, r * 0.7, r)), ROCK)


func _chalet(c: Vector3, n: Vector3) -> void:
	var right := Vector3.UP.cross(n)
	var wall := Color(0.45, 0.24, 0.18).darkened(rng.randf() * 0.25)
	_scenery.box(c + Vector3.UP * 0.9, Basis(right * 2.2, Vector3.UP * 1.7, n * 1.7), wall)
	for e: float in [-1.0, 1.0]:
		var o := c + Vector3.UP * 2.5 + right * 2.6 * e
		var top := c + Vector3.UP * 4.3
		_scenery.quad(o - n * 2.1, o + n * 2.1, top + n * 2.1, top - n * 2.1, SNOW, true, Rect2(0, 0, 1, 1), (Vector3.UP * 2.6 + right * e * 1.8).normalized())
		_scenery.quad(o + n * 1.72, c + Vector3.UP * 2.5 + n * 1.72, top + n * 1.72, top + n * 1.72, wall, true, Rect2(0, 0, 1, 1), n)
		_glow.box(c + Vector3.UP * 1.3 + right * e * 1.1 + n * 1.72, Basis(right * 0.45, Vector3.UP * 0.5, n * 0.04), Color(1.0, 0.74, 0.38), false)
	_kit.halo(c + Vector3.UP * 1.4 + n * 2.0, 6.0, Color(1.0, 0.62, 0.3) * 0.5)
	_kit.add_light(c + Vector3.UP * 1.4 + n * 3.0, Color(1.1, 0.65, 0.3), 8.0)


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
		_banner(s, hw + 0.4, top + 7.5, 1.6, i % 2 == 0)
	# Pinheiros no promontório.
	for k in 26:
		var s := rng.randf_range(s0, s1)
		_pine(_p(s, hw + rng.randf_range(9.5, 12.5), top + 0.2), rng.randf_range(4.0, 7.5))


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
	var nr := _north_range()
	var s := nr.x + LAMP_SPACING * 0.5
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
			var c := Color(0.6, 0.44, 0.62).lerp(Color(1.0, 0.56, 0.45), warm * (0.3 + 0.15 * r))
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
		var c := Color(0.72, 0.53, 0.68).lerp(Color(1.0, 0.62, 0.5), warm * 0.6)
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
	node.material_override = _road_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _road_material() -> ShaderMaterial:
	var m := SceneLook.road(Color(0.72, 0.48, 0.58), 0.3)
	var values := {"track_radius": track.radius, "track_half": track.straight * 0.5, "wall_out": track.half_width + 4.0,
			"glow_height": 7.0, "glow_step": 4.2, "glow_neon": 0.28, "glow_power": 0.75, "wall_in": 0.0}
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	return m


## Faixas pintadas e as placas de gelo (bem visíveis: são uma regra do mapa).
func _build_markings() -> void:
	var length := track.length()
	var s := 0.0
	while s < length - 3.0:
		_scenery.quad(_p(s, -0.15, 0.03), _p(s + 3.0, -0.15, 0.03), _p(s + 3.0, 0.15, 0.03), _p(s, 0.15, 0.03), LINE)
		s += 8.0
	for x in [-track.half_width + 1.6, track.bank_start - 0.3]:
		_ribbon(0.0, length, Vector2(x - 0.12, 0.025), Vector2(x + 0.12, 0.025), LINE.darkened(0.1))
	_build_ice()


## Placas de gelo: claras e com a beira branca, para se ver de longe, mas com rachaduras, neve soprada e o
## reflexo das lanternas (ADR-87).
func _build_ice() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in weather.ice_rects():
		var n := maxi(1, int(r.size.x / 2.0))
		var cuts: Array[float] = []
		for i in n + 1:  # bordas irregulares
			cuts.append(0.6 if i == 0 or i == n else rng.randf_range(0.0, 0.8))
		for i in n:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := float(i + c.x) / n
				var cut := cuts[i + c.x]
				st.set_uv(Vector2(u, c.y))
				st.add_vertex(_p(r.position.x + r.size.x * u, r.position.y + (cut if c.y == 0 else r.size.y - cut), 0.04))
	var node := MeshInstance3D.new()
	node.name = "Ice"
	node.mesh = st.commit()
	var m := _road_material()
	m.shader = ShaderCache.from_code(ICE_SHADER)
	node.material_override = m
	add_child(node)


const ICE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
#include "res://src/tracks/street_reflection.gdshaderinc"
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float wide = texture(detail_tex, world_pos.xz * 0.045).r;
	vec2 fine = texture(detail_tex, world_pos.xz * 0.16).rg;
	float crack = 1.0 - smoothstep(0.0, 0.022, abs(fine.r - 0.5 + (wide - 0.5) * 0.5));
	float snow = smoothstep(0.52, 0.7, wide * 0.6 + fine.g * 0.45);
	float rim = 1.0 - smoothstep(0.0, 0.05, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_pos);
	float graze = pow(1.0 - clamp(v.y, 0.0, 1.0), 3.0);
	vec3 c = mix(vec3(0.44, 0.64, 0.78), vec3(0.66, 0.84, 0.94), 0.2 + 0.7 * wide);
	c = mix(c, vec3(0.62, 0.56, 0.78), graze * 0.5);
	c = mix(c, vec3(0.93, 0.97, 1.0), max(crack * 0.55, max(snow * 0.6, rim * 0.8)));
	ALBEDO = c * c + street_glow(world_pos, CAMERA_POSITION_WORLD, vec3(0.0, 1.0, 0.0), fine - 0.5) * 1.6;
}
"""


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
	_kit.commit(self, lit, LOOK, 0.9)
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
