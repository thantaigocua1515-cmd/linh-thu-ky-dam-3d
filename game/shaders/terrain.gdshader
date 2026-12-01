shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// COLOR = biome weights (r bamboo, g swamp, b volcano, a town); UV.x = road, UV.y = lava heat
uniform sampler2D n_cell : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D n_fbm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D n_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float time_k = 0.0;
uniform float wet = 0.0;

varying vec3 wp;
varying vec4 bw;
varying vec2 ex;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	bw = COLOR;
	ex = UV;
}

vec3 grass_col(vec2 p, float n1, float n2) {
	vec3 a = vec3(0.20, 0.34, 0.10);
	vec3 b = vec3(0.36, 0.46, 0.16);
	vec3 c = vec3(0.30, 0.26, 0.14);
	return mix(mix(a, b, n1), c, smoothstep(0.62, 0.8, n2) * 0.6);
}

void fragment() {
	vec2 p = wp.xz;
	float f1 = texture(n_fbm, p * 0.021).r;
	float f2 = texture(n_fbm, p * 0.093 + 0.37).r;
	float f3 = texture(n_fbm, p * 0.4).r;
	float cl = texture(n_cell, p * 0.18).r;
	float cl2 = texture(n_cell, p * 0.55).r;
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	// bamboo: lush grass + moss + leaf litter
	vec3 cb = grass_col(p, f1, f2) * (0.85 + 0.3 * f3);
	cb = mix(cb, vec3(0.32, 0.27, 0.16), smoothstep(0.55, 0.75, f2) * 0.5);
	// swamp: dark peat mud, algae, puddles
	vec3 cs = mix(vec3(0.12, 0.14, 0.09), vec3(0.22, 0.25, 0.12), f1);
	cs = mix(cs, vec3(0.24, 0.17, 0.26), smoothstep(0.6, 0.8, f2) * 0.45);
	float shore = smoothstep(0.4, -0.3, wp.y);
	cs = mix(cs, vec3(0.07, 0.08, 0.06), shore);
	// volcano: basalt + ash + ember cracks
	vec3 cv = mix(vec3(0.11, 0.09, 0.085), vec3(0.27, 0.23, 0.21), f1 * 0.8 + cl * 0.3);
	cv = mix(cv, vec3(0.42, 0.40, 0.38), smoothstep(0.62, 0.85, f2) * 0.5);
	// town: cobble paving (voronoi)
	vec3 ct = mix(vec3(0.42, 0.40, 0.36), vec3(0.56, 0.52, 0.45), cl2);
	ct *= 0.75 + 0.35 * smoothstep(0.02, 0.2, cl2);
	ct = mix(ct, grass_col(p, f1, f2), smoothstep(0.55, 0.7, f1) * 0.55);
	vec4 w = bw / max(bw.r + bw.g + bw.b + bw.a, 0.001);
	vec3 col = cb * w.r + cs * w.g + cv * w.b + ct * w.a;
	// road (packed earth with stones)
	float road = ex.x * (1.0 - w.a);
	vec3 cr = mix(vec3(0.36, 0.29, 0.20), vec3(0.48, 0.42, 0.33), cl) * (0.85 + 0.25 * f3);
	col = mix(col, cr, smoothstep(0.15, 0.6, road + (f3 - 0.5) * 0.3));
	// cliffs
	vec3 rock = mix(vec3(0.30, 0.29, 0.27), vec3(0.45, 0.43, 0.40), cl) * mix(vec3(1.0), vec3(0.7, 0.6, 0.55), w.b);
	col = mix(col, rock, smoothstep(0.28, 0.5, slope + (f2 - 0.5) * 0.2));
	// lava heat glow
	float heat = ex.y * smoothstep(0.35, 0.05, cl);
	col = mix(col, col * 0.4, ex.y);
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = mix(0.92, 0.35, shore * w.g + wet * 0.5);
	SPECULAR = 0.35;
	NORMAL_MAP = texture(n_nrm, p * 0.12).rgb;
	NORMAL_MAP_DEPTH = 1.2 + slope * 2.0;
	EMISSION = vec3(1.0, 0.32, 0.06) * heat * (2.5 + 1.5 * sin(TIME * 1.3 + p.x * 0.2));
}
