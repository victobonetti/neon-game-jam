class_name GroundShadow
extends RefCounted
## Sombra de contato (ADR-83): uma mancha macia no chão com um halo na cor da equipe. Prende a moto
## ao asfalto e diz de longe quem é quem, sem o custo de sombra em tempo real.

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 team : source_color = vec4(1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float shadow = 1.0 - smoothstep(0.2, 0.72, d);
	float halo = smoothstep(0.5, 0.72, d) * (1.0 - smoothstep(0.72, 0.98, d));
	ALBEDO = mix(vec3(0.03, 0.03, 0.05), team.rgb, clamp(halo * 1.6 - shadow * 0.4, 0.0, 1.0));
	ALPHA = max(shadow * 0.62, halo * 0.4);
}
"""


## `size`: largura e comprimento, em m. Fica rente ao chão sob a origem de `parent`.
static func attach(parent: Node3D, size: Vector2, team: Color) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size * 1.25
	var mat := ShaderMaterial.new()
	mat.shader = ShaderCache.from_code(SHADER)
	mat.set_shader_parameter("team", team)
	mat.render_priority = -1
	var node := MeshInstance3D.new()
	node.name = "GroundShadow"
	node.mesh = plane
	node.material_override = mat
	node.position.y = 0.06
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
