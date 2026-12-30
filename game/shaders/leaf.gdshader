shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "noise.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway = 0.05;
uniform float far = 0.0;
varying vec3 tint;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float r = h21(floor(o.xz * 3.0));
	tint = mix(vec3(0.86, 0.95, 0.8), vec3(1.12, 1.04, 0.85), r) * COLOR.r;
	VERTEX.xz += sin(TIME * (1.1 + r) + o.x + VERTEX.y * 0.7) * sway * (VERTEX.y * 0.2);
}
void fragment() {
	vec4 t = texture(tex, UV);
	if (far > 0.5) { ALBEDO = t.rgb * tint; }
	else {
		ALBEDO = t.rgb * tint;
		ALPHA = clamp((t.a - 0.4) / max(fwidth(t.a), 0.001) + 0.5, 0.0, 1.0) ;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		if (!FRONT_FACING) NORMAL = -NORMAL;
	}
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.10, 0.13, 0.04);
}
