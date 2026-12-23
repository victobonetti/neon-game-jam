// Luz comum das motos, armas e personagens (ADR-85, ADR-86).
// Meio realista, meio cel: a luz tem um degrau macio entre claro e sombra, e o brilho é recortado.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float step_lit = smoothstep(0.02, 0.16, ndl);
	float lit = mix(clamp(ndl, 0.0, 1.0), step_lit * (0.55 + 0.45 * clamp(ndl, 0.0, 1.0)), 0.7);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
	vec3 hv = normalize(LIGHT + VIEW);
	float ndh = clamp(dot(NORMAL, hv), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float d = ndh * ndh * (a * a - 1.0) + 1.0;
	float ggx = min(a * a / (d * d * 4.0), 6.0);
	float cut = smoothstep(0.35, 0.6, ggx);
	vec3 f0 = mix(vec3(0.05), ALBEDO, METALLIC);
	SPECULAR_LIGHT += f0 * mix(ggx, cut * 2.2, 0.5) * step_lit * ATTENUATION * LIGHT_COLOR / PI * SPECULAR_AMOUNT * 2.0;
}
