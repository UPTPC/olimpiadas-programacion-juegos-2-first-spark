shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

void vertex() {
	float sway = sin(TIME * 10.0 + VERTEX.y * 16.0 + VERTEX.x * 20.0) * 0.008 * UV.y;
	float sway_z = cos(TIME * 8.5 + VERTEX.y * 14.0) * 0.006 * UV.y;
	VERTEX.x += sway;
	VERTEX.z += sway_z;
}

void fragment() {
	float edge_d = abs(UV.x - 0.5) * 2.0;
	float wave1 = sin(UV.y * 18.0 - TIME * 7.5 + UV.x * 6.0) * 0.5 + 0.5;
	float wave2 = sin(UV.y * 31.0 - TIME * 11.0 - UV.x * 9.0) * 0.5 + 0.5;
	float fire_noise = mix(wave1, wave2, 0.45);

	float fac = clamp(UV.y * 0.62 + edge_d * 0.52 + (fire_noise - 0.5) * 0.28, 0.0, 1.0);

	vec3 col;
	if (fac < 0.26) {
		col = mix(vec3(0.98, 0.90, 1.0), vec3(0.84, 0.22, 1.0), fac / 0.26);
	} else if (fac < 0.65) {
		col = mix(vec3(0.84, 0.22, 1.0), vec3(0.42, 0.04, 0.90), (fac - 0.26) / 0.39);
	} else {
		col = mix(vec3(0.42, 0.04, 0.90), vec3(0.16, 0.01, 0.38), (fac - 0.65) / 0.35);
	}

	ALBEDO = col * mix(2.2, 1.1, fac);
	ALPHA = clamp((1.05 - fac) * 1.25, 0.0, 0.94);
}
