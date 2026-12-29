shader_type spatial;
render_mode diffuse_lambert, specular_blinn;

uniform sampler2D tex_clean : hint_albedo;
uniform sampler2D tex_ruin : hint_albedo;
uniform float reality_mix : hint_range(0.0, 1.0) = 0.0;
uniform float jitter_scale : hint_range(80.0, 4096.0) = 4096.0;
uniform vec4 tint_color : hint_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float uv_scale = 1.0;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 c_clean = texture(tex_clean, uv).rgb;
	vec3 c_ruin = texture(tex_ruin, uv).rgb;
	ALBEDO = mix(c_clean, c_ruin, reality_mix) * tint_color.rgb;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
}
