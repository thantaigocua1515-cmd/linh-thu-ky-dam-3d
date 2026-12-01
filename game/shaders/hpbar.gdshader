shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;
uniform float v = 1.0;
uniform float sh = 0.0;
uniform vec4 col : source_color = vec4(0.36, 1.0, 0.54, 1.0);
void vertex() {
	// billboard, constant-ish screen size
	vec3 c = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float k = clamp(-c.z * 0.06, 0.6, 3.0);
	VERTEX = c + vec3(VERTEX.xy * k, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}
void fragment() {
	vec2 p = UV;
	float inside = step(0.04, p.x) * step(p.x, 0.96) * step(0.2, p.y) * step(p.y, 0.8);
	float x = (p.x - 0.04) / 0.92;
	vec3 c = mix(vec3(0.08, 0.06, 0.06), col.rgb, step(x, v));
	c = mix(c, vec3(0.75, 0.9, 1.0), step(x, sh) * step(p.y, 0.45) * 0.8);
	ALBEDO = mix(vec3(0.02), c, inside);
	ALPHA = 0.92;
}
