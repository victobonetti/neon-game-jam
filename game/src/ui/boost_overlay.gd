extends ColorRect
## Visão do boost (ADR-49), um modo meio berserk: moldura pulsando na cor do boost e a imagem
## turva, num borrão radial que puxa as bordas para o centro (força 0,5), mais forte longe do meio.
## Fica por baixo da HUD (primeiro filho da camada de interface) e lê a tela já renderizada.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 0.0;
uniform float zoom = 0.5;
uniform vec4 tint : source_color = vec4(1.0, 0.68, 0.2, 1.0);
uniform float time = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.78, 1.0));
	float amount = strength * zoom * 0.16 * smoothstep(0.05, 0.85, r);
	vec3 acc = vec3(0.0);
	for (int i = 0; i < 10; i++) {
		float k = float(i) / 9.0;
		acc += texture(screen_tex, 0.5 + c * (1.0 - amount * k)).rgb;
	}
	vec3 col = acc / 10.0;
	vec2 e = min(uv, 1.0 - uv);
	float edge = min(e.x * 1.78, e.y);
	float pulse = 0.8 + 0.2 * sin(time * 9.0);
	float frame = (1.0 - smoothstep(0.0, 0.075, edge)) * pulse;
	col = mix(col, col * tint.rgb * 1.35, strength * 0.22);
	col = mix(col, tint.rgb, frame * strength * 0.8);
	COLOR = vec4(col, 1.0);
}
"""

const BOOST := Color(1.0, 0.68, 0.2)

var referee: Node
var _mat: ShaderMaterial
var _strength := 0.0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := ShaderCache.from_code(SHADER)
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	material = _mat
	visible = false


func _process(delta: float) -> void:
	if referee == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	_t += real
	var f: Object = referee.call("player")
	var clock := float(referee.get("clock"))
	var ghost: bool = f.call("ghosted", clock)
	var boost := float(f.get("boost_until")) > clock
	var on: bool = (boost or ghost) and not bool(f.get("down"))
	if on:  # no Fantasma (ADR-97) a mesma visão, fria e mais leve
		_mat.set_shader_parameter("tint", BOOST if boost else SkillCatalog.color_of(SkillCatalog.FANTASMA))
		_mat.set_shader_parameter("zoom", 0.5 if boost else 0.3)
	_strength = move_toward(_strength, 1.0 if on else 0.0, real * (5.0 if on else 1.8))
	visible = _strength > 0.001
	_mat.set_shader_parameter("strength", _strength)
	_mat.set_shader_parameter("time", _t)
