// Céu pintado dos mapas da Serra e do Brejo (ADR-87): três cores em degradê, o astro grande da concept
// art, faixas de nuvem que passam na frente dele e o clarão da cidade no horizonte. Parado: o reflexo
// das motos (radiance) é calculado uma vez só.
shader_type sky;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color = vec3(0.3, 0.27, 0.5);
uniform vec3 middle : source_color = vec3(0.6, 0.4, 0.55);
uniform vec3 horizon : source_color = vec3(1.0, 0.55, 0.42);
uniform vec3 ground : source_color = vec3(0.5, 0.4, 0.5);
uniform vec3 disc : source_color = vec3(1.0, 0.45, 0.2);
uniform vec3 disc_dir = vec3(0.7, 0.12, -0.6);
uniform float disc_size = 0.13;  // raio, no céu de raio 1
uniform float halo = 0.5;
uniform vec3 cloud : source_color = vec3(0.45, 0.33, 0.5);
uniform float clouds = 0.6;
uniform vec3 city : source_color = vec3(0.0);
uniform float city_height = 0.2;

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	vec3 col = mix(horizon, middle, smoothstep(0.0, 0.22, y));
	col = mix(col, top, smoothstep(0.16, 0.7, y));
	vec3 sd = normalize(disc_dir);
	float ang = length(d - sd);
	col += disc * halo * exp(-ang * 4.0) * 0.6;
	float in_disc = 1.0 - smoothstep(disc_size - 0.004, disc_size + 0.004, ang);
	col = mix(col, mix(disc, disc * vec3(1.0, 0.75, 0.7), smoothstep(sd.y + disc_size, sd.y - disc_size, y)), in_disc);
	// Nuvens em faixas achatadas, com a borda de baixo acesa.
	float a = atan(d.z, d.x);
	float band = texture(noise_tex, vec2(a * 0.32, y * 3.2 + 0.1)).g;
	float fine = texture(noise_tex, vec2(a * 1.9, y * 13.0)).g;
	float m = smoothstep(0.5, 0.68, band * 0.75 + fine * 0.3) * smoothstep(0.01, 0.07, y) * (1.0 - smoothstep(0.35, 0.75, y));
	vec3 rim = mix(cloud, horizon, 0.4 * (1.0 - smoothstep(0.0, 0.35, y)) + 0.35 * exp(-ang * 3.0));
	col = mix(col, rim, m * clouds);
	col += city * exp(-max(y, 0.0) / city_height) * (0.75 + 0.25 * sin(a * 3.0));
	col = mix(col, ground, smoothstep(0.0, -0.08, y));
	COLOR = col;
}
