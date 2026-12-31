class_name Giebel extends Bau
## Giebel: Kante und Tafeln an Gleis 3 (U16), Bussteig der Linie 90 an der Engelbergstraße.

func _init(halts: Stations, path: TrackPath) -> void:
	super(halts, path, 1806.0, -3.5)
	var b := MB.new()
	var gy := func(u: float) -> float: return lerpf(-0.42, -0.80, (u - 1786.0) / 40.0)
	var kerb := w._std(Color("d8d5cc"), 0.9)
	for i in 20:      # Bussteig, 40 m, 3,3 m breit
		var u := 1786.0 + i * 2.0; var v := u + 2.0
		var a: float = gy.call(u) + 0.2; var c: float = gy.call(v) + 0.2
		qd(b, pave, [u, -11.9, a], [v, -11.9, c], [v, -15.2, c], [u, -15.2, a], [u, -13, -9])
		qd(b, kerb, [u, -15.0, a + 0.01], [v, -15.0, c + 0.01], [v, -15.25, c + 0.01], [u, -15.25, a + 0.01], [u, -13, -9])
		for q in [-11.9, -15.25]: qd(b, kerb, [u, q, a - 1.6], [v, q, c - 1.6], [v, q, c + 0.01], [u, q, a + 0.01], [u, -13.5, a])
	for u in [1786.0, 1826.0]: qd(b, kerb, [u, -11.9, -2.5], [u, -15.25, -2.5], [u, -15.25, gy.call(u) + 0.2], [u, -11.9, gy.call(u) + 0.2], [1806, -13, -1])
	# Treppe vom Bahnsteig hinunter
	for i in 9:
		var q := -8.55 - i * 0.36
		bx(b, pave, 1806.0, 1809.0, q - 0.36, q, -1.6, lerpf(Y0, gy.call(1807.5) + 0.2, (i + 1) / 9.0))
	for u in [1806.1, 1808.9]:
		ln(b, steel, [u, -8.5, Y0 + 0.95], [u, -11.8, gy.call(u) + 1.15], 0.03)
		for k in 3: ln(b, steel, [u, lerpf(-8.5, -11.8, k / 2.0), lerpf(Y0, gy.call(u) + 0.2, k / 2.0)], [u, lerpf(-8.5, -11.8, k / 2.0), lerpf(Y0, gy.call(u) + 0.2, k / 2.0) + 0.95], 0.03)
	# Wartehalle
	var yb: float = gy.call(1797.0) + 0.2
	bx(b, h.m.white, 1793.5, 1800.5, -14.0, -11.9, yb + 2.45, yb + 2.65)
	bx(b, lit, 1794.0, 1800.0, -13.1, -12.9, yb + 2.41, yb + 2.45)
	for u in [1793.8, 1797.0, 1800.2]: bx(b, h.m.dark, u - 0.04, u + 0.04, -12.05, -11.95, yb, yb + 2.45)
	qd(b, glass, [1793.8, -12.0, yb + 0.2], [1800.2, -12.0, yb + 0.2], [1800.2, -12.0, yb + 2.3], [1793.8, -12.0, yb + 2.3], [1797, -20, 1], true)
	for u in [1793.8, 1800.2]: qd(b, glass, [u, -12.0, yb + 0.2], [u, -13.3, yb + 0.2], [u, -13.3, yb + 2.3], [u, -12.0, yb + 2.3], [1797, -12.6, 1], true)
	bx(b, h.m.wood, 1794.6, 1797.6, -12.6, -12.15, yb + 0.42, yb + 0.48)
	for u in [1794.8, 1797.4]: bx(b, h.m.dark, u - 0.04, u + 0.04, -12.5, -12.2, yb, yb + 0.42)
	# Haltestellenmast: H-Schild, Linie 90
	var m := 1816.0
	var ym: float = gy.call(m) + 0.2
	rd(b, h.m.post, [m, -14.5, ym], [m, -14.5, ym + 3.1], 0.045, 10)
	rd(b, h.m.yellow, [m - 0.02, -14.05, ym + 2.8], [m + 0.02, -14.05, ym + 2.8], 0.27, 24, true)
	rd(b, w._std(Color("1f7a3c"), 0.6), [m - 0.026, -14.05, ym + 2.8], [m + 0.026, -14.05, ym + 2.8], 0.225, 24, true)
	rd(b, h.m.yellow, [m - 0.03, -14.05, ym + 2.8], [m + 0.03, -14.05, ym + 2.8], 0.195, 24, true)
	bx(b, h.m.board, m - 0.025, m + 0.025, -14.4, -13.7, ym + 1.75, ym + 2.42)
	bx(b, w._std(Color("c8102e"), 0.6), m - 0.03, m + 0.03, -14.32, -13.78, ym + 1.8, ym + 2.02)
	for f in ["w", "o"]:
		var e := 0.04 if f == "o" else -0.04
		lab(m + e, -14.05, ym + 2.8, f, "H", 0.3, 0.3, Color("1f7a3c"))
		lab(m + e, -14.05, ym + 2.23, f, "Giebel", 0.17, 0.62, Color(0.05, 0.05, 0.06))
		lab(m + e, -14.05, ym + 1.91, f, "90", 0.19, 0.5, Color.WHITE)
	# Gleis 3: Tafeln und Zielanzeiger, Gelaender an der Rueckkante
	rail(b, steel, [[1788.0, -8.5, Y0], [1805.9, -8.5, Y0]])
	rail(b, steel, [[1809.1, -8.5, Y0], [1819.0, -8.5, Y0]])
	for u in [1812.0, 1850.0]:
		bx(b, h.m.board, u - 0.03, u + 0.03, -7.3, -5.5, 3.0, 3.42)
		rd(b, h.m.post, [u, -6.4, Y0], [u, -6.4, 3.42], 0.04, 8)
		for f in ["w", "o"]: lab(u + (0.045 if f == "o" else -0.045), -6.4, 3.21, f, "Gleis 3   U16  Fellbach", 0.2, 1.65, Color(0.05, 0.05, 0.06))
	_put(b, 450.0)
	if w.night > 0.2: lamp(1798.0, -13.5, 2.6)

func zones() -> Array:
	return [[1787.6, 1866.4, 1.95, 4.5, Y0, Y0], [1787.6, 1820.0, -8.1, -5.4, Y0, Y0], [1820.0, 1842.0, -8.0, -5.4, Y0, Y0], [1842.0, 1866.4, -6.7, -5.4, Y0, Y0]]
