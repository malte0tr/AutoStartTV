class_name Giebel extends Bau
## Giebel: Bahnsteige mit Rampen und weissen Flachdaechern, Gleis 3 der U16, Bushaltestelle der Linie 90
## an der Engelbergstraße.

func _init(halts: Stations, path: TrackPath, st: Dictionary) -> void:
	super(halts, path, 1822.0, -3.48)
	var b := MB.new()
	var gy := func(u: float) -> float: return lerpf(-0.24, -0.80, clampf((u - 1768.0) / 58.0, 0.0, 1.2))
	var yp := tiles(Color("b3a98c"), 0.24, 0.12, 0.06)      # gelbliches Betonpflaster
	var bn := func(u: float) -> float: return -8.5 if u < 1838.0 else lerpf(-8.5, -6.9, clampf((u - 1838.0) / 26.0, 0.0, 1.0))      # Rueckkante Mittelbahnsteig
	floor_(b, yp, st.a - 0.8, st.b + 0.8, func(_u: float) -> Array: return [2.57, 5.0])
	floor_(b, yp, st.a - 0.8, st.b + 0.4, func(u: float) -> Array: return [bn.call(u) + 0.25, gap - 2.57])
	# Rampen vom Schildkrötenweg
	ramp(b, 1767.5, st.a - 0.8, 1.75, 4.4, 0.25, Y0)
	ramp(b, 1767.5, st.a - 0.8, -7.9, gap - 1.75, 0.0, Y0)
	rail2(b, [[1779.0, -8.4, 0.5], [st.a, -8.4, Y0], [1805.9, -8.4, Y0]])
	rail2(b, [[1809.1, -8.4, Y0], [1820.0, -8.4, Y0]])
	rail2(b, [[st.a - 0.6, 4.95, Y0], [1796.0, 4.95, Y0]])
	# Wartehallen
	hall(b, 1797.5, 1809.5, 4.6, 1.95, "Giebel")
	hall(b, 1840.0, 1852.0, 4.6, 1.95, "Giebel")
	hall(b, 1797.0, 1809.0, -7.9, gap - 1.95, "Giebel")
	hall(b, 1832.0, 1845.0, -7.2, gap - 1.95, "Giebel")
	for c in [[1811.0, 4.3], [1853.4, 4.3], [1810.4, -7.4], [1846.3, -6.3]]: ticket(b, c[0], c[1]) if int(c[0]) % 2 else bx(b, h.m.orange, c[0] - 0.4, c[0] + 0.4, c[1] - 0.25, c[1] + 0.25, Y0, Y0 + 1.9)
	for c in [[1813.0, 4.5], [1848.0, -6.2]]: sos(b, c[0], c[1])
	for c in [[1814.4, 4.5], [1838.5, 4.5], [1812.0, -7.8], [1847.0, -6.3]]: bx(b, h.m.bin, c[0], c[0] + 0.42, c[1] - 0.2, c[1] + 0.2, 1.3, 2.0)
	# Mauer und Maschendraht hinter dem Suedbahnsteig
	bx(b, w._std(Color("cfcabb"), 0.9), 1822.0, 1868.0, 5.5, 5.65, -0.4, 2.1)
	for i in 24: ln(b, h.m.post, [1821.0 + i * 2.0, 5.45, 0.2], [1821.0 + i * 2.0, 5.45, 3.2], 0.03)
	for i in 9: ln(b, h.m.post, [1821.0, 5.45, 2.15 + i * 0.13], [1867.0, 5.45, 2.15 + i * 0.13], 0.007)
	for i in 14: bush(b, rg.randf_range(1780.0, 1820.0), rg.randf_range(5.8, 7.4), 0.2, rg.randf_range(0.6, 1.2))
	bx(b, h.m.dark, 1817.0, 1818.3, 4.85, 4.95, 1.2, 3.1)      # Plakatvitrine
	bx(b, w._std(Color("2f6fb4"), 0.5, 0.1 + w.night * 0.5), 1817.1, 1818.2, 4.83, 4.86, 1.3, 3.0)
	# Leuchten: Mittelbahnsteig zweifluegelig
	for u in [1792.0, 1814.0, 1829.0, 1850.0, 1860.0]: led(b, u, -6.4 if u < 1856.0 else -6.0, Y0, 3.9, [1.0, -1.0])
	for u in [1791.0, 1816.0, 1832.0, 1856.0]: led(b, u, 4.75, Y0, 3.9, [-1.0])
	# Zugzielanzeiger: Doppeltafel am Mast, Rahmen am Suedbahnsteig
	bx(b, h.m.dark, 1820.9, 1821.1, -6.7, -6.5, Y0, 4.3)
	display(b, 1821.0, -5.25, 3.55, 3.9, true, "U6  Gerlingen")
	display(b, 1821.0, -7.95, 3.55, 3.9, true, "U16  Fellbach")
	h.zza.pop_back()      # Gleis 3: gleichbleibende Anzeige
	for q in [2.6, 5.0]: bx(b, h.m.dark, 1824.95, 1825.05, q - 0.05, q + 0.05, Y0 if q > 3.0 else 3.6, 3.95)
	display(b, 1825.0, 3.8, 3.5, 3.85, true, "U6  Feuerbach Bf")
	bx(b, h.m.dark, 1824.95, 1825.05, 2.4, 5.05, 3.85, 3.95)
	# Doppeltes U-Schild an Gleis 2 und 3
	rd(b, h.m.post, [1856.0, -6.05, Y0], [1856.0, -6.05, 4.6], 0.06, 10)
	for e in [-1.0, 1.0]:
		var q: float = -6.05 + e * 0.52
		bx(b, h.m.blue, 1855.95, 1856.05, q - 0.44, q + 0.44, 3.75, 4.55)
		bx(b, h.m.board, 1855.95, 1856.05, q - 0.44, q + 0.44, 3.2, 3.74)
		bx(b, h.m.orange, 1855.94, 1856.06, q - 0.44, q + 0.44, 3.45, 3.56)
		for f in ["w", "o"]:
			var d := 0.065 if f == "o" else -0.065
			lab(1856.0 + d, q, 4.18, f, "U", 0.6, 0.6, Color.WHITE)
			lab(1856.0 + d, q, 3.65, f, "Giebel", 0.14, 0.7, Color(0.05, 0.05, 0.06))
			lab(1856.0 + d, q, 3.32, f, "U6  Gerlingen" if e > 0 else "U16  Fellbach", 0.13, 0.78, Color(0.05, 0.05, 0.06))
	for u in [1812.0, 1836.0]: plate_post(b, u, -7.1 if u < 1830.0 else -6.9)
	# oestliches Bahnsteigende mit Leiter
	rail2(b, [[st.b + 0.3, gap - 1.7, Y0], [st.b + 0.3, -6.3, Y0]])
	for k in 4: ln(b, h.m.post, [st.b + 0.95, gap - 1.9, 0.1 + k * 0.25], [st.b + 0.95, gap - 2.5, 0.1 + k * 0.25], 0.025)
	# Uhrensaeule, Ampeln, Kaesten am Gleis
	stele(b, 1776.0, -9.9, -0.2, "Giebel", Color("cc2f3a"))
	ampel(b, 1767.0, -8.9, -0.1, -1.0)
	ampel(b, 1756.0, 5.2, 0.3, 1.0)
	boxes(b, [1771.0, 1783.0], -2.0 + gap - 0.6)
	boxes(b, [1774.0], 2.4)
	boxes(b, [1835.0, 1868.0], -11.9)
	_bus(b, gy)
	_put(b, 560.0)
	if w.night > 0.2:
		for u in [1794.0, 1812.0, 1832.0, 1852.0]: lamp(u, 3.2, 3.9); lamp(u, -6.0, 3.9)
		lamp(1800.0, -13.0, 3.2)

func plate_post(b: MB, u: float, q: float) -> void:
	for k in [-1.2, 1.2]: rd(b, h.m.post, [u + k, q, Y0], [u + k, q, 3.3], 0.035, 8)
	bx(b, h.m.board, u - 1.25, u + 1.25, q - 0.03, q + 0.03, 2.75, 3.3)
	lab(u, q + 0.045, 3.02, "s", "Giebel", 0.34, 2.2, Color(0.05, 0.05, 0.06))
	lab(u, q - 0.045, 3.02, "n", "Giebel", 0.34, 2.2, Color(0.05, 0.05, 0.06))

## Bushaltestelle: Gehweg am Busstreifen, Mauer zum Bahnsteig, Treppe, Fahrradbuegel, H-Schild am Mast
func _bus(b: MB, gy: Callable) -> void:
	var kerb := w._std(Color("a9a69c"), 0.9)
	var asph := tiles(Color("8d8a83"), 1.4, 1.4, 0.03)
	var cob := tiles(Color("8f8c86"), 0.055, 0.055, 0.16)
	var gq := func(u: float, q: float) -> float: return gy.call(u) + 0.02 + (q + 15.4) * 0.052      # Gehweg steigt zum Bahnsteig
	for i in 29:
		var u := 1768.0 + i * 2.0; var v := u + 2.0
		var qo0 := -15.4 if u > 1772.0 else -13.6; var qo1 := -15.4 if v > 1772.0 else -13.6
		var qi := -8.55 if u > 1787.0 and u < 1819.0 else -9.0 if u > 1819.0 else -8.2
		if u > 1819.0: qi = -12.4
		var a: float = gq.call(u, qo0); var c: float = gq.call(v, qo1); var ai: float = gq.call(u, qi); var ci: float = gq.call(v, qi)
		qd(b, asph, [u, qi, ai], [v, qi, ci], [v, qo1, c], [u, qo0, a], [u, -13, -9])
		qd(b, kerb, [u, qo0, a + 0.012], [v, qo1, c + 0.012], [v, qo1 - 0.18, c + 0.012], [u, qo0 - 0.18, a + 0.012], [u, -13, -9])
		qd(b, kerb, [u, qo0 - 0.18, a - 0.9], [v, qo1 - 0.18, c - 0.9], [v, qo1 - 0.18, c + 0.012], [u, qo0 - 0.18, a + 0.012], [u, -10, a])
		qd(b, cob, [u, -18.0, a - 0.17], [v, -18.0, c - 0.17], [v, -18.35, c - 0.17], [u, -18.35, a - 0.17], [u, -18, -9]) if u > 1778.0 and u < 1822.0 else null
	# Treppe
	for i in 9:
		var q := -8.55 - i * 0.34
		bx(b, conc, 1806.0, 1809.0, q - 0.34, q, -1.6, lerpf(Y0, gq.call(1807.5, -11.6), (i + 1) / 9.0))
	for u in [1806.1, 1808.9]: rail2(b, [[u, -8.5, Y0], [u, -11.6, gq.call(u, -11.6)]])
	# Fahrradbuegel an der Bahnsteigmauer und an der Ecke
	var racks := []
	for i in 9: racks.append([1810.2 + i * 1.05, -9.6])
	for i in 6: racks.append([1769.0 + i * 1.0, -12.2])
	for r in racks:
		var y: float = gq.call(r[0], r[1])
		for e in [-0.4, 0.4]: rd(b, h.m.post, [r[0], r[1] + e, y], [r[0], r[1] + e, y + 0.75], 0.03, 6)
		ln(b, h.m.post, [r[0], r[1] - 0.4, y + 0.76], [r[0], r[1] + 0.4, y + 0.76], 0.03)
	for i in [1, 4, 10, 12]: _bike(b, racks[i][0] + 0.18, racks[i][1], gq.call(racks[i][0], racks[i][1]), [Color("2f6fb4"), Color("b03030"), Color("333333"), Color("3f8a4a")][i % 4])
	# Bushaltestellenschild am Fahrleitungsmast
	var m := 1799.0; var y: float = gq.call(m, -10.5)
	rd(b, h.m.post, [m, -9.7, y - 0.5], [m, -9.7, y + 7.2], 0.13, 12)
	bx(b, h.m.dark, m - 0.05, m + 0.05, -11.05, -9.9, y + 2.35, y + 4.25)
	bx(b, h.m.board, m - 0.06, m + 0.06, -11.0, -9.95, y + 2.4, y + 4.2)
	bx(b, h.m.orange, m - 0.065, m + 0.065, -11.0, -9.95, y + 2.98, y + 3.12)
	rd(b, w._std(Color("4f9a86"), 0.6), [m - 0.065, -10.475, y + 3.77], [m + 0.065, -10.475, y + 3.77], 0.36, 28, true)
	rd(b, h.m.yellow, [m - 0.07, -10.475, y + 3.77], [m + 0.07, -10.475, y + 3.77], 0.27, 28, true)
	for f in ["w", "o"]:
		var d := 0.08 if f == "o" else -0.08
		lab(m + d, -10.475, y + 3.77, f, "H", 0.42, 0.4, Color("4f9a86"))
		lab(m + d, -10.475, y + 3.24, f, "Giebel", 0.18, 0.8, Color(0.05, 0.05, 0.06))
		lab(m + d, -10.475, y + 3.05, f, "Tarifzone 1", 0.10, 0.8, Color.WHITE)
		lab(m + d, -10.475 + (0.4 if f == "w" else -0.4) * -1.0, y + 2.82, f, "90", 0.15, 0.22, Color(0.05, 0.05, 0.06))
		lab(m + d, -10.475 + (0.1 if f == "w" else -0.1), y + 2.82, f, "über Weilimdorf Löwen-Markt", 0.10, 0.7, Color(0.1, 0.1, 0.12), false)
	bx(b, steel, m + 0.4, m + 1.1, -11.9, -11.8, y + 0.5, y + 2.0)      # Fahrplanvitrine
	bx(b, h.m.board, m + 0.45, m + 1.05, -11.92, -11.78, y + 0.6, y + 1.75)
	bx(b, h.m.orange, m + 0.45, m + 1.05, -11.925, -11.775, y + 1.75, y + 1.92)
	# Wartende
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = w.person()
	mm.instance_count = 7
	for i in 7:
		var u: float = [1780.0, 1783.5, 1790.0, 1791.2, 1794.0, 1801.5, 1803.0][i]
		mm.set_instance_color(i, Color.from_hsv(rg.randf(), 0.45, rg.randf_range(0.25, 0.7)))
		var qp := -11.0 - rg.randf_range(0.0, 2.6)
		var tr := p.xf(u, qp, gq.call(u, qp))
		mm.set_instance_transform(i, Transform3D(tr.basis.rotated(Vector3.UP, rg.randf_range(1.0, 2.2)).orthonormalized().scaled(Vector3.ONE * rg.randf_range(0.92, 1.05)), tr.origin - o))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = o
	mi.visibility_range_end = 300.0
	w.add_child(mi)

func _bike(b: MB, u: float, q: float, y: float, c: Color) -> void:
	var m := w._std(c, 0.5)
	for e in [-0.52, 0.52]:
		for i in 14: ln(b, h.m.black, [u, q + e + cos(TAU * i / 14) * 0.33, y + 0.34 + sin(TAU * i / 14) * 0.33], [u, q + e + cos(TAU * (i + 1) / 14) * 0.33, y + 0.34 + sin(TAU * (i + 1) / 14) * 0.33], 0.018)
	for l in [[-0.52, 0.34, -0.2, 0.82], [-0.2, 0.82, 0.38, 0.86], [-0.2, 0.82, -0.02, 0.32], [-0.02, 0.32, 0.38, 0.8], [-0.52, 0.34, -0.02, 0.32], [0.52, 0.34, 0.36, 0.98]]: ln(b, m, [u, q + l[0], y + l[1]], [u, q + l[2], y + l[3]], 0.018)
	bx(b, h.m.black, u - 0.06, u + 0.06, q - 0.32, q - 0.1, y + 0.92, y + 0.98)
	ln(b, h.m.black, [u - 0.25, q + 0.36, y + 1.0], [u + 0.25, q + 0.36, y + 1.0], 0.016)

func zones() -> Array:
	return [[1787.6, 1866.4, 1.95, 4.5, Y0, Y0], [1787.6, 1840.0, -8.1, gap - 1.9, Y0, Y0], [1840.0, 1866.4, -6.7, gap - 1.9, Y0, Y0], [1767.8, 1787.8, 2.0, 4.2, 0.25, Y0], [1767.8, 1787.8, -7.7, gap - 2.0, 0.0, Y0],
		[1763.5, 1768.2, -15.0, 4.2, 0.05, 0.05], [1767.5, 1825.0, -15.0, -10.3, 0.0, -0.6]]
