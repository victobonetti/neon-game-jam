class_name MetroTrainModel
extends Node3D
## O trem da LINHA ZERO (ADR-164): a única coisa nova e limpa do mapa. Três carros de pérola e vidro preto, com
## um fio de luz vermelha. O bico fica na origem e aponta para −Z.

const HALF := MetroTrain.HALF
const PEARL := Color(0.9, 0.92, 0.96)
const SMOKE := Color(0.05, 0.06, 0.09)
const LINE := Color(1.0, 0.12, 0.16)
const COLD := Color(0.55, 0.95, 1.0)
const TOP := 4.7
const CARS := 3

var _light: SpotLight3D
var _glow: OmniLight3D


func _init() -> void:
	name = "Train"
	visible = false
	var b := SceneryBatch.new()
	var car := MetroTrain.LENGTH / CARS
	for i in CARS:
		_car(b, car * i + (4.2 if i == 0 else 0.35), car * (i + 1))
	_nose(b)
	var mesh := b.commit(func(p: Vector3, n: Vector3, c: Color) -> Color:
		var k := 0.62 + 0.4 * maxf(0.0, n.y) + 0.16 * absf(n.x) + 0.1 * clampf(p.y / TOP, 0.0, 1.0)
		return Color(c.r * k, c.g * k, c.b * k * 1.04), 0.0, true)
	_part(mesh, SceneLook.scenery({"pale": 0.0, "lift": 0.0, "grain": 0.03, "stains": 0.03, "gain": 1.0}))
	var halos := ShaderMaterial.new()
	halos.shader = ShaderCache.from_code(StreetKit.HALO_SHADER)
	halos.set_shader_parameter("power", 1.0)
	var glare := SurfaceTool.new()
	glare.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h: Array in [[Vector3(-1.5, 1.25, -0.5), 4.6, Color(0.9, 0.97, 1.0)], [Vector3(1.5, 1.25, -0.5), 4.6, Color(0.9, 0.97, 1.0)], [Vector3(0.0, 2.9, -0.6), 9.0, LINE * 0.55]]:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			glare.set_color(h[2])
			glare.set_uv(c * 0.5 + Vector2(0.5, 0.5))
			glare.set_uv2(c * float(h[1]) * 0.5)
			glare.add_vertex(h[0])
	_part(glare.commit(), halos).extra_cull_margin = 10.0
	_light = SpotLight3D.new()
	_light.light_color = Color(0.85, 0.95, 1.0)
	_light.light_energy = 9.0
	_light.spot_range = 55.0
	_light.spot_angle = 24.0
	_light.spot_attenuation = 0.5
	_light.position = Vector3(0.0, 1.8, -0.8)
	add_child(_light)
	_glow = OmniLight3D.new()
	_glow.light_color = LINE
	_glow.light_energy = 3.0
	_glow.omni_range = 16.0
	_glow.position = Vector3(0.0, 2.5, 4.0)
	add_child(_glow)


## Um carro de `z0` a `z1`: saia escura, corpo claro, faixa de vidro com gente nenhuma dentro.
func _car(b: SceneryBatch, z0: float, z1: float) -> void:
	var mid := Vector3(0, 0, (z0 + z1) * 0.5)
	var long := (z1 - z0) * 0.5
	b.box(mid + Vector3.UP * 0.62, Basis.from_scale(Vector3(HALF - 0.25, 0.42, long)), SMOKE * 1.6)
	b.box(mid + Vector3.UP * 2.45, Basis.from_scale(Vector3(HALF, 1.42, long)), PEARL, true, false)
	b.box(mid + Vector3.UP * 4.1, Basis.from_scale(Vector3(HALF - 0.45, 0.35, long - 0.1)), PEARL * 0.9)
	b.box(mid + Vector3.UP * 4.55, Basis.from_scale(Vector3(1.5, 0.15, long * 0.7)), SMOKE * 2.0)
	for e: float in [-1.0, 1.0]:
		b.box(mid + Vector3(HALF * e, 1.12, 0), Basis.from_scale(Vector3(0.05, 0.05, long)), LINE * 1.25, false, false)
		b.box(mid + Vector3(HALF * e, 2.85, 0), Basis.from_scale(Vector3(0.03, 0.62, long - 0.25)), SMOKE, true, false)
		b.box(mid + Vector3((HALF - 0.42) * e, 3.95, 0), Basis.from_scale(Vector3(0.05, 0.04, long - 0.3)), COLD, false, false)
		var windows := 6
		for k in windows:
			var z := lerpf(z0 + 0.9, z1 - 0.9, (k + 0.5) / windows)
			var door := k == 1 or k == 4
			b.box(Vector3((HALF + 0.035) * e, 2.9 if not door else 2.4, z), Basis.from_scale(Vector3(0.012, 0.42 if not door else 0.95, 0.82 if not door else 0.6)),
					Color(0.62, 0.86, 0.95) * (0.75 if not door else 0.5), false, false)


## Bico em cunha: para-brisa preto inteiro, um risco vermelho e os faróis.
func _nose(b: SceneryBatch) -> void:
	var back := [Vector2(HALF, 0.3), Vector2(HALF, 1.6), Vector2(HALF, 3.85), Vector2(HALF - 0.5, 4.45)]
	var front := [Vector2(2.2, 0.35), Vector2(2.35, 1.5), Vector2(1.9, 2.6), Vector2(1.3, 3.1)]
	var z := [-0.0, 0.0, 0.9, 1.9]
	for i in 3:
		var color: Color = [SMOKE * 1.6, PEARL, PEARL][i]
		for e: float in [-1.0, 1.0]:
			b.quad(Vector3(front[i].x * e, front[i].y, z[i]), Vector3(back[i].x * e, back[i].y, 4.2), Vector3(back[i + 1].x * e, back[i + 1].y, 4.2),
					Vector3(front[i + 1].x * e, front[i + 1].y, z[i + 1]), color, true, Rect2(0, 0, 1, 1), Vector3(e, 0.25, -0.5).normalized())
		b.quad(Vector3(-front[i].x, front[i].y, z[i]), Vector3(front[i].x, front[i].y, z[i]), Vector3(front[i + 1].x, front[i + 1].y, z[i + 1]),
				Vector3(-front[i + 1].x, front[i + 1].y, z[i + 1]), [SMOKE * 1.4, SMOKE, SMOKE][i], true, Rect2(0, 0, 1, 1), Vector3(0, 0.5, -1).normalized())
	b.quad(Vector3(-1.3, 3.1, 1.9), Vector3(1.3, 3.1, 1.9), Vector3(HALF - 0.5, 4.45, 4.2), Vector3(-HALF + 0.5, 4.45, 4.2), PEARL, true, Rect2(0, 0, 1, 1), Vector3(0, 0.9, -0.4).normalized())
	b.box(Vector3(0, 1.62, 0.06), Basis.from_scale(Vector3(2.3, 0.045, 0.08)), LINE * 1.4, false, false)
	for e: float in [-1.0, 1.0]:
		b.box(Vector3(1.5 * e, 1.15, -0.02), Basis.from_scale(Vector3(0.55, 0.11, 0.06)), Color(1.0, 1.0, 1.0), false, false)
		b.beam(Vector3(2.36 * e, 1.55, 0.0), Vector3((HALF + 0.03) * e, 1.62, 4.2), 0.06, 0.06, Vector3.UP, LINE * 1.3, false)


func _part(mesh: ArrayMesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## Põe o trem onde ele está no instante `t` da passagem `k` (−1 = nenhuma). No fim do aviso ele já brilha no
## fundo do túnel de fora.
func run(train: MetroTrain, k: int, t: float) -> void:
	visible = k >= 0 and train.alarm(t) > 0.35
	if not visible:
		return
	var way := train.way(k)
	var at := train.nose(k, t)
	if not train.moving(t):
		at -= (train.leaves_at(k) - t) * 9.0
	position = train.at(k, at)
	basis = Basis.looking_at(way, Vector3.UP)
