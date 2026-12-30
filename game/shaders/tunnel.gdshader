shader_type spatial;
render_mode unshaded, cull_disabled;
// Tunnelroehre: Licht der Tunnelleuchten (alle 15 m) ist eingerechnet
varying vec3 wp;
uniform vec4 head : source_color = vec4(0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n2(vec2 x) { vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	float u = abs(fract(UV.x / 15.0) - 0.5) * 15.0;
	float l = 0.11 + 0.42 * exp(-(7.5 - u) * (7.5 - u) * 0.10);
	float seam = smoothstep(0.0, 0.03, abs(fract(UV.x / 7.5) - 0.5) - 0.004);
	vec3 c = COLOR.rgb * (0.86 + 0.28 * n2(UV * vec2(0.6, 1.4))) * mix(0.6, 1.0, seam);
	float hl = 0.42 * exp(-length(VERTEX) * 0.045) ;
	ALBEDO = pow(c, vec3(2.0)) * (l * vec3(1.0, 0.93, 0.8) + hl) * 2.0;
}
