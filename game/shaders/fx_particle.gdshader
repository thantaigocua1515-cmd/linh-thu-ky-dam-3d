shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Billboarded soft sparks; COLOR from particle system.
uniform float glow = 1.5;
uniform int shape = 0; // 0 soft dot, 1 star sparkle, 2 streak
void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	mv = mv * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	MODELVIEW_MATRIX = mv;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float v = pow(max(0.0, 1.0 - r), 2.2);
	if (shape == 1) v = max(v * 0.6, max(smoothstep(0.12, 0.0, abs(p.x)) * (1.0 - abs(p.y)), smoothstep(0.12, 0.0, abs(p.y)) * (1.0 - abs(p.x))));
	float core = pow(max(0.0, 1.0 - r * 2.2), 2.0);
	ALBEDO = (COLOR.rgb * v + vec3(1.0, 0.95, 0.85) * core * glow * 0.5) * COLOR.a;
}
