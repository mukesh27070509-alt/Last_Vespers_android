shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Parallax Occlusion Mapping (POM) Shader (GLES2-safe)
// Simulates deep stone/brick/trim-sheet relief using height map ray-marching.
uniform sampler2D albedo_tex : hint_albedo;
uniform sampler2D normal_tex : hint_normal;
uniform sampler2D height_tex : hint_white;
uniform float height_scale : hint_range(0.0, 0.12) = 0.045;
uniform int pom_steps : hint_range(1, 8) = 5;
uniform float uv_scale = 2.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.78;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.05;
uniform vec4 tint_color : hint_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec2 base_uv = UV * uv_scale;

	// Tangent-space view direction approximation
	vec3 view_dir = normalize(VIEW);
	vec2 p = view_dir.xy * (height_scale / max(view_dir.z, 0.25));

	float num_layers = float(pom_steps);
	float layer_depth = 1.0 / num_layers;
	float cur_depth = 0.0;
	vec2 delta_uv = p / num_layers;
	vec2 cur_uv = base_uv;
	float cur_h = 1.0 - texture(height_tex, cur_uv).r;

	for (int i = 0; i < 8; i++) {
		if (i >= pom_steps) {
			break;
		}
		if (cur_depth < cur_h) {
			cur_uv -= delta_uv;
			cur_h = 1.0 - texture(height_tex, cur_uv).r;
			cur_depth += layer_depth;
		}
	}

	// Single linear interpolation refinement between last two steps
	vec2 prev_uv = cur_uv + delta_uv;
	float after_depth = cur_h - cur_depth;
	float before_depth = (1.0 - texture(height_tex, prev_uv).r) - cur_depth + layer_depth;
	float w = after_depth / max(abs(after_depth - before_depth), 0.0001);
	vec2 final_uv = mix(cur_uv, prev_uv, clamp(w, 0.0, 1.0));

	vec3 col = texture(albedo_tex, final_uv).rgb * tint_color.rgb;
	// Subtle crevice self-occlusion from height map
	float ao = mix(0.68, 1.0, texture(height_tex, final_uv).r);

	ALBEDO = col * ao;
	NORMALMAP = texture(normal_tex, final_uv).rgb;
	NORMALMAP_DEPTH = 1.0;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
}
