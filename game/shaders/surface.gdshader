shader_type spatial;
render_mode cull_disabled;
// Beton, Dach, Bahnsteig, Schotter: Vertexfarbe + prozedurale Koernung
uniform float grain = 0.06;
uniform float scale = 3.0;
uniform float rough = 0.95;
uniform float metal = 0.0;
uniform float wet = 0.0;
varying vec3 wp;
float h(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = length(VERTEX);
	float fade = 1.0 - smoothstep(20.0, 90.0, d);
#ifdef LITE
	float k = 0.0, big = 0.0;
	if (fade > 0.01 && grain > 0.0) k = n3(wp * scale) - 0.5;
#else
	float k = n3(wp * scale) - 0.5;
	float big = n3(wp * 0.35) - 0.5;
#endif
	vec3 c = COLOR.rgb * (1.0 + k * grain * 4.0 * fade + big * 0.10);
	ALBEDO = pow(max(c, vec3(0.0)), vec3(2.0));
	ROUGHNESS = mix(rough, rough * 0.35, wet);
	ALBEDO *= mix(1.0, 0.6, wet);
	METALLIC = metal;
}
