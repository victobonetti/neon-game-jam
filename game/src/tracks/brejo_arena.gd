extends Node3D
## O BREJO (ADR-67; sucata, LED e neon no ADR-70): o mapa do 3º ato. Não há concept art de pântano; ele leva a linguagem das
## artes originais (arena.webp, serra.webp) para um bosque alagado à noite:
## - aterro de asfalto velho e molhado sobre água preta, com guarda-corpo de madeira e postes de
##   luz de sódio (as poças de luz laranja da arte);
## - pórtico de aço vermelho atravessando a reta de largada, com os pendões do leão e do sol;
## - palafitas de torcida com janelas acesas;
## - ciprestes com raízes de escora e barba-de-velho pendurada, vaga-lumes;
## - céu estrelado com lua; a AURORA BOREAL está desligada por enquanto (`SHOW_AURORA`).
## ADR-87: NOITE FECHADA com lanternas. Um bairro flutuante de sobrados e passarelas com as peças do
## Coliseu (`StreetKit`): arcos de ferro com cordões de lanternas de papel sobre a pista, público de
## lanterna na mão, sampanas e lanternas boiando, lanternas subindo no céu e a cidade acesa em volta.
## Escuro de verdade: o asfalto é iluminado de fato (material com luz) para os FARÓIS das motos
## aparecerem; o resto tem a luz pintada nos vértices (ADR-15), bem baixa.

const STEP := 4.0
const WATER_Y := -0.9
const LAMP_EVERY := 42.0
const LAMP_REACH := 15.0

const AMBIENT := Color(0.2, 0.23, 0.36)  ## ADR-87: noite, mas dá para ler as formas
const SHOW_AURORA := false  ## desligada por ora, a pedido do responsável pelo projeto (ADR-87 §2.4)
const MOONLIGHT := Color(0.07, 0.1, 0.17)  ## luz fria de cima
const LAMP := Color(1.0, 0.55, 0.2)
const ASPHALT := Color(0.3, 0.3, 0.34)
const MUD := Color(0.36, 0.33, 0.3)
const WOOD := Color(0.5, 0.42, 0.35)
const BARK := Color(0.42, 0.38, 0.35)
const LEAF := Color(0.28, 0.42, 0.34)
const MOSS := Color(0.45, 0.5, 0.42)
const STEEL_RED := Color(0.82, 0.18, 0.13)
const WATER := Color(0.03, 0.07, 0.1)
const LINE := Color(0.9, 0.86, 0.7)
## Acabamento (ADR-83): madeira, lata e folhas desbotadas pela névoa verde-azulada.
const LOOK := {"pale": 0.1, "lift": 0.07, "veil": Vector3(0.16, 0.24, 0.36), "grain": 0.26, "gain": 1.1}
const WINDOW := Color(1.0, 0.72, 0.38)

var track: BrejoTrack
var rng := RandomNumberGenerator.new()
var follow: Node3D  ## quem os vaga-lumes acompanham
var _scenery := SceneryBatch.new()
var _far := SceneryBatch.new()
var _glow := SceneryBatch.new()
var _banners := SceneryBatch.new()
var _gantry_s: Array[float] = []  ## pórticos vermelhos: a largada e a segunda maior reta
var _bridge_s := 0.0  ## a ponte do relógio
var _screen_s: Array = []  ## outdoors do lado de fora
var _lamp_s: PackedFloat32Array = []  ## s dos postes (para as poças de luz)
var _fireflies: CPUParticles3D
var _spray: CPUParticles3D
var _aurora_mat: ShaderMaterial
var _kit: StreetKit
var _sky_lanterns: CPUParticles3D


func build(p_track: RingTrack) -> void:
	for step in build_steps(p_track):
		step.call()


## A montagem em partes, na ordem: a tela de início faz uma por quadro, sem travar o menu (ADR-96).
func build_steps(p_track: RingTrack) -> Array[Callable]:
	track = p_track as BrejoTrack
	rng.seed = 3301
	_kit = StreetKit.new(track, 3302)
	_kit.lantern_people = 0.14
	var long := _lines(20.0)
	long.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y - a.x > b.y - b.x)
	_gantry_s = [6.0, (long[1].x + long[1].y) * 0.5]
	_bridge_s = (long[3].x + long[3].y) * 0.5
	for r: Vector2 in [long[0], long[2]]:
		_screen_s.append(track.wrap_s((r.x + r.y) * 0.5))
	var steps: Array[Callable] = [_place_lamps, _build_shanty, _build_arches, _build_floating_market, _build_city, _build_water, _build_banks,
			_build_rail, _build_lamps, _build_gantry, _build_huts, _build_junk, _build_screens, _build_track_panels,
			_build_hut_neon, _build_trees, _build_plank, _build_markings, _build_floor, _build_puddles]
	steps.append_array(_kit.commit_steps(self, shade, LOOK, 1.0))
	steps.append_array([_commit, _commit_cyber, _build_pools, _build_sky, _build_fireflies, _build_sky_lanterns])
	return steps


# --- Ambiente ----------------------------------------------------------------------------------

## Noite (ADR-87): céu azul-tinta com o clarão da cidade no horizonte e a lua. A luz fria e baixa deixa
## as lanternas mandarem na cor; o ambiente das motos fica mais alto que o do cenário, para os
## pilotos saltarem do escuro. As estrelas não pegam névoa (shader próprio).
static func make_environment(parent: Node) -> void:
	var sky := Sky.new()
	sky.sky_material = SceneLook.sky({"top": Color(0.015, 0.025, 0.075), "middle": Color(0.04, 0.07, 0.16), "horizon": Color(0.12, 0.17, 0.27),
			"ground": Color(0.03, 0.05, 0.08), "disc": Color(0.95, 0.92, 0.8), "disc_dir": Vector3(-0.5, 0.42, -0.7), "disc_size": 0.055, "halo": 0.16,
			"cloud": Color(0.09, 0.1, 0.19), "clouds": 0.6, "city": Color(0.24, 0.1, 0.2), "city_height": 0.1})
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.56, 0.78)
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.11, 0.2)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = env
	parent.add_child(world)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	moon.light_color = Color(0.72, 0.82, 1.0)
	moon.light_energy = 0.55
	parent.add_child(moon)
	var warm := DirectionalLight3D.new()  # as lanternas, de um lado só: recorta motos e pilotos
	warm.name = "Lanterns"
	warm.rotation_degrees = Vector3(-24.0, -120.0, 0.0)
	warm.light_color = Color(1.0, 0.58, 0.32)
	warm.light_energy = 0.55
	parent.add_child(warm)


func _p(s: float, x: float, y: float) -> Vector3:
	var w := track.to_world(s, x)
	return Vector3(w.x, y, w.z)


## Luz pintada: quase nada de ambiente, o luar de cima e as poças laranja dos postes.
func shade(p: Vector3, n: Vector3, base: Color) -> Color:
	var l := AMBIENT + MOONLIGHT * (maxf(0.0, n.y) * 0.55)
	l += _kit.light_at(p, n)  # postes, lanternas, telões e neon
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


## Cabe um prédio de `depth` m para fora em `s`? Por fora das curvas que viram para o outro lado, não (ADR-166).
func _fits(s: float, depth: float) -> bool:
	return 1.0 + track.bend_at(s) * depth > 0.45 and absf(track.project(track.to_world(s, depth)).y - depth) < 1.0


## Trechos seguidos onde cabe a vila de fora.
func _spans() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var from := -1.0
	var s := 0.0
	while s <= track.length():
		var ok := s < track.length() - 4.0 and _fits(s, track.half_width + 16.0) and _fits(minf(s + 6.0, track.length() - 1.0), track.half_width + 16.0)
		if ok and from < 0.0:
			from = s + 4.0
		elif not ok and from >= 0.0:
			if s - from > 18.0:
				out.append(Vector2(from, s - 2.0))
			from = -1.0
		s += 2.0
	return out


## Retas de pelo menos `least` m.
func _lines(least: float) -> Array[Vector2]:
	return track.straights.filter(func(r: Vector2) -> bool: return r.y - r.x >= least)


## m até a passarela, por dentro.
func _to_plank(p: Vector3) -> float:
	return -(track.field as NetField).room_at(Vector2(p.x, p.z))


func _place_lamps() -> void:
	var s := 12.0
	while s < track.length() - 10.0:
		_lamp_s.append(s)
		_kit.add_light(_p(s, track.half_width - 0.5, track.bank_height + 5.0), LAMP * 1.6, LAMP_REACH + 3.0)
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
			var c := WATER.lerp(Color(0.05, 0.12, 0.15), rng.randf() * 0.5)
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
		if track.field.guarded(s):
			_scenery.beam(_p(s, -hw - 0.6, -0.1), _p(s, -hw - 0.6, 0.8) + lean, 0.12, 0.12, track.tangent(s), WOOD.darkened(0.15 + rng.randf() * 0.2))
		s += 4.0
	_ribbon(0.0, length, Vector2(hw + 0.3, top + 0.95), Vector2(hw + 0.3, top + 1.1), WOOD)
	_ribbon(0.0, length, Vector2(hw + 0.3, top + 0.5), Vector2(hw + 0.3, top + 0.62), WOOD.darkened(0.1))
	_ribbon(0.0, length, Vector2(-hw - 0.6, 0.66), Vector2(-hw - 0.6, 0.78), WOOD.darkened(0.15), 0.0, null, true)


func _ribbon(s0: float, s1: float, a: Vector2, b: Vector2, color: Color, jitter: float = 0.0, target: SceneryBatch = null, inner_rail: bool = false) -> void:
	var batch := target if target != null else _scenery
	var n := maxi(1, ceili((s1 - s0) / STEP))
	for i in n:
		var u0 := lerpf(s0, s1, float(i) / n)
		var u1 := lerpf(s0, s1, float(i + 1) / n)
		var c := color.darkened(rng.randf() * jitter) if jitter > 0.0 else color
		if inner_rail and not (track.field.guarded(u0) and track.field.guarded(u1)):
			continue  # a boca da passarela é aberta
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
	for s in _gantry_s:
		var y := 7.0
		# Duas torres de treliça vermelha e a viga com os pendões.
		for side: float in [-1.0, 1.0]:
			var x := side * (hw + 1.6)
			var foot := _p(s, x, -0.2 if side < 0.0 else track.bank_height)
			var top := _p(s, x, y + 1.0)
			for k in 4:
				var o := Vector3(0.45 if k % 2 == 0 else -0.45, 0, 0.45 if k < 2 else -0.45)
				_scenery.beam(foot + o, top + o, 0.14, 0.14, track.tangent(s), STEEL_RED)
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


## Bares sobre palafitas entre os sobrados, com o neon deles (ADR-70).
func _build_huts() -> void:
	for s in _hut_s:
		_kit.shop_block(s, track.half_width + 7.2, 2.4, 1.0, 5.2, 1, WATER_Y - 0.5)


# --- Bairro flutuante (ADR-87) --------------------------------------------------------------------

## Do lado de fora: passarela com público e alambrado, e sobrados sobre estacas atrás dela.
func _build_shanty() -> void:
	var hw := track.half_width
	var y := track.bank_height + 0.5
	var spans := _spans()
	for span in spans:
		_hut_s.append(lerpf(span.x, span.y, 0.5 if span.y - span.x < 70.0 else 0.33))
	for span in spans:
		_kit.ribbon(span.x, span.y, Vector2(hw + 1.7, y), Vector2(hw + 7.4, y), WOOD.darkened(0.15))
		_kit.ribbon(span.x, span.y, Vector2(hw + 1.7, y), Vector2(hw + 1.7, y - 0.35), WOOD.darkened(0.35))
		_kit.fence(span.x, span.y, hw + 1.8, y, 1.0, 1.25)
		_kit.crowd_row(span.x, span.y, hw + 2.5, y, 1.0, 0.7, 0.75)
		_kit.crowd_row(span.x, span.y, hw + 3.4, y, 1.0, 0.8, 0.45)
		var u := span.x
		while u < span.y:  # estacas e tábuas soltas
			_kit.solid(u).beam(p_water(u, hw + 2.0), _p(u, hw + 2.0, y), 0.22, 0.22, track.tangent(u), WOOD.darkened(0.45))
			_kit.solid(u).beam(p_water(u, hw + 7.0), _p(u, hw + 7.0, y), 0.22, 0.22, track.tangent(u), WOOD.darkened(0.45))
			u += 4.0
		var s := span.x + 4.0
		var k := 0
		while s < span.y - 3.0:
			var w := _kit.rng.randf_range(5.8, 8.2)
			var free := true
			for h: float in Array(_hut_s) + _screen_s:
				free = free and absf(s - h) > w * 0.5 + 4.0
			if free:
				_kit.shop_block(s, hw + 7.4, y, 1.0, w, 2 + _kit.rng.randi() % 3, WATER_Y - 0.5)
			s += w + _kit.rng.randf_range(0.6, 2.4)
			k += 1
	# Arquibancadas de frente para as retas mais longas, do lado de dentro, sobre a água.
	for span in _lines(26.0):
		var mid := (span.x + span.y) * 0.5
		_kit.stand(mid - 11.0, mid + 11.0, -hw - 4.0, 1.0, -1.0, 5, int(span.x) % 3, WATER_Y - 0.5)
	_kit.clock_bridge(_bridge_s, -hw - 2.6, hw + 2.6, 8.6, WATER_Y, track.bank_height)


func p_water(s: float, x: float) -> Vector3:
	return _p(s, x, WATER_Y - 0.3)


## Arcos de ferro sobre a pista a cada poste, com lanternas de um lado ao outro e cordões em zigue-zague
## entre eles: é o teto aceso do Coliseu, feito de papel.
func _build_arches() -> void:
	var hw := track.half_width
	var top := track.bank_height
	var bridge := _bridge_s
	for i in _lamp_s.size():
		var s := _lamp_s[i] + 10.0
		if absf(s - bridge) < 7.0 or _gantry_s.any(func(g: float) -> bool: return absf(s - g) < 5.0) or not track.field.guarded(s + 3.0) or not track.field.guarded(s - 3.0):
			continue
		_kit.arch(s, -hw - 2.2, hw + 1.3, WATER_Y, top, 6.4, 11.5, StreetKit.IRON.lerp(STEEL_RED, 0.25 * (i % 3)))
		_kit.lantern_string(_p(s, -hw - 1.6, 7.4), _p(s, hw + 0.8, 7.4), 0.75, 1.9, 0.34, 1.5)
		var next := _lamp_s[(i + 1) % _lamp_s.size()] + 10.0
		if next < s or next - s > LAMP_EVERY * 1.5 or (bridge > s and bridge < next):
			continue
		var mid := (s + next) * 0.5
		_kit.solid(mid).pipe(_p(mid, hw + 1.2, top), _p(mid, hw + 1.2, 7.6), 0.07, IRON_POST, true, 5)
		_kit.solid(mid).pipe(_p(mid, -hw - 1.6, WATER_Y), _p(mid, -hw - 1.6, 7.6), 0.07, IRON_POST, true, 5)
		_kit.lantern_string(_p(s, -hw - 1.6, 7.6), _p(mid, hw + 1.2, 7.4), 1.1, 2.5, 0.32, 1.4)
		_kit.lantern_string(_p(mid, hw + 1.2, 7.4), _p(next, -hw - 1.6, 7.6), 1.1, 2.5, 0.32, 1.4)
		for k in 4:  # cordão da mureta, em trechos curtos: um só cortaria a curva por cima da pista
			var u0 := lerpf(s, next, k / 4.0)
			var u1 := lerpf(s, next, (k + 1) / 4.0)
			_kit.solid(u1).pipe(_p(u1, hw + 1.5, top), _p(u1, hw + 1.5, 5.4), 0.05, IRON_POST, true, 4)
			_kit.lantern_string(_p(u0, hw + 1.5, 5.4), _p(u1, hw + 1.5, 5.4), 0.35, 2.2, 0.24)


const IRON_POST := Color(0.36, 0.32, 0.34)
var _floats: Array = []  ## clarões na água: [centro, raio, cor]


## Lado de dentro: sampanas com toldo e lanterna, e lanternas de papel boiando por toda a água.
func _build_floating_market() -> void:
	var hw := track.half_width
	for i in 22:
		var s := track.length() * (i + _kit.rng.randf_range(0.2, 0.8)) / 22.0
		var x := -hw - _kit.rng.randf_range(13.0, 26.0)
		var at := _p(s, x, WATER_Y)
		if track.project(at).y > -hw - 8.0 or _to_plank(at) < 5.0:
			continue
		_sampan(at, track.angle_at(s) + _kit.rng.randf_range(-0.5, 0.5))
	for i in 210:
		var s := _kit.rng.randf() * track.length()
		var inside := _kit.rng.randf() < 0.75
		var x := -hw - _kit.rng.randf_range(3.5, 34.0) if inside else hw + _kit.rng.randf_range(15.0, 30.0)
		var c := _p(s, x, WATER_Y + 0.28)
		if absf(track.project(c).y) < hw + 3.0 or _to_plank(c) < 1.0:
			continue
		var color: Color = StreetKit.PAPER[i % 3]
		var b := _kit.solid(s)
		b.box(c, Basis(Vector3.UP, _kit.rng.randf() * TAU) * Basis.from_scale(Vector3(0.24, 0.24, 0.24)), color, false)
		b.box(c - Vector3.UP * 0.25, Basis.from_scale(Vector3(0.36, 0.04, 0.36)), Color(0.14, 0.08, 0.06), false)
		_kit.halo(c, 1.8, color * 0.5)
		_floats.append([Vector3(c.x, WATER_Y + 0.02, c.z), 2.1, color])


func _sampan(c: Vector3, yaw: float) -> void:
	var b := _kit.solid(track.project(c).x)
	var r := Basis(Vector3.UP, -yaw)
	var fwd := r * Vector3.FORWARD
	var side := r * Vector3.RIGHT
	var hull := Color(0.4, 0.26, 0.2)
	b.box(c + Vector3.UP * 0.2, Basis(side * 0.85, Vector3.UP * 0.35, fwd * 2.4), hull)
	for e: float in [-1.0, 1.0]:  # proa e popa erguidas
		var a := c + fwd * e * 2.4 + Vector3.UP * 0.55
		var tip := c + fwd * e * 3.7 + Vector3.UP * 1.0
		b.quad(a - side * 0.85, a + side * 0.85, tip + side * 0.3, tip - side * 0.3, hull.lightened(0.1), true, Rect2(0, 0, 1, 1), Vector3.UP)
		b.quad(a - side * 0.85 - Vector3.UP * 0.7, a + side * 0.85 - Vector3.UP * 0.7, tip + side * 0.3, tip - side * 0.3, hull.darkened(0.2), true, Rect2(0, 0, 1, 1), fwd * e)
	# Cobertura curva de esteira.
	for k in 5:
		var a0 := PI * k / 5.0
		var a1 := PI * (k + 1) / 5.0
		var o0 := side * cos(a0) * 0.95 + Vector3.UP * (0.6 + sin(a0) * 1.15)
		var o1 := side * cos(a1) * 0.95 + Vector3.UP * (0.6 + sin(a1) * 1.15)
		b.quad(c + o0 - fwd * 1.2, c + o1 - fwd * 1.2, c + o1 + fwd * 1.2, c + o0 + fwd * 1.2, Color(0.62, 0.48, 0.3).darkened(0.12 * (k % 2)), true, Rect2(0, 0, 1, 1), (o0 + o1 - Vector3.UP * 1.2).normalized())
	for e: float in [-1.0, 1.0]:
		var pole := c + fwd * e * 2.2 + Vector3.UP * 0.5
		b.pipe(pole, pole + Vector3.UP * 1.9, 0.04, IRON_POST, true, 3)
		_kit.lantern(pole + Vector3.UP * 1.6, 0.26, StreetKit.PAPER[0 if e > 0.0 else 2], 0.6)
	_kit.add_light(c + Vector3.UP * 2.0, Color(1.5, 0.75, 0.35), 8.0)
	_kit.person(c + fwd * 1.8 + Vector3.UP * 0.5, -fwd)
	_floats.append([Vector3(c.x, WATER_Y + 0.02, c.z), 5.0, Color(1.0, 0.5, 0.2)])


## A cidade em volta do brejo: torres acesas acima das árvores e trânsito no céu.
func _build_city() -> void:
	for i in 78:
		var a := TAU * i / 78.0 + _kit.rng.randf_range(-0.03, 0.03)
		var r := _kit.rng.randf_range(230.0, 420.0)
		var w := _kit.rng.randf_range(16.0, 32.0)
		_kit.tower(Vector3(cos(a) * r, WATER_Y, sin(a) * r), Vector2(w, w * _kit.rng.randf_range(0.7, 1.1)), _kit.rng.randf_range(45.0, 125.0) + r * 0.08, Color(0.8, 0.82, 1.0))
	for lane: Array in [[Vector3(-190, 58, 340), Vector3(-170, 52, -340), 22], [Vector3(200, 70, -340), Vector3(230, 62, 340), 22], [Vector3(-330, 84, -190), Vector3(330, 78, -210), 20]]:
		_kit.sky_lane(lane[0], lane[1], lane[2], 34.0)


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


## Ponto na água longe da pista e das palafitas. `side` −1 dentro, +1 fora.
func _spot(side: float, near: float, far: float) -> Vector3:
	for attempt in 30:
		var s := rng.randf() * track.length()
		var x := side * (track.half_width + rng.randf_range(near, far))
		var p := _p(s, x, WATER_Y)
		if absf(track.project(p).y) < track.half_width + near * 0.8 or _to_plank(p) < 5.0:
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
		if rng.randf() < 0.55 and track.field.guarded(s) and track.field.guarded(s + 8.0):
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
		var side := -1.0 if k % 2 == 0 and track.field.guarded(s) else 1.0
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
		_kit.add_light(center + face * 1.5, NEON[(k + 2) % NEON.size()] * 0.35, SIGN_REACH)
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
	var spots := []
	for s in _screen_s:
		spots.append([s, 1.0])
	for k in 5:  # por dentro, longe da passarela e das arquibancadas
		var s := track.length() * (k + 0.5) / 5.0
		while _to_plank(_p(s, -track.half_width - 13.0, 0.0)) < 12.0 or _lines(26.0).any(func(r: Vector2) -> bool: return s > r.x - 6.0 and s < r.y + 6.0):
			s += 4.0
		spots.append([s, -1.0])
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
		_kit.add_light(center + face * 3.0, NEON[i % NEON.size()], SIGN_REACH)
		_reflections.append([center, face, w, NEON[i % NEON.size()]])
	# Um outdoor tombado, meio afundado e ainda falhando.
	var p := _spot(-1.0, 18.0, 30.0)
	if p != Vector3.INF:
		var b := Basis.from_euler(Vector3(-1.1, rng.randf() * TAU, 0.2))
		var c := p + Vector3.UP * 1.2
		_junk.box(c - b.z * 0.25, Basis(b.x * 5.3, b.y * 2.8, b.z * 0.2), Color(0.12, 0.12, 0.13))
		_screens.append([c + b.z * 0.02, b.x * 5.0, b.y * 2.5, NEON[1], 0.93])
		_kit.add_light(c + b.z * 2.0, NEON[1], SIGN_REACH)
	# Letreiros de LED nos pórticos vermelhos (faixa corrida por cima da pista).
	for gs in _gantry_s:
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
		var front := c - out * 2.0 + Vector3.UP * 4.0
		_flicker_box(front, Basis(out * 0.03, Vector3.UP * 0.05, fwd * 1.6), col, phase)
		_flicker_box(front - Vector3.UP * 0.35, Basis(out * 0.03, Vector3.UP * 0.05, fwd * 1.6), col, phase)
		for k in 4:
			_flicker_box(front + fwd * (-1.2 + 0.8 * k) - Vector3.UP * 0.17, Basis(out * 0.03, Vector3.UP * 0.12, fwd * 0.05), col, phase)
		_kit.add_light(front - out * 2.0, col * 0.6, SIGN_REACH)


func _flicker_box(center: Vector3, basis: Basis, color: Color, phase: float) -> void:
	_flickers.append([center, basis, color, phase])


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
	while placed < 100 and tries < 2000:
		tries += 1
		var s := rng.randf() * length
		var side := -1.0 if rng.randf() < 0.45 else 1.0
		var x := side * (track.half_width + rng.randf_range(13.0, 70.0))
		var p := _p(s, x, WATER_Y)
		# Longe da pista (o miolo é o pântano entre as retas) e das palafitas.
		var q := track.project(p)
		if absf(q.y) < track.half_width + (17.0 if q.y > 0.0 else 9.0) or _to_plank(p) < 7.0:
			continue  # nem dentro dos sobrados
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


## A PASSARELA (ADR-166): tábuas velhas sobre estacas, sem guarda-corpo. A beira tem um fio de luz e lanternas
## baixas: é por ali que se cai.
func _build_plank() -> void:
	var f := track.field as NetField
	var a := f.at3(0)
	var w := (f.at3(1) - a).normalized()
	var v := Vector3(-w.z, 0.0, w.x)
	var long := a.distance_to(f.at3(1))
	var u := -NetField.OVERLAP
	var k := 0
	while u < long + NetField.OVERLAP:
		var h := f.half_at(0, clampf(u, 0.0, long))
		var c := a + w * (u + 0.42)
		c.y = f.height(c.x, c.z)
		var b := _kit._solid[_kit.chunk_at(c)]
		var tone := WOOD.darkened(rng.randf() * 0.4).lightened(0.06)
		var off := rng.randf_range(-0.12, 0.12)
		b.box(c + v * off - Vector3.UP * 0.05, Basis(v * h, Vector3.UP * 0.05, w * 0.38), tone)
		if k % 5 == 0:
			for e: float in [-1.0, 1.0]:
				var foot := c + v * (h - 0.3) * e
				b.pipe(Vector3(foot.x, WATER_Y - 0.4, foot.z), foot - Vector3.UP * 0.1, 0.17, BARK.darkened(0.2), true, 5)
			b.beam(c - v * h - Vector3.UP * 0.22, c + v * h - Vector3.UP * 0.22, 0.2, 0.16, Vector3.UP, WOOD.darkened(0.5))
		if u > 0.0 and u < long:
			for e: float in [-1.0, 1.0]:
				b.box(c + v * (h + 0.06) * e, Basis(v * 0.05, Vector3.UP * 0.05, w * 0.42), LAMP * 0.9, false)
		if k % 10 == 4 and u > 3.0 and u < long - 3.0:
			for e: float in [-1.0, 1.0]:
				var post := c + v * (h + 0.35) * e
				b.pipe(Vector3(post.x, WATER_Y - 0.4, post.z), post + Vector3.UP * 0.9, 0.07, IRON_POST, true, 4)
				_kit.lantern(post + Vector3.UP * 0.75, 0.24, StreetKit.PAPER[1], 0.5)
				_kit.add_light(post + Vector3.UP * 1.0, LAMP, 8.0)
				_floats.append([Vector3(post.x, WATER_Y + 0.02, post.z), 3.0, Color(1.0, 0.5, 0.2)])
		u += 0.84
		k += 1


# --- Chão --------------------------------------------------------------------------------------

## Faixas pintadas, já gastas.
func _build_markings() -> void:
	var length := track.length()
	var s := 0.0
	while s < length - 3.0:
		if rng.randf() > 0.15:
			_scenery.quad(_p(s, -0.15, 0.03), _p(s + 3.0, -0.15, 0.03), _p(s + 3.0, 0.15, 0.03), _p(s, 0.15, 0.03), Color(0.62, 0.58, 0.5).darkened(rng.randf() * 0.35), false)
		s += 8.0


## Asfalto com LUZ DE VERDADE (shader com luz): os faróis e os postes aparecem nele, e ele
## brilha molhado. A cor de base vai no vértice; a poça de luz dos postes, no alfa (vira brilho).
const FLOOR_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 lamp : source_color = vec3(1.0, 0.55, 0.2);
uniform float wet = 0.5;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
#include "res://src/tracks/street_reflection.gdshaderinc"
varying vec3 world_pos;
varying vec4 lane;
varying float bend;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lane = CUSTOM0;
	bend = UV2.x;
}
void fragment() {
	float fine = texture(detail_tex, world_pos.xz * 0.6).r;
	vec4 wide = texture(detail_tex, world_pos.xz * 0.045);
	ALBEDO = COLOR.rgb * (1.0 + (fine - 0.5) * 0.3 + (wide.g - 0.5) * 0.5);
	// O que as lanternas pintam no chão (cor do vértice) e o reflexo delas no molhado (ADR-87).
	vec2 ripple = texture(detail_tex, world_pos.xz * 0.13).rg - 0.5;
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	EMISSION = lamp * COLOR.a * 0.12 + ALBEDO * 0.55;
	EMISSION += street_glow_lane(world_pos, CAMERA_POSITION_WORLD, up.y < 0.0 ? -up : up, ripple, lane, bend) * (0.45 + 1.1 * wide.b);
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
				base = base.lerp(MUD, 0.4)  # remendos de barro
			var l := _kit.light_at(p + Vector3.UP * 0.05, Vector3.UP)
			base = Color(minf(base.r * (0.75 + l.r * 0.55), 1.0), minf(base.g * (0.75 + l.g * 0.55), 1.0), minf(base.b * (0.8 + l.b * 0.55), 1.0))
			row.append(p)
			crow.append(Color(base.r, base.g, base.b, lamp_glow(p)))
		grid.append(row)
		tint.append(crow)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var lanes := PackedFloat32Array()
	var curve := PackedVector2Array()
	for i in segments:
		for j in columns.size() - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var s := length * (i + corner.x) / segments
				verts.append(grid[i + corner.x][j + corner.y])
				colors.append(tint[i + corner.x][j + corner.y])
				normals.append(track.surface_normal(s, columns[j + corner.y]))
				_lane(lanes, curve, s, columns[j + corner.y])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = lanes
	arrays[Mesh.ARRAY_TEX_UV2] = curve
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var node := MeshInstance3D.new()
	node.name = "Floor"
	node.mesh = mesh
	var shader := ShaderCache.from_code(FLOOR_SHADER)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("lamp", LAMP)
	_set_glow(m)
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## O que o reflexo precisa saber da pista em cada vértice: o lado de fora, a posição e a curva.
func _lane(lanes: PackedFloat32Array, curve: PackedVector2Array, s: float, x: float) -> void:
	var out := track.outward(s)
	lanes.append_array([out.x, out.z, x, s])
	curve.append(Vector2(track.bend_at(s), 0.0))


func _set_glow(m: ShaderMaterial) -> void:
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	var glow := {"wall_out": track.half_width + 3.0, "wall_in": track.half_width + 3.0, "glow_height": 5.6, "glow_step": 2.7, "glow_neon": 0.3, "glow_power": 1.1}
	for key: String in glow:
		m.set_shader_parameter(key, glow[key])


## Poças: espelho das lanternas, com a beira clara para se ver de longe (é uma regra do mapa).
const PUDDLE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
#include "res://src/tracks/street_reflection.gdshaderinc"
varying vec3 world_pos;
varying vec4 lane;
varying float bend;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lane = CUSTOM0;
	bend = UV2.x;
}
void fragment() {
	vec2 ripple = texture(detail_tex, world_pos.xz * 0.2 + TIME * 0.02).rg - 0.5;
	float rim = 1.0 - smoothstep(0.0, 0.07, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_pos);
	float graze = pow(1.0 - clamp(v.y, 0.0, 1.0), 4.0);
	ALBEDO = vec3(0.03, 0.05, 0.08);
	ROUGHNESS = 0.06;
	SPECULAR = 1.0;
	METALLIC = 0.2;
	EMISSION = mix(vec3(0.015, 0.05, 0.07), vec3(0.08, 0.2, 0.24), graze) + vec3(0.12, 0.3, 0.34) * rim;
	EMISSION += street_glow_lane(world_pos, CAMERA_POSITION_WORLD, vec3(0.0, 1.0, 0.0), ripple, lane, bend) * 1.9;
}
"""


func _build_puddles() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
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
				var at := track.project(pair[0])
				var out := track.outward(at.x)
				st.set_normal(Vector3.UP)
				st.set_uv(pair[1])
				st.set_uv2(Vector2(track.bend_at(at.x), 0.0))
				st.set_custom(0, Color(out.x, out.z, at.y, at.x))
				st.add_vertex(pair[0])
	var node := MeshInstance3D.new()
	node.name = "Puddles"
	node.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(PUDDLE_SHADER)
	_set_glow(m)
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
	if SHOW_AURORA:
		_build_aurora()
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


## Cortinas em arco, altas e longe, que ondulam (shader).
func _build_aurora() -> void:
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


## Lanternas de papel subindo devagar no céu, em volta de quem corre.
func _build_sky_lanterns() -> void:
	_sky_lanterns = CPUParticles3D.new()
	_sky_lanterns.name = "SkyLanterns"
	_sky_lanterns.amount = 70
	_sky_lanterns.lifetime = 40.0
	_sky_lanterns.preprocess = 40.0
	_sky_lanterns.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sky_lanterns.emission_ring_axis = Vector3.UP
	_sky_lanterns.emission_ring_height = 4.0
	_sky_lanterns.emission_ring_radius = 170.0
	_sky_lanterns.emission_ring_inner_radius = 35.0
	_sky_lanterns.direction = Vector3.UP
	_sky_lanterns.spread = 14.0
	_sky_lanterns.initial_velocity_min = 1.1
	_sky_lanterns.initial_velocity_max = 2.2
	_sky_lanterns.gravity = Vector3(0.02, 0.0, 0.01)
	_sky_lanterns.scale_amount_min = 0.8
	_sky_lanterns.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.8, 1.0])
	fade.colors = PackedColorArray([Color.BLACK, Color.WHITE, Color.WHITE, Color.BLACK])
	_sky_lanterns.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(3.4, 3.4)
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(SKY_LANTERN_SHADER)
	quad.material = m
	_sky_lanterns.mesh = quad
	_sky_lanterns.position.y = 4.0
	add_child(_sky_lanterns)


## Uma lanterna de papel e o clarão dela num quadrado só, de frente para a câmera.
const SKY_LANTERN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float glow = pow(max(0.0, 1.0 - length(c)), 2.5);
	float wide = 0.17 - 0.05 * smoothstep(-0.2, 0.25, c.y);
	float body = smoothstep(wide, wide - 0.03, abs(c.x)) * smoothstep(0.25, 0.22, abs(c.y));
	vec3 paper = mix(vec3(1.0, 0.36, 0.1), vec3(1.0, 0.85, 0.45), smoothstep(-0.25, 0.25, c.y));
	ALBEDO = (paper * body + vec3(1.0, 0.42, 0.14) * glow * 0.45) * COLOR.rgb;
}
"""


## Clarão das lanternas na água: discos aditivos rentes à superfície, tremidos.
const POOL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
varying vec3 world_pos;
void vertex() { world_pos = VERTEX; }
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	c += 0.12 * vec2(sin(world_pos.z * 5.0 + TIME * 1.6), sin(world_pos.x * 4.0 - TIME * 1.3));
	float d = max(0.0, 1.0 - length(c));
	ALBEDO = COLOR.rgb * d * d * (0.7 + 0.3 * sin(world_pos.x * 7.0 + world_pos.z * 9.0 + TIME * 2.0)) * 0.55;
}
"""


func _build_pools() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in _floats:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(f[2])
			st.set_uv(c)
			st.add_vertex((f[0] as Vector3) + Vector3(c.x * 2.0 - 1.0, 0.0, c.y * 2.0 - 1.0) * float(f[1]))
	_add_shader_mesh(st.commit(), POOL_SHADER, "Pools")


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
