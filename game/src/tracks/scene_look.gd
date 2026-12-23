class_name SceneLook
extends RefCounted
## O acabamento comum dos três mapas (ADR-83): textura de desgaste, materiais do cenário e o céu que
## as motos refletem. Cada mapa dá os seus números em `look` (parâmetros de `scenery.gdshader`).

const SCENERY := preload("res://src/tracks/scenery.gdshader")
const ROAD := preload("res://src/tracks/road.gdshader")

static var _detail: ImageTexture


## R: grão fino; G: manchas largas; B: riscos e escorridos. Repete sem emenda; feita uma vez só.
static func detail() -> ImageTexture:
	if _detail != null:
		return _detail
	var size := 128
	var layers: Array[PackedByteArray] = []
	for spec: Array in [[0.22, 2, FastNoiseLite.TYPE_SIMPLEX_SMOOTH], [0.03, 4, FastNoiseLite.TYPE_PERLIN], [0.05, 3, FastNoiseLite.TYPE_VALUE]]:
		var noise := FastNoiseLite.new()
		noise.seed = 9 + layers.size()
		noise.frequency = spec[0]
		noise.fractal_octaves = spec[1]
		noise.noise_type = spec[2]
		var img := noise.get_seamless_image(size, size)
		img.convert(Image.FORMAT_L8)
		layers.append(img.get_data())
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for i in size * size:
		data[i * 3] = layers[0][i]
		data[i * 3 + 1] = layers[1][i]
		data[i * 3 + 2] = layers[2][i]
	var out := Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data)
	out.generate_mipmaps()
	_detail = ImageTexture.create_from_image(out)
	return _detail


static func scenery(look: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SCENERY
	m.set_shader_parameter("detail_tex", detail())
	for key: String in look:
		m.set_shader_parameter(key, look[key])
	return m


static func road(sky: Color, shine: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ROAD
	m.set_shader_parameter("detail_tex", detail())
	m.set_shader_parameter("sky", Vector3(sky.r, sky.g, sky.b))
	m.set_shader_parameter("shine", shine)
	return m


## Céu pintado (`dusk_sky.gdshader`, ADR-87), com os parâmetros de cada mapa.
static func sky(look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/tracks/dusk_sky.gdshader")
	m.set_shader_parameter("noise_tex", detail())
	for key: String in look:
		m.set_shader_parameter(key, look[key])
	return m


## Panos, letreiros e vitrines: a imagem com a luz pintada por cima.
static func picture(texture: Texture2D = null, scissor: bool = false, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if texture:
		m.albedo_texture = texture
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if scissor:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
	if additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	return m


## Um céu pequeno só para o reflexo da pintura e do metal, nos mapas de fundo liso.
static func reflect_sky(env: Environment, top: Color, horizon: Color, ground: Color) -> void:
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = top
	mat.sky_horizon_color = horizon
	mat.ground_horizon_color = horizon.lerp(ground, 0.5)
	mat.ground_bottom_color = ground
	mat.sky_curve = 0.2
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
