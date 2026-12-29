// Peças soltas numa malha só (ADR-186): cada vértice sabe de que peça é (UV2.y = pintura + 2 × peça) e a placa de
// vídeo o leva para onde a peça está. A moto inteira mexe 32 peças com um desenho só.
// rig[2p] = giro (quaternion); rig[2p + 1] = lugar e tamanho.
uniform vec4 rig[64];

vec3 rig_turn(vec4 q, vec3 v) {
	return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v);
}

vec3 rig_point(float tag, vec3 v) {
	int p = int(tag * 0.5 + 0.05) * 2;
	return rig_turn(rig[p], v) * rig[p + 1].w + rig[p + 1].xyz;
}

vec3 rig_way(float tag, vec3 n) {
	return rig_turn(rig[int(tag * 0.5 + 0.05) * 2], n);
}
