shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
uniform float night = 0.0;
varying vec3 wn;
#include "noise.gdshaderinc"
#define h h21
void vertex() { wn = NORMAL; }
void fragment() {
	vec3 col = COLOR.rgb;
	float dist = length(VERTEX);
	float rough = 0.95;
	vec3 em = vec3(0.0);
	float nr = 1.0 - smoothstep(20.0, 70.0, dist);
#ifdef LITE
	if (nr > 0.01) col *= 0.975 + 0.10 * (n21(UV * 9.0) - 0.5) * nr;
#else
	col *= 0.95 + 0.10 * n21(UV * 9.0) * nr + 0.05 * n21(UV * 0.5);
#endif
	col = mix(col * 0.62, col, smoothstep(0.42, 0.46, UV.y));        // Sockel
	if (COLOR.a > 0.05 && UV.y > 0.2) {
		vec2 cell = vec2(2.7, 3.0);
		vec2 g = UV / cell;
		vec2 id = floor(g);
		vec2 p = (g - id) * cell;
		float aa = max(fwidth(UV.x), fwidth(UV.y)) + 0.01;
		vec2 lo = vec2(0.75, 0.95), hi = vec2(1.95, 2.35);
		vec2 fr = smoothstep(lo - 0.12 - aa, lo - 0.12 + aa, p) * (1.0 - smoothstep(hi + 0.12 - aa, hi + 0.12 + aa, p));
		vec2 gl = smoothstep(lo - aa, lo + aa, p) * (1.0 - smoothstep(hi - aa, hi + aa, p));
		float r = h(id + COLOR.a * 91.0);
		float band = smoothstep(0.03, 0.05 + aa, abs(p.y - 0.06));
		col *= mix(0.88, 1.0, band);                              // Geschossfuge
		float sill = smoothstep(lo.x - 0.2, lo.x - 0.18, p.x) * (1.0 - smoothstep(hi.x + 0.18, hi.x + 0.2, p.x));
		col *= 1.0 - 0.28 * sill * smoothstep(0.62, 0.8, p.y) * (1.0 - smoothstep(0.8, 0.83, p.y)); // Schatten unter der Fensterbank
		col = mix(col, vec3(0.92), fr.x * fr.y * 0.9);
		float bar = 1.0 - (1.0 - smoothstep(0.02, 0.03 + aa, abs(p.x - 1.35))) * 0.8;
		float w = gl.x * gl.y * bar;
		col = mix(col, mix(vec3(0.13, 0.16, 0.19), vec3(0.55, 0.52, 0.47), step(0.72, r) * 0.6), w);
		rough = mix(rough, 0.08, w);
		METALLIC = w * 0.35;
		em = w * step(0.62, h(id * 1.7 + COLOR.a * 37.0)) * mix(vec3(1.0, 0.72, 0.38), vec3(0.95, 0.9, 0.75), r) * night * 0.9;
	}
	ALBEDO = pow(col, vec3(2.0));
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	EMISSION = em;
}
