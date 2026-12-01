shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Code-built creatures/heroes. COLOR.rgb linear albedo, COLOR.a outline factor, UV.x emission, UV.y material id, UV2 eye coords.
// 0 fur 1 scale 2 horn 3 eye 4 cloth 5 skin 6 metal 7 leaf 8 feather 9 slit-eye 10 flame 11 hair
uniform sampler2D detail_h : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float hurt = 0.0;
uniform float hue_shift = 0.0;
uniform float sat = 1.0;
uniform float dissolve = 0.0;
uniform vec3 dissolve_col : source_color = vec3(1.0, 0.85, 0.4);
uniform float emit_energy = 1.6;
uniform vec3 emit_tint : source_color = vec3(1.0);
uniform float fade = 1.0;
uniform vec3 shade_tint : source_color = vec3(0.42, 0.5, 0.78);
varying vec3 lpos;
varying vec3 lnrm;
varying float matv;
varying float emitv;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
	matv = UV.y;
	emitv = UV.x;
	if (abs(UV.y - 10.0) < 0.5) {
		float w = sin(TIME * 9.0 + VERTEX.y * 18.0 + VERTEX.x * 11.0) * 0.5 + 0.5;
		VERTEX += NORMAL * w * 0.025 + vec3(0.0, w * 0.02, 0.0);
	}
}

vec3 hue_rot(vec3 c, float h) {
	const vec3 k = vec3(0.57735);
	float ca = cos(h);
	return c * ca + cross(k, c) * sin(h) + k * dot(k, c) * (1.0 - ca);
}

float tri(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z + 1e-4);
	return texture(detail_h, p.yz).r * w.x + texture(detail_h, p.xz).r * w.y + texture(detail_h, p.xy).r * w.z;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (abs(hue_shift) > 0.001) { c = max(hue_rot(c, hue_shift), vec3(0.0)); }
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	int m = int(matv + 0.5);
	float h = tri(lpos * 9.0, lnrm);
	vec3 e = vec3(0.0);
	float rough = 0.85;
	if (m == 3 || m == 9) {
		vec2 q = UV2;
		float r = length(q);
		vec3 iris = c * mix(1.35, 0.45, smoothstep(-0.9, 0.7, q.y));
		iris += c * 0.6 * smoothstep(0.75, 0.2, length(q - vec2(0.0, -0.55)));
		float pup = (m == 9) ? length(q * vec2(3.2, 0.95)) : r * 1.7;
		vec3 ec = mix(vec3(0.02, 0.015, 0.03), iris, smoothstep(0.62, 0.7, pup));
		ec = mix(ec, vec3(0.02, 0.015, 0.03), smoothstep(0.84, 0.92, r));
		float hl = smoothstep(0.24, 0.18, length(q - vec2(-0.3, 0.38))) + smoothstep(0.11, 0.07, length(q - vec2(0.32, -0.3)));
		ec = mix(ec, vec3(1.0), clamp(hl, 0.0, 1.0));
		c = ec;
		e = vec3(1.0) * hl * 0.5 + iris * 0.12;
		rough = 0.1;
	} else if (m == 0 || m == 11) {
		c *= mix(0.86, 1.06, h);
	} else if (m == 1) {
		float cell = smoothstep(0.3, 0.7, tri(lpos * 16.0, lnrm));
		c *= mix(0.78, 1.08, cell);
		rough = 0.5;
	} else if (m == 2) {
		rough = 0.2;
	} else if (m == 6) {
		rough = 0.3;
	} else if (m == 8) {
		c *= mix(0.9, 1.05, h);
	} else if (m == 10) {
		float f = sin(TIME * 7.0 + lpos.y * 25.0) * 0.5 + 0.5;
		e = c * (0.35 + f * 0.35);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = (m == 6) ? 0.6 : 0.0;
	SPECULAR = 0.3;
	e += c * emit_tint * emitv * emit_energy;
	e += vec3(1.0, 0.45, 0.4) * hurt * 1.2;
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

void light() {
	int m = int(matv + 0.5);
	float ndl = dot(NORMAL, LIGHT);
	float wrap = (m == 0 || m == 8 || m == 11) ? 0.35 : 0.15;
	float lam = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	float band = smoothstep(0.28, 0.42, lam);
	float sh = mix(lam, band, 0.65) * ATTENUATION;
	vec3 lc = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += lc * (sh + (1.0 - sh) * 0.16 * shade_tint);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * smoothstep(-0.2, 0.4, ndl) * ATTENUATION;
	DIFFUSE_LIGHT += lc * rim * 0.55;
	vec3 hv = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, hv), 0.0, 1.0);
	float sp = 0.0;
	if (m == 2 || m == 6) sp = smoothstep(0.55, 0.62, pow(nh, 40.0)) * 0.6;
	else if (m == 1) sp = pow(nh, 24.0) * 0.18;
	else if (m == 11) sp = smoothstep(0.5, 0.6, pow(nh, 24.0)) * 0.22;
	else if (m == 3 || m == 9) sp = pow(nh, 120.0) * 1.2;
	SPECULAR_LIGHT += lc * sp * ATTENUATION;
}
