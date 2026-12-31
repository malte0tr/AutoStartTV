shader_type sky;
#include "noise.gdshaderinc"
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 cloud_lit : source_color;
uniform vec3 cloud_dark : source_color;
uniform float cover = 0.45;
uniform float stars = 0.0;
void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, top, pow(smoothstep(0.0, 0.75, y), 0.55));
	if (LIGHT0_ENABLED && stars < 0.5) {
		float d = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		c += LIGHT0_COLOR * (pow(d, 900.0) * 6.0 + pow(d, 24.0) * 0.16) * (1.0 - smoothstep(0.6, 0.95, cover));
	}
	if (EYEDIR.y > 0.01) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.09) * 1.15 + 3.7;
#ifdef LITE
		float n = fbm(p * 1.08 + 0.17);
#else
		float n = fbm(p + 0.35 * fbm(p * 1.7));
#endif
		float a = smoothstep(1.0 - cover - 0.17, 1.0 - cover + 0.20, n + 0.12) * smoothstep(0.01, 0.16, EYEDIR.y);
		float lit = clamp((n - fbm(p + LIGHT0_DIRECTION.xz * 0.22 + 0.1)) * 3.0 + 0.55, 0.0, 1.0);
		c = mix(c, mix(cloud_dark, cloud_lit, lit), a * 0.92);
		if (stars > 0.5) { vec2 g = EYEDIR.xz / (EYEDIR.y + 0.3) * 90.0; vec2 i = floor(g); float s = h21(i); vec2 q = fract(g) - 0.5; c += vec3(0.8, 0.85, 1.0) * step(0.985, s) * smoothstep(0.12, 0.0, length(q)) * (1.0 - a) * 0.7; }
	}
	COLOR = c;
}
