shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D n_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D n_fbm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.05, 0.12, 0.10);
uniform vec3 shallow : source_color = vec3(0.16, 0.26, 0.17);
uniform float rain = 0.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wp.x * 0.35 + TIME * 1.1) * 0.03 + cos(wp.z * 0.3 + TIME * 0.9) * 0.03;
}
void fragment() {
	vec2 p = wp.xz;
	vec3 n1 = texture(n_nrm, p * 0.05 + TIME * vec2(0.012, 0.008)).rgb;
	vec3 n2 = texture(n_nrm, p * 0.09 - TIME * vec2(0.01, 0.014)).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.6 + rain;
	float alg = smoothstep(0.55, 0.72, texture(n_fbm, p * 0.04).r);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(mix(deep, shallow, 0.4), vec3(0.05, 0.09, 0.02), alg * 0.7);
	ROUGHNESS = mix(0.04, 0.5, alg);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = clamp(0.82 + fres * 0.2, 0.0, 0.97);
	EMISSION = vec3(0.35, 0.15, 0.5) * smoothstep(0.78, 0.82, texture(n_fbm, p * 0.2 + TIME * 0.01).r) * 0.25;
}
