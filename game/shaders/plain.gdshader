shader_type spatial;
// Zusammengefasste einfache Werkstoffe (MB.merge): Eckfarbe = Farbe, Alpha = Rauheit, UV = (Metall, Leuchten).
// Der Kompatibilitaets-Renderer rechnet in sRGB, die Farben brauchen deshalb keine Umrechnung.
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = COLOR.a;
	METALLIC = UV.x;
	EMISSION = COLOR.rgb * UV.y;
}
