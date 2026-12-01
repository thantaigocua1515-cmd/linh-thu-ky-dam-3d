shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D n_fbm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D n_cell : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float energy = 2.2;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	vec2 fl = vec2(texture(n_fbm, p * 0.03 + TIME * 0.01).r, texture(n_fbm, p * 0.03 + 0.5 - TIME * 0.008).r) - 0.5;
	float c = texture(n_cell, p * 0.12 + fl * 0.6 + TIME * 0.006).r;
	float f = texture(n_fbm, p * 0.07 + fl).r;
	float crust = smoothstep(0.25, 0.05, c) ;
	vec3 hot = mix(vec3(1.0, 0.28, 0.03), vec3(1.0, 0.75, 0.25), f);
	vec3 col = mix(hot * energy, vec3(0.08, 0.04, 0.03), (1.0 - crust) * smoothstep(0.35, 0.7, f));
	ALBEDO = col;
}
