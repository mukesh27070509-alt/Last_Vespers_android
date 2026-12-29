shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Clearcoat Flake Shader (GLES2-safe)
// Used for varnished coffins, ornate altar brass, wet stone, and blood pools.
uniform sampler2D albedo_tex : hint_albedo;
uniform sampler2D normal_tex : hint_normal;
uniform vec4 base_tint : hint_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float clearcoat_strength : hint_range(0.0, 1.0) = 0.85;
uniform float clearcoat_gloss : hint_range(0.0, 1.0) = 0.92;
uniform float flake_scale = 85.0;
uniform float flake_intensity : hint_range(0.0, 1.0) = 0.35;
uniform float flake_roughness : hint_range(0.05, 1.0) = 0.25;
uniform vec4 flake_color : hint_color = vec4(1.0, 0.92, 0.72, 1.0);
uniform float uv_scale = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 tex = texture(albedo_tex, uv);
	vec3 n_map = texture(normal_tex, uv).rgb * 2.0 - 1.0;

	// Micro-flake cellular sparkle mask
	vec2 cell = floor(uv * flake_scale);
	float rnd = hash21(cell);
	float sparkle = smoothstep(0.84, 0.99, rnd);

	// View-dependent clearcoat Fresnel rim sheen
	float ndotv = clamp(dot(normalize(NORMAL + n_map * 0.2), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.0) * clearcoat_strength;

	vec3 base_col = tex.rgb * base_tint.rgb;
	vec3 flake_add = flake_color.rgb * sparkle * flake_intensity * (0.4 + 0.6 * fresnel);

	ALBEDO = base_col + flake_add;
	NORMALMAP = texture(normal_tex, uv).rgb;
	NORMALMAP_DEPTH = 0.75;
	ROUGHNESS = mix(0.55, flake_roughness, clearcoat_gloss);
	METALLIC = mix(0.08, 0.45, sparkle * flake_intensity);
	SPECULAR = mix(0.45, 0.95, fresnel);
	CLEARCOAT = clearcoat_strength;
	CLEARCOAT_GLOSS = clearcoat_gloss;
	EMISSION = flake_color.rgb * sparkle * fresnel * 0.18;
}
