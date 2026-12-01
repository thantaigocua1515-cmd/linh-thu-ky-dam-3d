shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Instanced grass ring that wraps around the player; heights/biome from baked map.
uniform sampler2D hmap : filter_linear, repeat_disable;  // r=height g=grass density b=swamp a=volcano
uniform sampler2D n_fbm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 center;
uniform float half = 240.0;
uniform float ext = 40.0;
varying float shade;
varying vec3 tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - o;
	vec3 base = vec3(INSTANCE_CUSTOM.x, 0.0, INSTANCE_CUSTOM.y) * 2.0 * ext - ext;
	vec2 wpos = center + mod(base.xz - center + ext, 2.0 * ext) - ext;
	vec4 m = texture(hmap, (wpos + half) / (2.0 * half));
	float dens = clamp(m.g * 1.3 - 0.1, 0.0, 1.0) * (1.0 - m.a);
	float reed = m.b;
	float dist = length(wpos - center);
	float fadek = 1.0 - smoothstep(ext * 0.7, ext, dist);
	float keep = step(INSTANCE_CUSTOM.z, max(dens, reed * 0.35));
	float hs = (0.55 + 0.7 * INSTANCE_CUSTOM.z) * (1.0 + reed * 1.6) * keep * fadek;
	lp.y *= hs; lp.xz *= mix(1.0, 0.6, reed);
	float wind = texture(n_fbm, wpos * 0.02 + TIME * 0.05).r - 0.5;
	lp.xz += vec2(wind, wind * 0.6) * UV.y * UV.y * 0.6 + sin(TIME * 2.2 + wpos.x) * 0.04 * UV.y;
	vec3 world = vec3(wpos.x, m.r - 0.02, wpos.y) + lp;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	shade = UV.y;
	float v = texture(n_fbm, wpos * 0.021).r;
	tint = mix(mix(vec3(0.16, 0.30, 0.07), vec3(0.42, 0.5, 0.16), v), vec3(0.26, 0.3, 0.14), reed);
}
void fragment() {
	ALBEDO = pow(tint * mix(0.55, 1.1, shade), vec3(2.2));
	ROUGHNESS = 0.8;
	BACKLIGHT = vec3(0.25, 0.35, 0.1);
}
