shader_type spatial;
render_mode cull_disabled;
#include "noise.gdshaderinc"
// Bodenkarte; Alphakanal = Lichtkegel der Strassenlaternen
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float night = 0.0;
uniform float wet = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 m = texture(map, UV);
	vec3 c = mix(vec3(dot(m.rgb, vec3(0.3, 0.6, 0.1))), m.rgb, 0.8);
	float d = length(VERTEX), fade = 1.0 - smoothstep(12.0, 90.0, d);
	float green = smoothstep(0.0, 0.05, m.g - max(m.r, m.b));
#ifdef LITE
	float k = 0.0;
	if (fade > 0.01) k = (n21(wp.xz * 15.0) - 0.5) * 0.8;
#else
	float k = n21(wp.xz * 11.0) * 0.5 + n21(wp.xz * 31.0) * 0.5 - 0.5;
#endif
	c *= 1.0 + k * fade * mix(0.28, 0.8, green);
	c *= mix(1.0, 0.62, wet * (1.0 - green));
	ALBEDO = c;
	EMISSION = c * m.a * night * vec3(1.0, 0.78, 0.5) * 1.7;
	ROUGHNESS = mix(0.95, mix(0.28, 0.9, green), wet);
	SPECULAR = mix(0.2, 0.5, wet);
}
