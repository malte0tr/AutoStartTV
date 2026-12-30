shader_type spatial;
render_mode cull_disabled;
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n2(vec2 x) { vec2 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = texture(map, UV).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.78);
	float d = length(VERTEX);
	float fade = 1.0 - smoothstep(15.0, 110.0, d);
	float green = smoothstep(0.0, 0.05, c.g - max(c.r, c.b));
	float k = n2(wp.xz * 9.0) * 0.6 + n2(wp.xz * 2.3) * 0.4 - 0.5;
	c *= 1.0 + k * fade * mix(0.16, 0.7, green);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
