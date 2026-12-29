shader_type spatial;
render_mode diffuse_toon, specular_toon;

uniform sampler2D base_color : hint_albedo;
uniform sampler2D ilm_map : hint_white;
uniform sampler2D shadow_ramp : hint_albedo;
uniform sampler2D aniso_shift : hint_white;
uniform sampler2D matcap_tex : hint_albedo;
uniform sampler2D inner_lines : hint_white;

varying vec3 view_normal;

void vertex() {
	view_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = texture(base_color, UV).rgb;
	vec3 line_art = texture(inner_lines, UV).rgb;
	vec2 matcap_uv = view_normal.xy * 0.5 + 0.5;
	vec3 mc = texture(matcap_tex, matcap_uv).rgb;
	vec4 ilm = texture(ilm_map, UV);

	ALBEDO = base * line_art + mc * ilm.r * 0.18;
}

void light() {
	vec4 ilm = texture(ilm_map, UV);
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	// Forced AO (Green channel) biases shadowed areas
	float light_intensity = clamp(ndl * ilm.g * ATTENUATION, 0.02, 0.98);
	// Material ID (Alpha channel) selects row in Shadow Ramp
	float ramp_v = clamp(ilm.a, 0.05, 0.95);
	vec3 ramp_col = texture(shadow_ramp, vec2(light_intensity, ramp_v)).rgb;

	// Anisotropic Angel Ring specular highlight
	vec3 half_vec = normalize(LIGHT + VIEW);
	float shift = texture(aniso_shift, UV).r - 0.5;
	float spec_dot = max(0.0, dot(NORMAL, half_vec) + shift * 0.15);
	float spec_thresh = mix(0.96, 0.80, ilm.b);
	float spec = step(spec_thresh, spec_dot) * ilm.r;

	DIFFUSE_LIGHT += ALBEDO * ramp_col * LIGHT_COLOR;
	SPECULAR_LIGHT += vec3(spec) * LIGHT_COLOR * 0.45;
}
