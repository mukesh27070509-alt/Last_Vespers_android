shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// Leaf Translucency & Tree Shaking Wind Shader (GLES2-safe)
uniform sampler2D leaf_tex : hint_albedo;
uniform vec4 leaf_tint : hint_color = vec4(0.75, 0.85, 0.68, 1.0);
uniform vec4 translucency_color : hint_color = vec4(0.55, 0.72, 0.34, 1.0);
uniform float translucency_strength : hint_range(0.0, 1.5) = 0.65;
uniform float wind_speed : hint_range(0.0, 6.0) = 1.8;
uniform float wind_strength : hint_range(0.0, 0.6) = 0.16;
uniform float gust_scale : hint_range(0.1, 3.0) = 0.75;
uniform float alpha_cutoff : hint_range(0.0, 1.0) = 0.42;

void vertex() {
	float h = clamp((VERTEX.y - 1.5) * 0.25, 0.0, 1.0);
	float t = TIME * wind_speed;
	float sway_x = sin(t + VERTEX.x * gust_scale + VERTEX.z * 0.5) * wind_strength * h;
	float sway_z = cos(t * 0.82 + VERTEX.z * gust_scale) * wind_strength * 0.65 * h;
	float flutter = sin(t * 3.4 + VERTEX.y * 5.0 + VERTEX.x * 4.0) * (wind_strength * 0.18) * h;
	VERTEX.x += sway_x + flutter;
	VERTEX.z += sway_z;
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	if (tex.a < alpha_cutoff) {
		discard;
	}
	// Backlit leaf translucency approximation
	float back_rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	vec3 sss = translucency_color.rgb * translucency_strength * (0.25 + 0.75 * back_rim);

	ALBEDO = tex.rgb * leaf_tint.rgb;
	ROUGHNESS = 0.68;
	SPECULAR = 0.25;
	EMISSION = sss * tex.rgb;
}
