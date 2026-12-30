shader_type spatial;
render_mode specular_disabled;
#include "noise.gdshaderinc"
// UV.x = Koerperteil: 0 Jacke, 1 Hose, 2 Haut, 3 Haare, 4 Schuhe, 5 Tasche. Instanzfarbe = Jacke
varying flat vec3 col;
void vertex() {
	vec3 j = COLOR.rgb;
	float a = h21(j.rg * 91.0 + 1.0), b = h21(j.gb * 77.0 + 5.0);
	int p = int(UV.x + 0.5);
	vec3 skin = mix(vec3(0.33, 0.21, 0.15), vec3(0.80, 0.60, 0.48), sqrt(a));
	vec3 hair = b < 0.35 ? vec3(0.07, 0.05, 0.04) : b < 0.7 ? vec3(0.22, 0.14, 0.08) : b < 0.86 ? vec3(0.52, 0.40, 0.22) : vec3(0.55, 0.54, 0.52);
	vec3 leg = a < 0.45 ? vec3(0.10, 0.13, 0.22) : a < 0.75 ? vec3(0.08, 0.08, 0.09) : vec3(0.32, 0.28, 0.22);
	col = p == 0 ? j : p == 1 ? leg : p == 2 ? skin : p == 3 ? hair : p == 4 ? vec3(0.06) : j.brg * 0.6;
	if (p == 5 && b < 0.5) VERTEX = vec3(0.0, 1.1, 0.0);      // nur jede zweite Person traegt eine Tasche
}
void fragment() { ALBEDO = pow(col, vec3(1.8)); ROUGHNESS = 0.95; }
