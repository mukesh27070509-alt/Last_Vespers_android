shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Volumetric God Rays Shader (GLES2-safe additive light shafts)
uniform vec4 ray_color : hint_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.22;
uniform float shimmer_speed : hint_range(0.0, 2.0) = 0.35;
uniform float edge_softness : hint_range(0.5, 4.0) = 1.8;

void fragment() {
	// Vertical falloff (bright near window top, fades near floor)
	float v_fade = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.15, UV.y);
	// Horizontal soft beam edge
	float h_dist = abs(UV.x - 0.5) * 2.0;
	float h_fade = pow(clamp(1.0 - h_dist, 0.0, 1.0), edge_softness);
	// Fresnel fade when viewed edge-on
	float view_fade = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.4);
	// Subtle animated dust shimmer
	float dust = 0.82 + 0.18 * sin(UV.y * 12.0 - TIME * shimmer_speed + UV.x * 5.0);

	float alpha = v_fade * h_fade * view_fade * dust * intensity;
	ALBEDO = ray_color.rgb * alpha;
	ALPHA = alpha;
}
