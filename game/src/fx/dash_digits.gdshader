// O mostrador do painel (ADR-188): três algarismos de sete traços e a régua do giro, numa malha só.
// UV2 = (casa: 0 centenas, 1 dezenas, 2 unidades, 3 régua, 4 o vidro escuro; traço ou degrau).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;

uniform int number = 0;
uniform float rev = 0.0;
uniform vec4 color : source_color = vec4(0.45, 0.9, 1.0, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.55, 0.2, 1.0);

const int SEGMENTS[10] = {63, 6, 91, 79, 102, 109, 125, 7, 127, 111};  // bits: alto, dir. alta, dir. baixa, baixo, esq. baixa, esq. alta, meio

varying flat vec3 tint;

void vertex() {
	int place = int(UV2.x + 0.5);
	int part = int(UV2.y + 0.5);
	float on;
	tint = color.rgb;
	if (place == 4) {
		on = 1.0;
		tint = vec3(0.004, 0.014, 0.02);
	} else if (place == 3) {
		on = rev * 8.0 > float(part) + 0.2 ? 1.0 : 0.0;
		tint = part > 5 ? hot.rgb : color.rgb;
	} else {
		int div = place == 0 ? 100 : (place == 1 ? 10 : 1);
		on = (SEGMENTS[(number / div) % 10] >> part) % 2 == 1 && (number >= div || place == 2) ? 1.0 : 0.0;
	}
	tint *= mix(0.09, 1.25, on);
}

void fragment() {
	ALBEDO = tint;
}
