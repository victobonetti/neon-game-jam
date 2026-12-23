extends "res://src/weapons/sword_model.gd"
## Machado do Vazio (ADR-89): bastão preto com um gancho curto na ponta. Guardado, é só isso. Na mão ele
## acende: do gancho jorra uma meia-lua de plasma roxo que nunca para quieta. Ela é só energia: a forma sai
## do shader (`void_energy.gdshader`), não de uma malha. Carregado, fica maior e mais instável.
## Mesma interface do SwordModel (pose, charge, swinging).
## A lâmina fica em +X: de lado em repouso, para quem pilota vê-la inteira, e para a frente no golpe.

const VIOLET := Color(0.62, 0.16, 1.0)
const ENERGY := preload("res://src/weapons/void_energy.gdshader")
const IGNITE := 0.35  ## s para acender
const ROLL_REST := 1.25  ## rad: quanto a lâmina gira para o lado em repouso
const ROLL_SWING := 0.5  ## no golpe: para a frente, ainda um pouco aberta para quem pilota
const SHEETS := [-0.3, -0.1, 0.1, 0.3]  ## rad: folhas de energia em leque em volta da haste

var lit := 0.0
var grow := 1.0  ## tamanho da energia (ABISMO FUNDO)
var _body: Node3D
var _energy_mat: ShaderMaterial
var _veins: StandardMaterial3D
var _motes: CPUParticles3D


func _ready() -> void:
	glow_color = VIOLET
	_body = Node3D.new()
	add_child(_body)
	var full := length / 1.12 + 0.45  # bastão inteiro: a mão fica a ~0,45 m do pé
	var head := -(full - 0.45)
	var black := LowPoly.material(Color(0.035, 0.032, 0.045), 0.75)
	var steel := LowPoly.material(Color(0.13, 0.12, 0.16), 0.9)
	var wrap := LowPoly.material(Color(0.09, 0.07, 0.11), 0.0, 0.0, LowPoly.Finish.CLOTH)
	# Haste facetada, um pouco mais grossa na cabeça, com pé em ponta.
	LowPoly.part(_body, LowPoly.lathe(Vector3.ZERO, Vector3.FORWARD, PackedVector2Array([Vector2(-0.52, 0.0), Vector2(-0.45, 0.016), Vector2(-0.42, 0.0272), Vector2(-0.36, 0.0272), Vector2(-0.35, 0.02),
			Vector2(-0.16, 0.02), Vector2(0.2, 0.02), Vector2(-head * 0.6, 0.0232), Vector2(-head - 0.1, 0.0272), Vector2(-head, 0.024), Vector2(-head + 0.012, 0.0)]), 8), black)
	var grip := PackedVector2Array([Vector2(-0.17, 0.0208)])
	for i in 11:  # fita enrolada onde a mão segura
		grip.append(Vector2(-0.165 + i * 0.03, 0.0252))
		grip.append(Vector2(-0.165 + i * 0.03 + 0.024, 0.0236))
	grip.append(Vector2(0.17, 0.0208))
	LowPoly.part(_body, LowPoly.lathe(Vector3.ZERO, Vector3.FORWARD, grip, 12), wrap)
	for z: float in [0.2, -head * 0.42, -head * 0.7, -head - 0.2]:  # anéis
		LowPoly.part(_body, LowPoly.lathe(Vector3(0, 0, -z), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.0208), Vector2(0.006, 0.032), Vector2(0.034, 0.032), Vector2(0.04, 0.0208)]), 8), steel)
	# O gancho: braço curto para o lado da lâmina, com a garra que prende a energia.
	LowPoly.part(_body, LowPoly.plate(PackedVector2Array([Vector2(-0.045, head + 0.09), Vector2(0.03, head + 0.1), Vector2(0.15, head + 0.045), Vector2(0.185, head + 0.075), Vector2(0.175, head + 0.005), Vector2(0.13, head - 0.02), Vector2(0.03, head - 0.035), Vector2(-0.03, head - 0.03)]),
			0.05, 0.01, Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)), black)
	for x: float in [0.0, 0.085]:
		for side: float in [-1.0, 1.0]:
			LowPoly.part(_body, LowPoly.bolt(Vector3(x, side * 0.025, head + 0.03), Vector3.UP * side, 0.011, 0.006), steel)
	LowPoly.fuse(_body, [], GunModel.INK)
	# Frisos que acendem junto com a lâmina.
	_veins = LowPoly.material(VIOLET, 0.0, 1.0) as StandardMaterial3D
	for k in 4:
		var out := Vector3(cos(TAU * k / 4.0 + 0.39), sin(TAU * k / 4.0 + 0.39), 0.0)
		LowPoly.part(_body, LowPoly.box(out * 0.0225 + Vector3(0, 0, head * 0.56), Vector3(0.006, 0.006, -head * 0.24), Basis(Vector3.BACK, TAU * k / 4.0 + 0.39)), _veins)
	LowPoly.part(_body, LowPoly.box(Vector3(0.168, 0.0, head + 0.03), Vector3(0.012, 0.034, 0.05)), _veins)
	_energy_mat = ShaderMaterial.new()
	_energy_mat.shader = ENERGY
	_energy_mat.set_shader_parameter("noise_tex", _noise())
	LowPoly.part(_body, _sheets(Vector3(0.0, 0.0, head + 0.03), 0.12), _energy_mat)
	# Fagulhas que escapam e ficam para trás na pista.
	_motes = CPUParticles3D.new()
	_motes.amount = 26
	_motes.lifetime = 0.45
	_motes.local_coords = false
	_motes.position = Vector3(0.5, 0, head)
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.55
	_motes.gravity = Vector3(0, 1.5, 0)
	_motes.spread = 180.0
	_motes.initial_velocity_min = 0.5
	_motes.initial_velocity_max = 2.5
	_motes.scale_amount_min = 0.4
	_motes.mesh = ImpactFx.spark_mesh(0.014, 0.08, Color(0.8, 0.4, 1.0))
	_motes.particle_flag_align_y = true
	_motes.emitting = false
	_body.add_child(_motes)
	_swing_trail = _Trail.new()
	_swing_trail.life = 0.28
	_swing_trail.color = VIOLET
	add_child(_swing_trail)
	_body.rotation.z = ROLL_REST
	_apply_energy()


## Folhas planas em leque em volta do eixo da haste, todas saindo do gancho. UV em metros (ver o shader).
static func _sheets(at: Vector3, start: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in SHEETS.size():
		var out := Vector3(cos(SHEETS[k]), sin(SHEETS[k]), 0.0)
		for c: Vector2 in [Vector2(-0.35, -1.4), Vector2(1.45, -1.4), Vector2(1.45, 1.4), Vector2(-0.35, -1.4), Vector2(1.45, 1.4), Vector2(-0.35, 1.4)]:
			st.set_uv(c)
			st.set_uv2(Vector2(k * 1.7, 0.0))
			st.add_vertex(at + Vector3(start, 0, 0) + out * c.x + Vector3.FORWARD * c.y)
	return st.commit()


static var _noise_tex: ImageTexture


## Três ruídos suaves e independentes (r, g, b) que se repetem sem emenda, com contraste cheio.
static func _noise() -> ImageTexture:
	if _noise_tex != null:
		return _noise_tex
	const SIZE := 128
	var layers: Array[Image] = []
	for k in 3:
		var n := FastNoiseLite.new()
		n.seed = 89 + k
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.028
		n.fractal_octaves = 2
		layers.append(n.get_seamless_image(SIZE, SIZE))
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			img.set_pixel(x, y, Color(layers[0].get_pixel(x, y).r, layers[1].get_pixel(x, y).r, layers[2].get_pixel(x, y).r))
	img.generate_mipmaps()
	_noise_tex = ImageTexture.create_from_image(img)
	return _noise_tex


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	if _body == null or not is_inside_tree():
		return
	var out := is_visible_in_tree()
	if out and lit <= 0.0:
		Sfx.play_at(self, &"void_on", global_position, -7.0)
	burn(out, real)
	_motes.emitting = out
	_body.rotation.z = lerpf(_body.rotation.z, ROLL_SWING if swinging else ROLL_REST, 1.0 - exp(-real * (30.0 if swinging else 9.0)))
	_apply_energy()
	_swing_trail.width_mult = trail_scale
	_swing_trail.sample(to_global(Vector3(0, 0, -length * 0.6)), to_global(Vector3(0, 0, -length * 1.25)), swinging and out, real)


## Na mão, acende aos poucos; guardada, apaga na hora.
func burn(in_hand: bool, dt: float) -> void:
	lit = minf(1.0, lit + dt / IGNITE) if in_hand else 0.0


func _apply_energy() -> void:
	_energy_mat.set_shader_parameter("lit", lit)
	_energy_mat.set_shader_parameter("grow", grow)
	_energy_mat.set_shader_parameter("unstable", clampf(charge + (0.35 if swinging else 0.0), 0.0, 1.0))
	_veins.emission_energy_multiplier = lit * (1.2 + 2.0 * charge)
	_veins.albedo_color = Color(0.05, 0.03, 0.07).lerp(VIOLET, lit)
