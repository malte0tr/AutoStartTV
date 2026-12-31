shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
// Ortbeton: Schalungsfelder 2,5 m x 1,25 m, Ankerloecher, Wasserfahnen. UV in Metern
void fragment() {
	vec2 u = UV;
	float d = length(VERTEX), near = 1.0 - smoothstep(25.0, 80.0, d);
	vec2 cell = vec2(2.5, 1.25), g = u / cell, id = floor(g), f = (g - id) * cell;
	float aa = fwidth(u.x) + fwidth(u.y) + 0.006;
	float j = min(min(f.x, cell.x - f.x), min(f.y, cell.y - f.y));
	vec3 c = COLOR.rgb * (0.93 + 0.12 * g21(id + 3.0));
#ifdef LITE
	if (near > 0.01) c *= 0.95 + 0.10 * n21(u * 5.0) * near;
#else
	c *= 0.95 + 0.10 * n21(u * 5.0) * near + 0.06 * (n21(u * 0.7) - 0.5);
#endif
	c *= mix(1.0, 0.86, (1.0 - smoothstep(0.004, 0.010 + aa * 0.6, j)) * near);
	vec2 h = abs(f - cell * 0.5) - vec2(0.75, 0.32);
	c *= mix(1.0, 0.75, (1.0 - smoothstep(0.012, 0.018 + aa * 0.5, length(h))) * (1.0 - smoothstep(10.0, 28.0, d)));
	c *= 1.0 - 0.16 * smoothstep(0.5, 0.85, n21(vec2(u.x * 1.6, u.y * 0.12)));
	ALBEDO = pow(c, vec3(1.75));
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
