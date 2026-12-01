shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// COLOR.rgb = albedo (linear), UV.x = emission strength, UV.y*10 = material id
// 0 fur 1 scale 2 horn/crystal 3 eye 4 cloth 5 skin 6 metal 7 leaf 8 feather
uniform sampler2D detail_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_h : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 7.0;
uniform float detail_strength = 1.0;
uniform float hurt = 0.0;
uniform float hue_shift = 0.0;
uniform float sat = 1.0;
uniform float dissolve = 0.0;
uniform vec3 dissolve_col : source_color = vec3(1.0, 0.85, 0.4);
uniform float emit_energy = 2.5;
uniform vec3 emit_tint : source_color = vec3(1.0);
uniform float fade = 1.0;
varying vec3 lpos;
varying vec3 lnrm;
varying float emitv;
varying float matid;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
	emitv = UV.x;
	matid = floor(UV.y * 10.0);
}

vec3 hue_rot(vec3 c, float h) {
	const vec3 k = vec3(0.57735);
	float ca = cos(h);
	return c * ca + cross(k, c) * sin(h) + k * dot(k, c) * (1.0 - ca);
}

vec4 tri(sampler2D t, vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z + 1e-4);
	return texture(t, p.yz) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (abs(hue_shift) > 0.001) { c = max(hue_rot(c, hue_shift), vec3(0.0)); }
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	int m = int(matid + 0.01);
	float sc = detail_scale * (m == 1 ? 2.2 : m == 8 ? 1.6 : m == 0 ? 1.0 : 1.4);
	float h = tri(detail_h, lpos * sc, lnrm).r;
	vec3 nm = tri(detail_n, lpos * sc, lnrm).rgb;
	float rough = 0.8; float metal = 0.0; float spec = 0.4; float nstr = 0.6;
	if (m == 0) { c *= mix(0.78, 1.1, h); rough = 0.88; spec = 0.25; nstr = 0.9; RIM = 0.35; RIM_TINT = 0.6; }
	else if (m == 1) { float cell = smoothstep(0.35, 0.65, h); c *= mix(0.7, 1.08, cell); rough = mix(0.55, 0.32, cell); spec = 0.6; nstr = 1.0; }
	else if (m == 2) { rough = 0.12; spec = 0.9; nstr = 0.2; CLEARCOAT = 1.0; CLEARCOAT_ROUGHNESS = 0.05; c *= mix(0.85, 1.1, h); }
	else if (m == 3) { rough = 0.04; spec = 1.0; nstr = 0.0; CLEARCOAT = 1.0; CLEARCOAT_ROUGHNESS = 0.0; }
	else if (m == 4) { c *= mix(0.86, 1.05, h); rough = 0.85; spec = 0.2; nstr = 0.5; }
	else if (m == 5) { rough = 0.55; spec = 0.35; nstr = 0.35; SSS_STRENGTH = 0.25; c *= mix(0.92, 1.04, h); }
	else if (m == 6) { rough = 0.28; metal = 1.0; spec = 0.7; nstr = 0.3; }
	else if (m == 7) { rough = 0.6; spec = 0.3; nstr = 0.4; BACKLIGHT = c * 0.5; c *= mix(0.85, 1.05, h); }
	else if (m == 8) { c *= mix(0.8, 1.08, h); rough = 0.62; spec = 0.35; nstr = 0.7; RIM = 0.25; RIM_TINT = 0.5; }
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = nstr * detail_strength;
	vec3 e = c * emit_tint * emitv * emit_energy;
	e += mix(vec3(1.0, 0.25, 0.2), vec3(1.0), 0.4) * hurt * 1.4;
	if (dissolve > 0.0) {
		float d = h - dissolve * 1.15 + 0.1;
		if (d < 0.0) { discard; }
		e += dissolve_col * 6.0 * (1.0 - smoothstep(0.0, 0.08, d));
	}
	EMISSION = e;
	if (fade < 0.999) {
		float dither = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
		if (dither > fade) { discard; }
	}
}
