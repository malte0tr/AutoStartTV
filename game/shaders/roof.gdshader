shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
// Ziegeldach (Alpha 0,5) bzw. Flachdach (Alpha 1)
void fragment() {
	vec3 c = COLOR.rgb;
	float d = length(VERTEX), near = 1.0 - smoothstep(30.0, 110.0, d);
	if (COLOR.a < 0.8) {
		vec2 g = UV / vec2(0.30, 0.36);
		vec2 id = vec2(floor(g.x + 0.5 * mod(floor(g.y), 2.0)), floor(g.y)), f = vec2(fract(g.x + 0.5 * mod(floor(g.y), 2.0)), fract(g.y));
		c *= mix(1.0, (0.72 + 0.38 * smoothstep(0.0, 0.3, f.y)) * (0.86 + 0.2 * sin(f.x * 3.14159)) * (0.88 + 0.24 * g21(id)), near);
		c *= 0.92 + 0.16 * n21(UV * 0.6);
	} else c *= 0.92 + 0.14 * n21((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz * 0.8);
	ALBEDO = pow(c, vec3(2.0));
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
