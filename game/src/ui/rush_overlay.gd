extends ColorRect
## Sensação de velocidade (ADR-184): perto da máxima as beiras da tela borram de leve e passam riscos de vento; na
## esquiva o borrão é forte e vai para o lado do impulso. Fica por baixo da HUD e só aparece quando há o que mostrar.
## Na qualidade MÍNIMA sobram só os riscos, que não leem a tela.

const COMMON := """
shader_type canvas_item;
uniform float speed = 0.0;
uniform float burst = 0.0;
uniform vec2 way = vec2(0.0);
uniform float time = 0.0;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

// Riscos: do centro para fora quando se vai em frente, deitados quando se esquiva para o lado.
float wind(vec2 c) {
	float r = length(c * vec2(1.78, 1.0));
	float side = clamp(abs(way.x), 0.0, 1.0) * step(0.01, burst);
	float lane = mix(atan(c.y, c.x * 1.78) * 26.0, c.y * 58.0, side);
	float along = mix(-r * 1.3, c.x * -sign(way.x + 0.0001), side);
	float id = floor(lane);
	float seed = hash(id);
	float thin = smoothstep(0.5, 0.08, abs(fract(lane) - 0.5));
	float run = fract(along * 0.9 + time * (1.6 + seed) + seed * 7.0);
	float dash = smoothstep(0.0, 0.12, run) * smoothstep(0.5, 0.2, run);
	float keep = step(1.0 - 0.12 * speed - 0.42 * burst, hash(id + floor(along * 0.9 + time * (1.6 + seed) + seed * 7.0) * 13.0));
	float edge = mix(smoothstep(0.42, 0.95, r), smoothstep(0.05, 0.4, abs(c.y)), side);
	return thin * dash * keep * edge * (0.32 * speed + 0.6 * burst);
}
"""
const BLUR := COMMON + """
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

void fragment() {
	vec2 c = SCREEN_UV - 0.5;
	float r = length(c * vec2(1.78, 1.0));
	vec2 pull = -c * (0.05 * speed * smoothstep(0.35, 1.0, r) + 0.16 * burst * (1.0 - abs(way.x)) * smoothstep(0.1, 0.8, r));
	pull += vec2(way.x, 0.0) * 0.075 * burst * smoothstep(0.03, 0.45, r);
	vec3 acc = vec3(0.0);
	for (int i = 0; i < 7; i++) {
		acc += texture(screen_tex, clamp(SCREEN_UV + pull * (float(i) / 6.0), 0.002, 0.998)).rgb;
	}
	COLOR = vec4(mix(acc / 7.0, vec3(0.93, 0.96, 1.0), wind(c)), 1.0);
}
"""
const LINES := COMMON + """
void fragment() {
	COLOR = vec4(0.93, 0.96, 1.0, wind(SCREEN_UV - 0.5));
}
"""
const FROM := 0.84  ## da máxima: daqui para cima aparece
const FULL := 1.22

var referee: Node
var bike: Node3D
var _blur: ShaderMaterial
var _lines: ShaderMaterial
var _speed := 0.0
var _burst := 0.0
var _way := Vector2.ZERO
var _t := 0.0
var _dodge := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur = _material(BLUR)
	_lines = _material(LINES)
	material = _blur
	visible = false


func _material(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ShaderCache.from_code(code)
	return m


## 0 a 1: quanto a velocidade aparece.
static func amount(sim: BikeSim) -> float:
	return smoothstep(FROM, FULL, sim.speed / sim.stats.max_speed)


func _process(delta: float) -> void:
	if referee == null or bike == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	_t = fmod(_t + real, 600.0)
	var sim: BikeSim = bike.get("sim")
	var f: Object = referee.call("player")
	var down := bool(f.get("down"))
	var fresh := sim.dodge > _dodge + 0.05  # começou agora, mesmo que o quadro tenha demorado
	_dodge = sim.dodge
	if fresh and not down:
		_burst = 1.0
		var d := sim.dash_way()
		_way = Vector2(d.dot(sim.aim.cross(sim.surface_up())), 0.0)
	_burst = move_toward(_burst, 0.0, real * 3.4)
	var boosted := float(f.get("boost_until")) > float(referee.get("clock"))  # o boost já tem a visão dele (ADR-49)
	_speed = lerpf(_speed, 0.0 if down or boosted else maxf(amount(sim), 0.75 if sim.bursting else 0.0), 1.0 - exp(-6.0 * real))
	visible = _speed > 0.03 or _burst > 0.0
	if not visible:
		return
	var m := _lines if RenderQuality.level == RenderQuality.Level.MINIMUM else _blur
	if material != m:
		material = m
	m.set_shader_parameter("speed", _speed)
	m.set_shader_parameter("burst", _burst * _burst * (3.0 - 2.0 * _burst))
	m.set_shader_parameter("way", _way)
	m.set_shader_parameter("time", _t)
