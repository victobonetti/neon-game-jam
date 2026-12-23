extends Node3D
## Espada de neon (ADR-63): cabo curto de aço com fita, guarda em cruz, emissor e a lâmina enorme
## de luz: núcleo quase branco, casca ciano aditiva e um fio magenta no gume. A carga
## (`charge`) engrossa e acende a casca. Deixa dois rastros de luz no mundo:
## - o do golpe (a lâmina inteira, fita larga que some em ~0,25 s);
## - o do chão (a ponta raspando, risco fino que some em ~0,7 s), com faíscas na ponta.
## Origem = mão; a lâmina sai para −Z. Quem usa chama `pose(mão, direção)` no espaço do pai.

const GunModel := preload("res://src/weapons/gun_model.gd")
const BLADE := preload("res://src/weapons/blade.gdshader")

var length := 3.2
var charge := 0.0  ## 0 a 1
var swinging := false  ## rastro largo do golpe
var scraping := false  ## risco no chão e faíscas na ponta
var core_color := Color(0.85, 1.0, 1.0)
var glow_color := Color(0.25, 1.0, 0.95)
var edge_color := Color(1.0, 0.25, 0.85)
var trail_scale := 1.0  ## o jogador vê de perto: rastro um pouco mais fino

var _blade: Node3D
var _glow_mat: ShaderMaterial
var _core_mat: StandardMaterial3D
var _glow: MeshInstance3D
var _sparks: CPUParticles3D
var _swing_trail: _Trail
var _ground_trail: _Trail
var _time := 0.0


func _ready() -> void:
	var steel := LowPoly.material(Color(0.5, 0.51, 0.57), 0.9)
	var dark := LowPoly.material(Color(0.13, 0.13, 0.16), 0.6)
	var wrap := LowPoly.material(Color(0.5, 0.08, 0.35), 0.0, 0.0, LowPoly.Finish.CLOTH)
	var ray := LowPoly.material(Color(0.88, 0.86, 0.8), 0.0, 0.0, LowPoly.Finish.CLOTH)
	var gold := LowPoly.material(Color(0.86, 0.68, 0.28), 0.8)
	# Cabo: couro de arraia claro por baixo e a fita trançada em losangos, com pinos dourados.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0, 0.165), Vector3(0, 0, -0.1)]), PackedVector2Array([Vector2(0.0205, 0.0165), Vector2(0.0225, 0.0185)]), 8), ray)
	for way: float in [-1.0, 1.0]:
		var points := PackedVector3Array()
		var radii := PackedVector2Array()
		for i in 49:
			var t := i / 48.0
			var a := way * t * TAU * 5.0
			points.append(Vector3(cos(a) * lerpf(0.0225, 0.0245, t), sin(a) * lerpf(0.0185, 0.0205, t), lerpf(0.158, -0.094, t)))
			radii.append(Vector2(0.0075, 0.0022))
		LowPoly.part(self, _ribbon(points, radii), wrap)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.004, side * 0.0205, 0.03), Vector3(0.007, 0.005, 0.034)), gold)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, 0.156), Vector3.BACK, PackedVector2Array([Vector2(0, 0.0245), Vector2(0.004, 0.0285), Vector2(0.012, 0.0285), Vector2(0.016, 0.026), Vector2(0.03, 0.0275), Vector2(0.042, 0.022), Vector2(0.046, 0.012), Vector2(0.046, 0)]), 16), steel)
	LowPoly.part(self, LowPoly.bolt(Vector3(0, 0, 0.2), Vector3.BACK, 0.009, 0.005), gold)
	# Guarda recortada em asas, com friso dourado, e o emissor com aletas em volta da luz.
	var half := PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.05, 0.026), Vector2(0.085, 0.034), Vector2(0.125, 0.022), Vector2(0.112, 0.004), Vector2(0.124, -0.018), Vector2(0.07, -0.012), Vector2(0.04, -0.024), Vector2(0.0, -0.028)])
	var guard := half.duplicate()
	for i in range(half.size() - 2, 0, -1):
		guard.append(Vector2(-half[i].x, half[i].y))
	LowPoly.part(self, LowPoly.plate(guard, 0.018, 0.005, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.112))), dark)
	var inset := PackedVector2Array()
	for p in guard:
		inset.append(p * Vector2(0.86, 0.68))
	LowPoly.part(self, LowPoly.plate(inset, 0.025, 0.003, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.112))), steel)
	for side: float in [-1.0, 1.0]:
		for x: float in [0.05, 0.085]:
			LowPoly.part(self, LowPoly.bolt(Vector3(side * x, 0.002, -0.099), Vector3.BACK, 0.0055, 0.003), gold)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, -0.12), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.034), Vector2(0.012, 0.034), Vector2(0.016, 0.027), Vector2(0.03, 0.027), Vector2(0.034, 0.031), Vector2(0.042, 0.031), Vector2(0.044, 0.024)]), 20), steel)
	for side: float in [-1.0, 1.0]:  # garras que seguram a lâmina
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(side * 0.03, -0.13), Vector2(side * 0.062, -0.15), Vector2(side * 0.058, -0.2), Vector2(side * 0.04, -0.262), Vector2(side * 0.046, -0.2), Vector2(side * 0.03, -0.17)]), 0.016, 0.004,
				Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)), steel)
	LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, -0.15), Vector3(0, 0, -0.225), 0.024, 0.018, 6),
			LowPoly.material(Color(0.6, 1.0, 1.0), 0.0, 3.0))
	LowPoly.fuse(self, [], GunModel.INK)
	_blade = Node3D.new()
	_blade.position = Vector3(0, 0, -0.22)
	add_child(_blade)
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = core_color
	_glow_mat = _energy(glow_color, 0.14)
	var edge_mat := _additive(edge_color, 0.9)
	# Lâmina chata (larga no plano do corte), um pouco mais fina na ponta: miolo, véu de energia
	# que corre para a ponta e o fio magenta no gume.
	LowPoly.part(_blade, _blade_mesh(0.045, 0.02, 0.012), _core_mat)
	_glow = LowPoly.part(_blade, _blade_mesh(0.14, 0.07, 0.03), _glow_mat)
	LowPoly.part(_blade, LowPoly.plate(PackedVector2Array([Vector2(0.066, 0.0), Vector2(0.08, -0.05), Vector2(0.076, -length * 0.85), Vector2(0.02, -length), Vector2(0.062, -length * 0.84)]), 0.012, 0.002,
			Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO)), edge_mat)
	_sparks = CPUParticles3D.new()
	_sparks.top_level = true
	_sparks.amount = 40
	_sparks.lifetime = 0.35
	_sparks.emitting = false
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 2.0
	_sparks.initial_velocity_max = 6.0
	_sparks.gravity = Vector3(0, -14, 0)
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.0
	_sparks.mesh = ImpactFx.spark_mesh(0.02, 0.2, Color(0.55, 1.0, 1.0))
	_sparks.particle_flag_align_y = true
	_sparks.color = Color.WHITE
	add_child(_sparks)
	_swing_trail = _Trail.new()
	_swing_trail.life = 0.24
	_swing_trail.color = glow_color
	add_child(_swing_trail)
	_ground_trail = _Trail.new()
	_ground_trail.life = 0.7
	_ground_trail.color = Color(glow_color.r, glow_color.g, glow_color.b)
	add_child(_ground_trail)


func _blade_mesh(width: float, tip_width: float, thick: float) -> ArrayMesh:
	var sides := 4
	return LowPoly.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -length * 0.85), Vector3(0, 0, -length)]),
			PackedVector2Array([Vector2(width, thick), Vector2(width * 0.9, thick), Vector2(tip_width * 0.3, thick * 0.6)]), sides)


## Fita chata que segue os pontos, deitada sobre o cabo.
static func _ribbon(points: PackedVector3Array, radii: PackedVector2Array) -> ArrayMesh:
	var b := LowPoly.Build.new()
	for i in points.size():
		var along := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var out := Vector3(points[i].x, points[i].y, 0.0).normalized()
		var side := along.cross(out).normalized() * radii[i].x
		b.point(points[i] - side, (out - side.normalized() * 0.5).normalized())
		b.point(points[i] + out * radii[i].y, out)
		b.point(points[i] + side, (out + side.normalized() * 0.5).normalized())
		if i > 0:
			var c := i * 3
			for k in 2:
				b.index.append_array([c + k - 3, c + k, c + k + 1, c + k - 3, c + k + 1, c + k - 2])
	return b.commit()


func _set_glow(power: float) -> void:
	_glow_mat.set_shader_parameter("power", power * 1.6)


static func _energy(c: Color, half_width: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BLADE
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("half_width", half_width)
	m.set_shader_parameter("detail_tex", SceneLook.detail())
	return m


static func _additive(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	return m


## Põe a mão em `hand` com a lâmina apontando para `dir` (espaço do pai). O gume (+X do
## modelo) fica virado para a frente do corte.
func pose(hand: Vector3, dir: Vector3) -> void:
	transform = Transform3D(grip_basis(dir), hand)


## Como esta arma fica virada quando aponta para `dir`.
func grip_basis(dir: Vector3) -> Basis:
	return basis_for(dir)


## Base com −Z na direção da lâmina e a largura no plano vertical do corte.
static func basis_for(dir: Vector3) -> Basis:
	var z := -dir.normalized()
	var x := Vector3.RIGHT.cross(z)  # largura da lâmina no plano do corte (vertical, à esquerda)
	if x.length() < 0.1:
		x = Vector3.UP.cross(z)
	x = x.normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_time += real
	if _glow_mat == null or not is_inside_tree():
		return
	var pulse := 0.85 + 0.15 * sin(_time * (9.0 + 14.0 * charge))
	_set_glow((0.25 + 0.55 * charge) * pulse + (0.3 if swinging else 0.0))
	if _core_mat != null:
		_core_mat.albedo_color = core_color.lerp(Color.WHITE, charge * 0.6)
	_glow.scale = Vector3(1.0 + 0.8 * charge, 1.0 + 0.8 * charge, 1.0)
	var base := to_global(Vector3(0, 0, -0.5))
	var tip := to_global(Vector3(0, 0, -0.22 - length))
	_swing_trail.width_mult = trail_scale
	_swing_trail.sample(base, tip, swinging, real)
	var side := global_transform.basis.x.normalized() * 0.07 * trail_scale
	var ground := Vector3(tip.x, tip.y + 0.03, tip.z)
	_ground_trail.color = glow_color.lerp(Color.WHITE, charge * 0.4)
	_ground_trail.sample(ground - side, ground + side, scraping, real)
	_sparks.emitting = scraping
	_sparks.global_position = tip
	# CPUParticles3D não tem amount_ratio, e mudar amount reinicia a emissão.
	_sparks.initial_velocity_max = lerpf(3.0, 6.0, charge)
	_sparks.scale_amount_max = lerpf(0.7, 1.3, charge)


## Fita de luz no mundo: guarda pares (a, b) e desenha uma tira que some com o tempo.
class _Trail extends MeshInstance3D:
	var life := 0.25
	var color := Color(0.3, 1.0, 1.0)
	var width_mult := 1.0
	var _points: Array = []  ## [a, b, idade]
	var _mesh := ImmediateMesh.new()

	func _ready() -> void:
		top_level = true
		global_transform = Transform3D.IDENTITY
		mesh = _mesh
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		material_override = m

	func sample(a: Vector3, b: Vector3, emit: bool, dt: float) -> void:
		for p: Array in _points:
			p[2] += dt
		while not _points.is_empty() and float(_points[0][2]) > life:
			_points.pop_front()
		if emit:
			_points.append([a, b, 0.0])
		_mesh.clear_surfaces()
		if _points.size() < 2:
			return
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for p: Array in _points:
			var k := 1.0 - float(p[2]) / life
			var c := Color(color.r, color.g, color.b, k * k * 0.85)
			var mid: Vector3 = ((p[0] as Vector3) + (p[1] as Vector3)) * 0.5
			_mesh.surface_set_color(c)
			_mesh.surface_add_vertex(mid.lerp(p[0], width_mult))
			_mesh.surface_set_color(Color(1, 1, 1, c.a) if k > 0.85 else c)
			_mesh.surface_add_vertex(mid.lerp(p[1], width_mult))
		_mesh.surface_end()
