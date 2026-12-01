shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Generic additive VFX surface. mode selects pattern; t = normalized age 0..1.
uniform int mode = 0;
uniform float t = 0.0;
uniform float alpha = 1.0;
uniform vec3 col : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 core : source_color = vec3(1.0, 0.95, 0.8);
uniform float glow = 1.4;
uniform float seed = 0.0;
uniform sampler2D n_cell : repeat_enable, filter_linear_mipmap;
uniform sampler2D n_fbm : repeat_enable, filter_linear_mipmap;
uniform bool billboard = false;
void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
	}
}

float ring(float r, float c, float w) { return smoothstep(w, 0.0, abs(r - c)); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float tm = TIME + seed * 7.0;
	float v = 0.0;
	float hot = 0.0;
	if (mode == 0) { // telegraph: bagua runes + charging fill
		float edge = ring(r, 0.95, 0.04);
		float inner = ring(r, 0.72, 0.025);
		float ticks = step(0.75, fract((a / 6.2832) * 8.0 + tm * 0.15)) * step(0.74, r) * step(r, 0.93);
		float runes = step(0.6, texture(n_cell, vec2(a / 6.2832 * 3.0 + tm * 0.05, r * 0.4) ).r) * step(0.74, r) * step(r, 0.93);
		float fill = step(r, t) * 0.25 * step(r, 1.0);
		float sweep = ring(r, t, 0.05);
		v = edge + inner * 0.7 + (ticks * 0.6 + runes * 0.35) + fill + sweep;
		hot = edge * 0.5 + sweep;
		v *= step(r, 1.0);
	} else if (mode == 1) { // soft glow disc
		v = pow(max(0.0, 1.0 - r), 2.0);
		hot = pow(max(0.0, 1.0 - r * 1.6), 3.0);
	} else if (mode == 2) { // shockwave ring
		float rr = mix(0.1, 0.98, sqrt(t));
		v = ring(r, rr, mix(0.12, 0.03, t)) * (1.0 - t);
		v *= 0.7 + 0.6 * texture(n_fbm, vec2(a * 0.6, t)).r;
		hot = v * 0.6;
	} else if (mode == 3) { // beam / pillar on cylinder (UV.x around, UV.y along)
		float n = texture(n_fbm, vec2(UV.x * 2.0, UV.y * 1.5 - tm * 2.2)).r;
		float n2 = texture(n_cell, vec2(UV.x * 3.0 + tm * 0.4, UV.y * 2.0 - tm * 3.0)).r;
		float ends = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.85, UV.y);
		v = (0.45 + n * 0.9 + step(0.55, n2) * 0.6) * ends;
		hot = step(0.62, n) * ends;
	} else if (mode == 4) { // solid streak (lightning, slash)
		v = 1.0; hot = 1.0;
	} else if (mode == 5) { // ground cracks
		float c = texture(n_cell, UV * 1.4 + seed).r;
		float line = smoothstep(0.08, 0.0, c);
		v = line * smoothstep(1.0, 0.6, r) * (0.8 + 0.4 * sin(tm * 8.0 + r * 9.0));
		v += pow(max(0.0, 1.0 - r), 3.0) * 0.4;
		hot = line;
	} else if (mode == 6) { // vortex swirl
		float sw = sin(a * 4.0 + r * 9.0 - tm * 7.0);
		v = smoothstep(0.3, 1.0, sw) * smoothstep(1.0, 0.25, r) + pow(max(0.0, 1.0 - r * 3.0), 2.0) * 0.6;
		hot = smoothstep(0.85, 1.0, sw) * smoothstep(0.8, 0.3, r);
	} else if (mode == 7) { // lotus/heal sigil
		float petals = abs(cos(a * 4.0 + tm * 0.5));
		float pr = mix(0.35, 0.92, petals);
		v = ring(r, pr, 0.05) + ring(r, 0.3, 0.03) + ring(r, 0.96, 0.025) * 0.6;
		v *= step(r, 1.0);
		hot = ring(r, 0.3, 0.03);
	} else if (mode == 8) { // hex shield dome on sphere
		vec2 h = UV * vec2(18.0, 9.0);
		vec2 g = abs(fract(h + vec2(0.5 * floor(h.y), 0.0)) - 0.5);
		float hx = smoothstep(0.42, 0.5, max(g.x, g.y * 1.15));
		float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
		v = hx * 0.55 + fr * 0.9 + 0.06;
		hot = fr * 0.4 + hx * step(0.7, texture(n_fbm, UV + tm * 0.1).r);
	} else if (mode == 9) { // trail ribbon (UV.x along length 0=head)
		v = (1.0 - UV.x) * smoothstep(0.0, 0.4, 1.0 - abs(UV.y * 2.0 - 1.0));
		hot = v * v;
	}
	float fade = (mode == 2) ? 1.0 : smoothstep(1.0, 0.75, t) * smoothstep(0.0, 0.06, t + 0.03);
	vec3 c = col * v + core * hot * glow;
	ALBEDO = c * fade * alpha;
}
