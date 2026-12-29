shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Volumetric Smoke / Drifting Mist Shader (GLES2-safe)
uniform vec4 smoke_color : hint_color = vec4(0.62, 0.66, 0.72, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.28;
uniform float drift_speed : hint_range(0.0, 2.0) = 0.18;

float wave_noise(vec2 uv, float t) {
	float n = sin(uv.x * 6.0 + t) * cos(uv.y * 5.0 - t * 0.7);
	n += 0.5 * sin(uv.x * 13.0 - t * 1.3 + uv.y * 7.0);
	n += 0.25 * cos(uv.y * 17.0 + t * 0.9 - uv.x * 11.0);
	return clamp(n * 0.32 + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	float n1 = wave_noise(uv, TIME * drift_speed);
	float n2 = wave_noise(uv * 1.7 + vec2(2.3, 1.1), TIME * drift_speed * 0.65);
	float shape = n1 * 0.6 + n2 * 0.4;

	// Soft radial mask so smoke planes have no hard edges
	vec2 c = uv - vec2(0.5, 0.5);
	float radial = clamp(1.0 - dot(c, c) * 4.0, 0.0, 1.0);
	radial = smoothstep(0.0, 0.75, radial);

	ALBEDO = smoke_color.rgb;
	ALPHA = shape * radial * density;
}
