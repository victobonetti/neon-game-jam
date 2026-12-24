extends "res://src/weapons/sword_model.gd"
## Machado do Vazio (ADR-89): bastão preto com um gancho curto na ponta. Guardado, é só isso. Na mão ele
## acende: do gancho sai uma lâmina de luz em meia-lua, como a da espada (ADR-94): miolo quase branco e
## uma casca roxa rente a ele. O contorno ferve sem parar (`void_core`, `void_energy`); carregado, ferve mais.
## Mesma interface do SwordModel (pose, charge, swinging).
## A lâmina fica em +X, que vai na frente do golpe.

const VIOLET := Color(0.62, 0.16, 1.0)
const CORE := preload("res://src/weapons/void_core.gdshader")
const SHELL := preload("res://src/weapons/void_energy.gdshader")
const IGNITE := 0.35  ## s para acender
const ROLL_REST := 0.5  ## rad: quanto a lâmina deita em repouso
const ROLL_SWING := -0.7  ## no golpe: o gume na frente, aberto o bastante para quem pilota ver a lâmina
const RADIUS := 0.78  ## m da haste ao gume
const SPREAD := 1.36  ## rad para cada lado: quase meia-volta de gume

var tint := VIOLET
var twin := false  ## uma lâmina de cada lado da haste (o machado do Antípoda, ADR-115)
var lit := 0.0
var grow := 1.0  ## tamanho da energia (ABISMO FUNDO)
var _body: Node3D
var _edge: Node3D  ## só a energia
var _shell_mat: ShaderMaterial
var _heart_mat: ShaderMaterial
var _veins: StandardMaterial3D
var _motes: CPUParticles3D


func _ready() -> void:
	glow_color = tint
	_body = Node3D.new()
	add_child(_body)
	var full := length / 1.12 + 0.45  # bastão inteiro: a mão fica a ~0,3 m do pé: o que sobra atrás não tapa a vista
	var head := -(full - 0.45)
	var black := LowPoly.material(Color(0.035, 0.032, 0.045), 0.75)
	var steel := LowPoly.material(Color(0.13, 0.12, 0.16), 0.9)
	var wrap := LowPoly.material(Color(0.09, 0.07, 0.11), 0.0, 0.0, LowPoly.Finish.CLOTH)
	# Haste facetada, um pouco mais grossa na cabeça, com pé em ponta.
	LowPoly.part(_body, LowPoly.lathe(Vector3.ZERO, Vector3.FORWARD, PackedVector2Array([Vector2(-0.34, 0.0), Vector2(-0.29, 0.016), Vector2(-0.27, 0.0272), Vector2(-0.22, 0.0272), Vector2(-0.21, 0.02),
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
	for turn: float in ([0.0, PI] if twin else [0.0]):
		LowPoly.part(_body, LowPoly.plate(PackedVector2Array([Vector2(-0.045, head + 0.09), Vector2(0.03, head + 0.1), Vector2(0.15, head + 0.045), Vector2(0.185, head + 0.075), Vector2(0.175, head + 0.005), Vector2(0.13, head - 0.02), Vector2(0.03, head - 0.035), Vector2(-0.03, head - 0.03)]),
				0.05, 0.01, Transform3D(Basis(Vector3.BACK, turn) * Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)), black)
	for x: float in [0.0, 0.085]:
		for side: float in [-1.0, 1.0]:
			LowPoly.part(_body, LowPoly.bolt(Vector3(x, side * 0.025, head + 0.03), Vector3.UP * side, 0.011, 0.006), steel)
	LowPoly.fuse(_body, [], GunModel.INK)
	# Frisos que acendem junto com a lâmina.
	_veins = LowPoly.material(tint, 0.0, 1.0) as StandardMaterial3D
	for k in 4:
		var out := Vector3(cos(TAU * k / 4.0 + 0.39), sin(TAU * k / 4.0 + 0.39), 0.0)
		LowPoly.part(_body, LowPoly.box(out * 0.0225 + Vector3(0, 0, head * 0.56), Vector3(0.006, 0.006, -head * 0.24), Basis(Vector3.BACK, TAU * k / 4.0 + 0.39)), _veins)
	LowPoly.part(_body, LowPoly.box(Vector3(0.168, 0.0, head + 0.03), Vector3(0.012, 0.034, 0.05)), _veins)
	# A lâmina (ADR-94): miolo quase branco e, em volta, uma casca de luz rente a ele.
	_edge = Node3D.new()
	_edge.position = Vector3(0, 0, head + 0.03)
	_body.add_child(_edge)
	_heart_mat = _light(CORE)
	_shell_mat = _light(SHELL)
	if twin:
		_heart_mat.set_shader_parameter("deep", Vector3(0.02, 0.22, 1.0))
		_heart_mat.set_shader_parameter("bright", Vector3(0.35, 0.75, 1.0))
		_shell_mat.set_shader_parameter("veil_color", Vector3(0.08, 0.4, 1.0))
	for turn: float in ([0.0, PI] if twin else [0.0]):
		for part: MeshInstance3D in [LowPoly.part(_edge, _crescent(0.0, 0.02), _heart_mat), LowPoly.part(_edge, _crescent(0.075, 0.06), _shell_mat)]:
			part.rotation.z = turn
	# Poucas fagulhas, saindo do gume.
	_motes = CPUParticles3D.new()
	_motes.amount = 12
	_motes.lifetime = 0.35
	_motes.local_coords = false
	_motes.position = Vector3(RADIUS, 0, 0)
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(0.04, 0.02, 0.5)
	_motes.gravity = Vector3(0, 1.0, 0)
	_motes.spread = 180.0
	_motes.initial_velocity_min = 0.3
	_motes.initial_velocity_max = 1.6
	_motes.scale_amount_min = 0.4
	_motes.mesh = ImpactFx.spark_mesh(0.01, 0.08, tint.lerp(Color.WHITE, 0.45))
	_motes.particle_flag_align_y = true
	_motes.emitting = false
	_edge.add_child(_motes)
	_swing_trail = _Trail.new()
	_swing_trail.life = 0.2
	_swing_trail.color = tint
	add_child(_swing_trail)
	_body.rotation.z = ROLL_REST
	_apply_energy()


## Meia-lua de machado, grossa no meio e afiada no gume, no plano X (para fora) e Z (−Z = ponta).
## `out`: quanto passa do gume; `thick`: meia espessura. UV.x = lado (−1 a 1), UV.y = 0 na raiz, 1 no gume;
## UV2 = direção para fora, para o shader empurrar o contorno.
static func _crescent(out: float, thick: float) -> ArrayMesh:
	const STEPS := 44
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS + 1:
		var side := i / float(STEPS) * 2.0 - 1.0
		var a := side * SPREAD
		var away := Vector2(cos(a), sin(a))
		var end := absf(side)
		var rim := RADIUS * (1.0 + 0.1 * end * end)  # os chifres abrem um pouco
		var root := lerpf(0.1, rim, pow(end, 1.7))  # e a raiz fecha até eles
		var fat := thick * (1.0 - 0.85 * end * end)
		var over := out * (1.0 - 0.6 * end)
		for p: Array in [[root - over * 0.5, 0.0, 0.0], [lerpf(root, rim, 0.45), fat, 0.45], [rim + over, 0.0, 1.0], [lerpf(root, rim, 0.45), -fat, 0.45]]:
			st.set_uv(Vector2(side, p[2]))
			st.set_uv2(away)
			st.add_vertex(Vector3(away.x * float(p[0]), p[1], -away.y * float(p[0])))
	for i in STEPS:
		for k in 4:
			var a := i * 4 + k
			var b := i * 4 + (k + 1) % 4
			for v: int in [a, b, b + 4, a, b + 4, a + 4]:
				st.add_index(v)
	return st.commit()


static func _light(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	return m


## O gume (+X) sempre vai na frente da varrida; em repouso, fica de lado para quem pilota.
func grip_basis(dir: Vector3) -> Basis:
	var z := -dir.normalized()
	var x := dir.cross(Vector3.UP)
	x = Vector3.RIGHT if x.length() < 0.05 else x.normalized()
	return Basis(x, z.cross(x).normalized(), z)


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
	_swing_trail.sample(_edge.to_global(Vector3(0.1, 0, RADIUS * 0.6)), _edge.to_global(Vector3(RADIUS * 0.4, 0, -RADIUS)), swinging and out, real)


## Na mão, acende aos poucos; guardada, apaga na hora.
func burn(in_hand: bool, dt: float) -> void:
	lit = minf(1.0, lit + dt / IGNITE) if in_hand else 0.0


func _apply_energy() -> void:
	var unstable := clampf(charge + (0.35 if swinging else 0.0), 0.0, 1.0)
	for m: ShaderMaterial in [_heart_mat, _shell_mat]:
		m.set_shader_parameter("unstable", unstable)
	_edge.visible = lit > 0.0
	# Estoura para fora ao acender e assenta; carregada, cresce um pouco.
	_edge.scale = Vector3.ONE * maxf(0.01, grow * (1.0 + 0.12 * charge) * (lit + 0.9 * lit * (1.0 - lit)))
	_veins.emission_energy_multiplier = lit * (1.2 + 2.0 * charge)
	_veins.albedo_color = Color(0.05, 0.03, 0.07).lerp(tint, lit)
