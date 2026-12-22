extends Node3D
## Faróis (ADR-66): no Brejo, de noite, toda moto acende um farol amarelo (os faróis duplos da
## moto da Aoi, Legado/aoi.webp). Um SpotLight3D por veículo (a GL Compatibility tem poucas luzes
## por malha) e, nos rivais, um clarão que encara a câmera, para ver quem vem de longe no escuro.
## Coordenadas da moto: −Z à frente.

const COLOR := Color(1.0, 0.86, 0.55)
const GLARE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.55);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = tint * pow(max(0.0, 1.0 - d), 2.5) * 1.6;
}
"""

var light: SpotLight3D


## Põe o farol em `vehicle` (uma vez só). `player`: luz mais longa e sem clarão (é a sua câmera).
static func attach(vehicle: Node3D, player: bool) -> Node3D:
	if vehicle == null or vehicle.has_node("Headlights"):
		return null
	var h: Node3D = load("res://src/vehicle/headlights.gd").new()
	h.name = "Headlights"
	var big := vehicle.has_method("fire_burst")  # o Blindado: mais alto, mais largo
	h.position = Vector3(0.0, 1.0 if big else 0.85, -3.0 if big else -1.1)
	vehicle.add_child(h)
	h.call("_build", player, big)
	return h


func _build(player: bool, big: bool) -> void:
	light = SpotLight3D.new()
	light.light_color = COLOR if not big else Color(0.95, 0.97, 1.0)
	light.light_energy = 9.0 if player else 5.0
	light.spot_range = 48.0 if player else 28.0
	light.spot_angle = 28.0 if not big else 40.0
	light.spot_attenuation = 0.45
	light.spot_angle_attenuation = 1.6
	light.shadow_enabled = false
	light.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
	add_child(light)
	if player:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (2.6 if big else 1.6)
	var shader := Shader.new()
	shader.code = GLARE_SHADER
	var m := ShaderMaterial.new()
	m.shader = shader
	if big:
		m.set_shader_parameter("tint", Color(0.9, 0.95, 1.0))
	var glare := MeshInstance3D.new()
	glare.name = "Glare"
	glare.mesh = quad
	glare.material_override = m
	glare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glare.position = Vector3(0.0, 0.0, -0.1)
	add_child(glare)
