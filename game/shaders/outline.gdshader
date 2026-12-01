shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
uniform float width = 0.012;
uniform sampler2D detail_h : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float dissolve = 0.0;
uniform float fade = 1.0;
uniform float hue_shift = 0.0;
varying vec3 lpos;
varying vec3 base;

void vertex() {
	lpos = VERTEX;
	base = COLOR.rgb;
	float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * width * COLOR.a * clamp(d * 0.09, 0.5, 2.6);
}

vec3 hue_rot(vec3 c, float h) {
	const vec3 k = vec3(0.57735);
	float ca = cos(h);
	return c * ca + cross(k, c) * sin(h) + k * dot(k, c) * (1.0 - ca);
}

void fragment() {
	vec3 c = base;
	if (abs(hue_shift) > 0.001) { c = max(hue_rot(c, hue_shift), vec3(0.0)); }
	ALBEDO = c * 0.18 + vec3(0.008, 0.006, 0.012);
	if (dissolve > 0.0) {
		if (texture(detail_h, lpos.xy * 9.0).r - dissolve * 1.15 + 0.1 < 0.05) { discard; }
	}
	if (fade < 0.999) {
		float dither = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
		if (dither > fade) { discard; }
	}
}
