shader_type canvas_item;

uniform float color_depth : hint_range(4.0, 64.0) = 64.0;
uniform float pixel_size : hint_range(1.0, 6.0) = 1.0;
uniform float dither_amount : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.36;
uniform float hallucination_intensity : hint_range(0.0, 1.0) = 0.05;
uniform float outline_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;

	if (hallucination_intensity > 0.1) {
		float wave = sin(uv.y * 14.0 + TIME * 4.0) * 0.0045 * hallucination_intensity;
		uv.x = clamp(uv.x + wave, 0.0, 1.0);
	}

	vec4 col = texture(SCREEN_TEXTURE, uv);

	// Clean PC gothic color grading & dread tint
	float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	col.rgb = mix(vec3(lum) * vec3(0.95, 0.97, 0.94), col.rgb, 0.88);
	col.rgb = clamp((col.rgb - 0.5) * 1.04 + 0.46, 0.0, 1.0);
	col.r += hallucination_intensity * 0.08;
	col.gb -= hallucination_intensity * 0.04;

	vec2 uv_centered = SCREEN_UV - vec2(0.5);
	float vig = 1.0 - dot(uv_centered, uv_centered) * (vignette_strength + hallucination_intensity * 0.35) * 2.0;
	col.rgb *= clamp(vig, 0.18, 1.0);

	COLOR = vec4(col.rgb, 1.0);
}
