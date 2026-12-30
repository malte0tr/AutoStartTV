shader_type spatial;
render_mode unshaded, cull_disabled;
#include "noise.gdshaderinc"
// Tunnelroehre: das Licht der Tunnelleuchten (alle 15 m) ist eingerechnet
void fragment() {
	float d = length(VERTEX), near = 1.0 - smoothstep(20.0, 70.0, d);
	float u = 7.5 - abs(fract(UV.x / 15.0) - 0.5) * 15.0;
	float l = 0.13 + 0.40 * exp(-u * u * 0.09);
	float aa = fwidth(UV.x) + 0.01;
	float sx = abs(fract(UV.x / 7.5 + 0.5) - 0.5) * 7.5, sy = abs(fract(UV.y / 2.0 + 0.5) - 0.5) * 2.0;
	vec3 c = COLOR.rgb * (0.94 + 0.08 * g21(floor(UV / vec2(7.5, 2.0)))) * (0.95 + 0.1 * n21(UV * 4.0) * near);
	c *= 1.0 - 0.22 * smoothstep(0.55, 0.9, n21(vec2(UV.x * 0.9, UV.y * 0.15)));
	c *= mix(0.45, 1.0, smoothstep(0.02, 0.04 + aa, sx));
	c *= mix(1.0, mix(0.8, 1.0, smoothstep(0.005, 0.01 + aa, sy)), near);
	float hl = 0.40 * exp(-d * 0.045);
	ALBEDO = pow(c, vec3(2.0)) * (l * vec3(1.0, 0.94, 0.83) + hl) * 2.0;
}
