class_name DT8Car extends Node3D
## Ein Wagen des DT 8.4 (Duewag 1985/86), Kopf bei -Z. Zwei Wagen Heck an Heck = eine Einheit.
## Masse: 18,40 m x 2,65 m, Fussboden 1,00 m, zwei Doppeltueren je Seite.

const L := 18.4
const W := 1.325
const FL := 1.0
const H := 3.42
const HALF := L / 2.0
const DOORS := [-4.55, 4.35]       # Mitte der Tueren (z)
const DW := 0.68                   # halbe Tuerbreite
const BOGIES := [-5.9, 5.9]
static var mats := {}

var leaves := []                   # [Node, Seite(+1 rechts), Richtung]
var wheels := []
var dest: Array[Label3D] = []
var head: Array[SpotLight3D] = []
var lamps: Array[OmniLight3D] = []
var headmat: StandardMaterial3D
var tailmat: StandardMaterial3D
var lever: Node3D
var needle: Node3D
var cab_text: Label3D
var number := "3007"
var fancy := true

static func mat(n: String) -> StandardMaterial3D:
	if mats.is_empty():
		var d := {"yellow": [Color("f3b200"), 0.24, 0.0], "yellow2": [Color("c99200"), 0.4, 0.0], "line": [Color("7d3c98"), 0.4, 0.0], "tail": [Color("4a0c0a"), 0.2, 0.0], "black": [Color("17181a"), 0.3, 0.0], "roof": [Color("767a7e"), 0.8, 0.0], "skirt": [Color("3a3d40"), 0.8, 0.0], "white": [Color("d9d9d4"), 0.7, 0.0],
			"floor": [Color("6a6863"), 0.9, 0.0], "seat": [Color.WHITE, 0.95, 0.0], "seat2": [Color("b8bcc0"), 0.6, 0.0], "pole": [Color("8088cc"), 0.35, 0.0], "beige": [Color("d9cba4"), 0.7, 0.0], "valid": [Color("f2b600"), 0.4, 0.0], "lens": [Color("1a1420"), 0.12, 0.2], "orange": [Color("e0662a"), 0.6, 0.0], "ssb": [Color("f4f4f0"), 0.4, 0.0], "desk": [Color("2b2f33"), 0.75, 0.0], "desk2": [Color("4a5056"), 0.7, 0.0],
			"steel": [Color("6b7075"), 0.4, 0.7], "rubber": [Color("101112"), 0.9, 0.0], "red": [Color("b5160f"), 0.5, 0.0], "green": [Color("1f8a3a"), 0.5, 0.0]}
		for k in d:
			var m := StandardMaterial3D.new()
			m.albedo_color = d[k][0]
			m.roughness = d[k][1]
			m.metallic = d[k][2]
			mats[k] = m
		mats["seat"].albedo_texture = _fabric()
		mats["seat"].uv1_triplanar = true
		mats["seat"].uv1_scale = Vector3.ONE * 6.0
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(0.07, 0.09, 0.10, 0.50)
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.roughness = 0.03
		g.metallic = 0.55
		g.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats["glass"] = g
		var ws := g.duplicate()
		ws.albedo_color = Color(0.55, 0.65, 0.68, 0.07)
		ws.metallic = 0.0
		mats["screen"] = ws
		var l := StandardMaterial3D.new()
		l.albedo_color = Color(1, 0.97, 0.9)
		l.emission_enabled = true
		l.emission = Color(1, 0.95, 0.85)
		l.emission_energy_multiplier = 1.4
		mats["lamp"] = l
	return mats[n]

## Sitzbezug: blau mit schwarz-hellblauem Raster und gelben Punkten
static func _fabric() -> ImageTexture:
	var im := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var c := Color("1f4f9c") if (x / 2 + y / 2) % 2 == 0 else Color("16233f")
			if (x / 2) % 4 == 1 and (y / 2) % 4 == 1: c = Color("4f8fd8")
			if (x / 2 + 8) % 8 == 3 and (y / 2) % 8 == 3 or (x / 2) % 8 == 7 and (y / 2) % 8 == 7: c = Color("d8a040")
			im.set_pixel(x, y, c)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _init(p_number := "3007", p_fancy := true) -> void:
	number = p_number
	fancy = p_fancy

func _ready() -> void:
	headmat = mat("lamp").duplicate()
	tailmat = mat("tail").duplicate()
	tailmat.emission_enabled = true
	tailmat.emission = Color(1, 0.05, 0.02)
	add_child(_shared("body", _body))
	_leaves()
	add_child(_shared("front", _front))
	_lights()
	_bogies()
	if fancy: _interior()
	_labels()

static var _meshes := {}       # einmal gebaute Netze, von allen Wagen genutzt

static func _shared(key: String, build: Callable) -> MeshInstance3D:
	if not _meshes.has(key):
		var b := MB.new()
		build.call(b)
		_meshes[key] = b.mesh()
	var n := MeshInstance3D.new()
	n.mesh = _meshes[key]
	return n

# ---------------------------------------------------------------- Kasten
func _body(b: MB) -> void:
	var y := mat("yellow"); var k := mat("black"); var gl := mat("glass")
	var wall := [[-HALF + 1.3, -7.55], [-7.55, -6.75], [-6.75, DOORS[0] - DW], [DOORS[0] + DW, -2.0], [-2.0, -0.1], [-0.1, 1.8], [1.8, DOORS[1] - DW], [DOORS[1] + DW, 6.95], [6.95, HALF - 0.12]]
	for sx in [-1.0, 1.0]:
		var ctr := Vector3(0, 2, 0)
		var x: float = W * sx
		var q := func(m: Material, z0: float, z1: float, y0: float, y1: float, xo := 0.0) -> void:
			b.quad(m, Vector3(x + xo * sx, y0, z0), Vector3(x + xo * sx, y0, z1), Vector3(x + xo * sx, y1, z1), Vector3(x + xo * sx, y1, z0), Vector3(0, (y0 + y1) / 2, (z0 + z1) / 2))
		for w in wall:
			var z0: float = w[0]; var z1: float = w[1]
			q.call(y, z0, z1, 0.62, 1.72)
			q.call(y, z0, z1, 2.95, H - 0.12)
			var solid: bool = absf(z0 + 7.55) < 0.01
			if solid: q.call(y, z0, z1, 1.72, 2.95)
			else:
				var a0 := z0 + 0.045; var a1 := z1 - 0.045
				q.call(y, z0, a0, 1.72, 2.95)
				q.call(y, a1, z1, 1.72, 2.95)
				q.call(k, a0, a0 + 0.05, 1.72, 2.95)
				q.call(k, a1 - 0.05, a1, 1.72, 2.95)
				q.call(k, a0 + 0.05, a1 - 0.05, 1.72, 1.78)
				q.call(k, a0 + 0.05, a1 - 0.05, 2.89, 2.95)
				q.call(gl, a0 + 0.05, a1 - 0.05, 1.78, 2.89, -0.02)
				for cn in [[a0, 1.72, 1.0, 1.0], [a1, 1.72, -1.0, 1.0], [a0, 2.95, 1.0, -1.0], [a1, 2.95, -1.0, -1.0]]:
					for r in [[k, 0.05, 0.13, 0.001], [y, 0.0, 0.10, 0.003]]:      # abgerundete Ecken: erst schwarz, dann gelb
						var o := Vector3(x + r[3] * sx, cn[1] + cn[3] * r[1], cn[0] + cn[2] * r[1])
						var e1 := o + Vector3(0, 0, cn[2] * r[2]); var e2 := o + Vector3(0, cn[3] * r[2], 0)
						var em: Vector3 = o + Vector3(0, cn[3], cn[2]) * r[2] * 0.3
						b.quad(r[0], o, e1, em, em, Vector3(0, cn[1], cn[0]))
						b.quad(r[0], o, em, e2, e2, Vector3(0, cn[1], cn[0]))
				if z1 - z0 > 1.5: b.box(k, Vector3(minf(x, x - 0.03 * sx), 1.78, (z0 + z1) / 2 - 0.02), Vector3(maxf(x, x - 0.03 * sx), 2.89, (z0 + z1) / 2 + 0.02))
			# Innenverkleidung
			b.quad(mat("beige"), Vector3(x - 0.06 * sx, FL, z0), Vector3(x - 0.06 * sx, FL, z1), Vector3(x - 0.06 * sx, 1.76, z1), Vector3(x - 0.06 * sx, 1.76, z0), Vector3(x * 2, 1.4, z0))
			b.quad(mat("beige"), Vector3(x - 0.06 * sx, 2.9, z0), Vector3(x - 0.06 * sx, 2.9, z1), Vector3(x - 0.06 * sx, 3.2, z1), Vector3(x - 0.06 * sx, 3.2, z0), Vector3(x * 2, 3.0, z0))
		for dz in DOORS:       # Tuerportal
			q.call(y, dz - DW, dz + DW, 3.02, H - 0.12)
			q.call(k, dz - DW, dz + DW, 0.62, FL - 0.02)
			for e in [-1.0, 1.0]:
				b.quad(k, Vector3(x, FL, dz + e * DW), Vector3(x - 0.09 * sx, FL, dz + e * DW), Vector3(x - 0.09 * sx, 3.02, dz + e * DW), Vector3(x, 3.02, dz + e * DW), Vector3(x, 2, dz + e * 3))
		for w in wall:      # Fugen und Zierleiste
			b.box(mat("yellow2"), Vector3(minf(x, x + 0.004 * sx), 0.62, w[0] - 0.006), Vector3(maxf(x, x + 0.004 * sx), 1.72, w[0] + 0.006))
		for dz in DOORS:
			b.box(mat("steel"), Vector3(minf(x - 0.1 * sx, x + 0.03 * sx), FL - 0.05, dz - DW), Vector3(maxf(x - 0.1 * sx, x + 0.03 * sx), FL - 0.015, dz + DW))
			b.box(mat("black"), Vector3(minf(x, x + 0.018 * sx), 1.18, dz + DW + 0.1), Vector3(maxf(x, x + 0.018 * sx), 1.3, dz + DW + 0.2))      # Tueroeffner
		b.bar(mat("skirt"), Vector3(x * 0.96, H + 0.01, -HALF + 1.5), Vector3(x * 0.96, H + 0.01, HALF - 0.2), 0.02)
		# Schuerze, Dachkante
		b.quad(y, Vector3(x * 0.985, 0.30, -HALF + 1.3), Vector3(x * 0.985, 0.30, -7.6), Vector3(x, 0.62, -7.6), Vector3(x, 0.62, -HALF + 1.3), ctr)
		b.quad(y, Vector3(x * 0.985, 0.30, -4.1), Vector3(x * 0.985, 0.30, 4.1), Vector3(x, 0.62, 4.1), Vector3(x, 0.62, -4.1), ctr)
		b.quad(y, Vector3(x * 0.985, 0.30, 7.6), Vector3(x * 0.985, 0.30, HALF - 0.12), Vector3(x, 0.62, HALF - 0.12), Vector3(x, 0.62, 7.6), ctr)
		b.quad(mat("roof"), Vector3(x, H - 0.12, -HALF + 1.3), Vector3(x, H - 0.12, HALF - 0.12), Vector3(x * 0.72, H + 0.14, HALF - 0.12), Vector3(x * 0.72, H + 0.14, -HALF + 1.5), Vector3(0, 2, 0))
	var c := Vector3(0, 2, 0)
	b.quad(mat("roof"), Vector3(-W * 0.72, H + 0.14, -HALF + 1.5), Vector3(W * 0.72, H + 0.14, -HALF + 1.5), Vector3(W * 0.72, H + 0.14, HALF - 0.12), Vector3(-W * 0.72, H + 0.14, HALF - 0.12), c)
	# Heck (Kurzkupplung): Wand mit Fenster
	var zr := HALF - 0.12
	b.quad(mat("yellow"), Vector3(-W, 0.62, zr), Vector3(W, 0.62, zr), Vector3(W, 1.8, zr), Vector3(-W, 1.8, zr), c)
	b.quad(mat("yellow"), Vector3(-W, 2.87, zr), Vector3(W, 2.87, zr), Vector3(W * 0.9, H + 0.05, zr), Vector3(-W * 0.9, H + 0.05, zr), c)
	for sx in [-1.0, 1.0]: b.quad(mat("yellow"), Vector3(sx * W, 1.8, zr), Vector3(sx * 0.6, 1.8, zr), Vector3(sx * 0.6, 2.87, zr), Vector3(sx * W, 2.87, zr), c)
	b.quad(mat("glass"), Vector3(-0.6, 1.8, zr), Vector3(0.6, 1.8, zr), Vector3(0.6, 2.87, zr), Vector3(-0.6, 2.87, zr), c)
	# Unterboden, Kupplung
	b.box(mat("skirt"), Vector3(-1.25, 0.72, -HALF + 0.7), Vector3(1.25, FL - 0.03, HALF - 0.12))
	b.box(mat("skirt"), Vector3(-1.0, 0.32, -3.6), Vector3(1.0, 0.72, 3.4))
	b.box(mat("steel"), Vector3(-0.12, 0.62, HALF - 0.3), Vector3(0.12, 0.82, HALF + 0.42))
	# Dachgeraete + Stromabnehmer
	b.box(mat("desk"), Vector3(-0.75, H + 0.14, 3.0), Vector3(0.75, H + 0.42, 6.2))
	b.box(mat("desk"), Vector3(-0.7, H + 0.14, -1.0), Vector3(0.7, H + 0.36, 1.4))
	for z in 9: b.box(mat("skirt"), Vector3(-0.76, H + 0.2, 3.15 + z * 0.34), Vector3(0.76, H + 0.36, 3.30 + z * 0.34))
	for z in [-7.0, 7.4]: b.box(mat("desk"), Vector3(-0.45, H + 0.14, z - 0.35), Vector3(0.45, H + 0.3, z + 0.35))
	var pz := -4.6; var py := H + 0.16
	for sx in [-0.45, 0.45]:
		b.bar(mat("steel"), Vector3(sx, py, pz - 0.7), Vector3(sx, py, pz + 0.7), 0.03)
		b.bar(mat("steel"), Vector3(sx, py + 0.05, pz + 0.6), Vector3(sx * 0.7, py + 0.72, pz - 0.75), 0.025)
		b.bar(mat("steel"), Vector3(sx * 0.7, py + 0.72, pz - 0.75), Vector3(sx * 0.9, 4.96, pz + 0.05), 0.018)
	b.bar(mat("black"), Vector3(-0.8, 4.97, pz), Vector3(0.8, 4.97, pz), 0.02)
	b.bar(mat("black"), Vector3(-0.8, 4.97, pz + 0.25), Vector3(0.8, 4.97, pz + 0.25), 0.02)
	b.bar(mat("steel"), Vector3(-0.31, py + 0.72, pz - 0.75), Vector3(0.31, py + 0.72, pz - 0.75), 0.03)

## Tuerblaetter: je Seite und Richtung ein Netz
func _leaves() -> void:
	for sx: float in [-1.0, 1.0]:
		for dz: float in DOORS:
			for e: float in [-1.0, 1.0]:
				var n := _shared("leaf%d%d" % [int(sx), int(e)], _leaf.bind(sx, e))
				n.position = Vector3((W - 0.01) * sx, 0, dz)
				add_child(n)
				leaves.append([n, sx, e, dz])

func _leaf(d: MB, sx: float, e: float) -> void:
	var zi := 0.015; var zo := DW
	var f := func(m: Material, a0: float, a1: float, y0: float, y1: float) -> void:
		for off in [0.0, -0.045]: d.quad(m, Vector3(off * sx, y0, a0 * e), Vector3(off * sx, y0, a1 * e), Vector3(off * sx, y1, a1 * e), Vector3(off * sx, y1, a0 * e), Vector3((off * 2 + 0.045 if off < 0 else -1.0) * sx, (y0 + y1) / 2, 0.3 * e))
	f.call(mat("rubber"), 0.0, zi + 0.02, FL - 0.02, 3.02)
	var zm := (zi + 0.02 + zo) / 2.0; var ym := 2.12
	var hw := (zo - zi - 0.02) / 2.0; var y0 := FL - 0.02; var y1 := 3.02
	var oval := func(t: float, r: float) -> Vector2:      # hohes Oval 0,40 x 1,50 m
		return Vector2(zm + cos(t) * 0.20 * r, ym + signf(sin(t)) * pow(absf(sin(t)), 0.8) * (0.75 + 0.20 * (r - 1.0)))
	var edge := func(t: float) -> Vector2:
		var cs := cos(t); var sn := sin(t)
		var k1 := hw / maxf(absf(cs), 0.0001); var k2 := (y1 - ym if sn > 0 else ym - y0) / maxf(absf(sn), 0.0001)
		return Vector2(zm + cs * minf(k1, k2), ym + sn * minf(k1, k2))
	var ts := []
	for i in 28: ts.append(TAU * i / 28.0)
	for cy in [y0, y1]:
		for cz in [-hw, hw]: ts.append(fposmod(atan2(cy - ym, cz), TAU))
	ts.sort()
	for off in [0.0, -0.045]:
		var P3 := func(v: Vector2, o := 0.0) -> Vector3: return Vector3((off + (o if off == 0.0 else -o)) * sx, v.y, v.x * e)
		var ins := Vector3((-1.0 if off == 0.0 else 1.0) * sx, ym, zm * e)
		for i in ts.size():
			var t0: float = ts[i]; var t1: float = ts[(i + 1) % ts.size()]
			if absf(t1 - t0) < 0.0005: continue
			d.quad(mat("yellow"), P3.call(edge.call(t0)), P3.call(edge.call(t1)), P3.call(oval.call(t1, 1.0)), P3.call(oval.call(t0, 1.0)), ins)
			d.quad(mat("black"), P3.call(oval.call(t0, 1.16), 0.003), P3.call(oval.call(t1, 1.16), 0.003), P3.call(oval.call(t1, 0.98), 0.003), P3.call(oval.call(t0, 0.98), 0.003), ins)
			if off == 0.0: d.quad(mat("glass"), Vector3(-0.02 * sx, ym, zm * e), P3.call(oval.call(t0, 1.0), -0.02), P3.call(oval.call(t1, 1.0), -0.02), Vector3(-0.02 * sx, ym, zm * e), ins)

func set_door(sx: float, t: float) -> void:
	for l in leaves:
		if l[1] == sx:
			var out := clampf(t * 5.0, 0.0, 1.0)
			var sl := smoothstep(0.12, 1.0, t)
			l[0].position = Vector3((W - 0.01 + out * 0.075) * sx, 0, l[3] + l[2] * sl * (DW - 0.03))

# ---------------------------------------------------------------- Kopf
## Stirnprofil: [Hoehe, Tiefe hinter Bug, halbe Breite]
const NOSE := [[0.30, 0.26, 0.98], [0.62, 0.05, 1.08], [1.05, 0.0, 1.12], [1.62, 0.06, 1.13], [2.88, 0.52, 1.10], [3.18, 0.66, 1.06], [3.46, 0.95, 0.95]]

func _front(b: MB) -> void:
	var c := Vector3(0, 2, -HALF + 3.0)
	var zb := -HALF + 1.3
	for i in NOSE.size() - 1:
		var p: Array = NOSE[i]; var q: Array = NOSE[i + 1]
		var z0: float = -HALF + p[1]; var z1: float = -HALF + q[1]
		var m: Material = [mat("yellow"), mat("yellow"), mat("yellow"), mat("screen"), mat("rubber"), mat("yellow")][i]
		if i == 3:
			# Frontscheibe mit schwarzem Rahmen
			var fr := 0.07
			var P := func(u: float, t: float) -> Vector3: return Vector3(u * lerpf(p[2], q[2], t), lerpf(p[0], q[0], t), lerpf(z0, z1, t))
			b.quad(m, P.call(-1 + fr, 0.05), P.call(1 - fr, 0.05), P.call(1 - fr, 0.96), P.call(-1 + fr, 0.96), c)
			for r in [[-1.0, -1.0 + fr, 0.0, 1.0], [1.0 - fr, 1.0, 0.0, 1.0], [-1.0, 1.0, 0.0, 0.05], [-1.0, 1.0, 0.96, 1.0]]:
				b.quad(mat("black"), P.call(r[0], r[2]), P.call(r[1], r[2]), P.call(r[1], r[3]), P.call(r[0], r[3]), c)
				b.quad(mat("black"), P.call(r[0], r[2]) + Vector3(0, 0, 0.03), P.call(r[1], r[2]) + Vector3(0, 0, 0.03), P.call(r[1], r[3]) + Vector3(0, 0, 0.03), P.call(r[0], r[3]) + Vector3(0, 0, 0.03), Vector3(0, 2, -30))
		else: b.quad(m, Vector3(-p[2], p[0], z0), Vector3(p[2], p[0], z0), Vector3(q[2], q[0], z1), Vector3(-q[2], q[0], z1), c)
		if i != 3 and i > 0:
			var o := Vector3(0, 0, 0.09)
			b.quad(mat("desk"), Vector3(-p[2], p[0], z0) + o, Vector3(p[2], p[0], z0) + o, Vector3(q[2], q[0], z1) + o, Vector3(-q[2], q[0], z1) + o, Vector3(0, 2, -30))
			for sx in [-1.0, 1.0]:
				b.quad(mat("desk"), Vector3(sx * (p[2] - 0.05), p[0], z0), Vector3(sx * (W - 0.05), p[0], zb), Vector3(sx * (W * (0.8 if i == 5 else 1.0) - 0.05), q[0], zb), Vector3(sx * (q[2] - 0.05), q[0], z1), Vector3(sx * 30, 2, -HALF))
		for sx in [-1.0, 1.0]:
			var y0: float = p[0]; var y1: float = q[0]
			var w0 := W * (0.985 if i == 0 else 1.0); var w1 := W * (0.80 if i == 5 else 1.0)
			var sm: Material = mat("glass") if i == 3 else mat("rubber") if i == 4 else mat("yellow")
			b.quad(sm, Vector3(sx * p[2], y0, z0), Vector3(sx * w0, y0, zb), Vector3(sx * w1, y1, zb), Vector3(sx * q[2], y1, z1), c)
	b.quad(mat("roof"), Vector3(-0.95, 3.46, -HALF + 0.95), Vector3(0.95, 3.46, -HALF + 0.95), Vector3(W * 0.8, H + 0.14, -HALF + 1.5), Vector3(-W * 0.8, H + 0.14, -HALF + 1.5), c)
	# Kupplung, Scheibenwischer, Spiegel
	b.box(mat("steel"), Vector3(-0.14, 0.42, -HALF - 0.28), Vector3(0.14, 0.68, -HALF + 0.6))
	b.box(mat("black"), Vector3(-0.2, 0.38, -HALF - 0.36), Vector3(0.2, 0.72, -HALF - 0.2))
	b.bar(mat("black"), Vector3(0.15, 1.66, -HALF + 0.03), Vector3(0.62, 2.30, -HALF + 0.26), 0.012)
	for sx in [-1.0, 1.0]:
		b.bar(mat("black"), Vector3(sx * 1.2, 2.75, -HALF + 0.85), Vector3(sx * 1.42, 2.72, -HALF + 0.62), 0.015)
		b.box(mat("black"), Vector3(sx * 1.42 - 0.03, 2.3, -HALF + 0.48), Vector3(sx * 1.42 + 0.03, 2.72, -HALF + 0.68))
	b.box(mat("rubber"), Vector3(-0.62, 0.28, -HALF - 0.004), Vector3(0.62, 0.72, -HALF + 0.3))      # Kupplungsnische
	b.box(mat("steel"), Vector3(-0.17, 0.44, -HALF - 0.32), Vector3(0.17, 0.66, -HALF + 0.1))
	b.bar(mat("black"), Vector3(-0.75, 1.66, -HALF + 0.03), Vector3(-0.2, 1.98, -HALF + 0.14), 0.012)
	for sx in [-1.0, 1.0]:       # dunkle ovale Leuchtengehaeuse
		for i in 18:
			var t0 := TAU * i / 18.0; var t1 := TAU * (i + 1) / 18.0
			var o := Vector3(sx * 0.84, 1.03, -HALF - 0.010)
			b.quad(mat("lens"), o, o + Vector3(cos(t0) * 0.19, sin(t0) * 0.115, 0), o + Vector3(cos(t1) * 0.19, sin(t1) * 0.115, 0), o, Vector3(0, 1, 0))
	b.box(mat("skirt"), Vector3(-0.9, 0.16, -HALF + 0.35), Vector3(0.9, 0.34, -HALF + 0.42))      # Bahnraeumer

## Leuchten: gemeinsames Netz, eigene Werkstoffe je Wagen
func _lamps(hl: MB) -> void:
	for sx in [-1.0, 1.0]:
		hl.cyl(headmat, Vector3(sx * 0.77, 1.03, -HALF + 0.1), Vector3(sx * 0.77, 1.03, -HALF - 0.02), 0.078, 18)
		hl.cyl(tailmat, Vector3(sx * 0.935, 1.03, -HALF + 0.1), Vector3(sx * 0.935, 1.03, -HALF - 0.018), 0.052)
		hl.cyl(tailmat, Vector3(sx * 0.86, 0.50, -HALF + 0.3), Vector3(sx * 0.86, 0.50, -HALF + 0.08), 0.045)

func _lights() -> void:
	headmat.set_meta("dyn", true)
	tailmat.set_meta("dyn", true)
	var n := _shared("lamps", _lamps)
	n.set_surface_override_material(0, headmat)
	n.set_surface_override_material(1, tailmat)
	add_child(n)
	for sx in [-0.78, 0.78]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(sx, 1.15, -HALF - 0.1)
		sp.rotation_degrees = Vector3(-3, 0, 0)
		sp.spot_range = 90.0
		sp.spot_angle = 24.0
		sp.light_energy = 0.0
		sp.light_color = Color(1, 0.95, 0.85)
		add_child(sp)
		head.append(sp)

func set_lights(front: bool, energy: float, rear: bool) -> void:
	headmat.emission_energy_multiplier = (1.0 + energy * 0.25) if front else 0.0
	headmat.albedo_color = Color(1, 0.97, 0.9) if front else Color(0.5, 0.5, 0.5)
	tailmat.emission_energy_multiplier = 1.6 if rear else 0.0
	for h in head:
		h.light_energy = energy if front else 0.0
		h.visible = front and energy > 0.05

func _labels() -> void:
	var mk := func(p: Vector3, r: float, size: int, col: Color, txt := "") -> Label3D:
		var l := Label3D.new()
		l.position = p
		l.rotation.y = r
		l.font_size = size
		l.pixel_size = 0.0022
		l.modulate = col
		l.outline_size = 0
		l.text = txt
		l.double_sided = false
		add_child(l)
		return l
	var am := Color(1, 0.72, 0.15)
	var f: Label3D = mk.call(Vector3(0, 3.035, -HALF + 0.565), PI, 92, am)
	f.rotation = Vector3(-0.43, PI, 0)
	f.position.y = 3.03
	dest.append(f)
	for sx in [-1.0, 1.0]: dest.append(mk.call(Vector3(sx * (W + 0.022), 3.13, 0.9), sx * PI / 2, 46, am))
	add_child(_shared("zielkasten", func(b: MB) -> void:
		for sx in [-1.0, 1.0]: b.box(mat("black"), Vector3(minf(sx * W, sx * (W + 0.018)), 3.03, 0.28), Vector3(maxf(sx * W, sx * (W + 0.018)), 3.23, 1.52))))
	var nr: Label3D = mk.call(Vector3(0.84, 1.36, -HALF + 0.028), PI, 56, Color(0.12, 0.12, 0.12), number)
	nr.pixel_size = 0.0018
	var lo: Label3D = mk.call(Vector3(0, 1.28, -HALF + 0.018), PI, 88, Color(0.97, 0.97, 0.95), "SSB")
	lo.font = UI.font(800)
	for sx in [-1.0, 1.0]: mk.call(Vector3(sx * (W + 0.006), 1.40, -7.15), sx * PI / 2, 50, Color(0.15, 0.15, 0.15), number)

func set_dest(t: String) -> void:
	dest[0].text = t
	dest[0].font_size = 92 if t.length() < 14 else 70
	for i in [1, 2]: dest[i].text = t

# ---------------------------------------------------------------- Fahrwerk
func _bogies() -> void:
	for bz: float in BOGIES:
		var n := _shared("bogie", _bogie)
		n.position.z = bz
		add_child(n)
		for wz: float in [-0.9, 0.9]:
			var wn := _shared("wheel", _wheel)
			wn.position = Vector3(0, 0.37, bz + wz)
			add_child(wn)
			wheels.append(wn)

func _bogie(b: MB) -> void:
	for sx in [-0.95, 0.95]: b.box(mat("skirt"), Vector3(sx - 0.08, 0.32, -1.3), Vector3(sx + 0.08, 0.6, 1.3))
	b.box(mat("skirt"), Vector3(-0.9, 0.35, -0.3), Vector3(0.9, 0.7, 0.3))
	for sx in [-0.72, 0.72]: b.box(mat("rubber"), Vector3(sx - 0.06, 0.08, -0.55), Vector3(sx + 0.06, 0.2, 0.55))   # Magnetschienenbremse

func _wheel(w: MB) -> void:
	for sx in [-1.0, 1.0]:
		w.cyl(mat("steel"), Vector3(sx * 0.65, 0, 0), Vector3(sx * 0.79, 0, 0), 0.37, 20)
		w.box(mat("skirt"), Vector3(sx * 0.72 - 0.075, -0.2, -0.04), Vector3(sx * 0.72 + 0.075, 0.2, 0.04))
	w.cyl(mat("skirt"), Vector3(-0.7, 0, 0), Vector3(0.7, 0, 0), 0.08, 8)

func roll(ds: float) -> void:
	for w in wheels: w.rotate_x(-ds / 0.37)

# ---------------------------------------------------------------- Innenraum + Fuehrerstand
func _fitting(b: MB) -> void:
	var zc := -7.15       # Fuehrerstandsrueckwand
	b.quad(mat("floor"), Vector3(-W + 0.05, FL, -HALF + 0.6), Vector3(W - 0.05, FL, -HALF + 0.6), Vector3(W - 0.05, FL, HALF - 0.15), Vector3(-W + 0.05, FL, HALF - 0.15), Vector3(0, 0, 0))
	b.quad(mat("white"), Vector3(-W + 0.05, 3.2, zc), Vector3(W - 0.05, 3.2, zc), Vector3(W - 0.05, 3.2, HALF - 0.15), Vector3(-W + 0.05, 3.2, HALF - 0.15), Vector3(0, 9, 0))
	b.quad(mat("desk2"), Vector3(-W + 0.05, 3.16, -HALF + 0.75), Vector3(W - 0.05, 3.16, -HALF + 0.75), Vector3(W - 0.05, 3.2, zc), Vector3(-W + 0.05, 3.2, zc), Vector3(0, 9, 0))
	for sx in [-1.0, 1.0]:
		b.box(mat("lamp"), Vector3(minf(sx * 0.66, sx * 0.86), 3.13, zc + 0.3), Vector3(maxf(sx * 0.66, sx * 0.86), 3.19, HALF - 0.4))
		b.quad(mat("beige"), Vector3(sx * 1.25, 2.93, zc), Vector3(sx * 1.25, 2.93, HALF - 0.15), Vector3(sx * 0.88, 3.19, HALF - 0.15), Vector3(sx * 0.88, 3.19, zc), Vector3(sx * 2, 4, 0))
		for i in 9:       # Netzplaene und Plakate in der Voute
			var z := zc + 0.9 + i * 1.72
			b.quad(mat("ssb" if i % 3 else "orange"), Vector3(sx * 1.19, 2.965, z), Vector3(sx * 1.19, 2.965, z + 0.95), Vector3(sx * 0.95, 3.133, z + 0.95), Vector3(sx * 0.95, 3.133, z), Vector3(sx * 2, 4, 0))
	b.box(mat("beige"), Vector3(-W + 0.05, FL, HALF - 0.17), Vector3(-0.62, 3.2, HALF - 0.14))      # Wagenuebergang
	b.box(mat("beige"), Vector3(0.62, FL, HALF - 0.17), Vector3(W - 0.05, 3.2, HALF - 0.14))
	b.box(mat("beige"), Vector3(-0.62, FL, HALF - 0.17), Vector3(0.62, 1.8, HALF - 0.14))
	b.box(mat("beige"), Vector3(-0.62, 2.87, HALF - 0.17), Vector3(0.62, 3.2, HALF - 0.14))
	# Rueckwand
	b.box(mat("beige"), Vector3(-W + 0.05, FL, zc - 0.03), Vector3(-0.35, 3.2, zc + 0.03))
	b.box(mat("beige"), Vector3(0.35, FL, zc - 0.03), Vector3(W - 0.05, 1.7, zc + 0.03))
	b.box(mat("beige"), Vector3(0.35, 2.8, zc - 0.03), Vector3(W - 0.05, 3.2, zc + 0.03))
	b.box(mat("beige"), Vector3(-0.35, FL, zc - 0.03), Vector3(0.35, 3.2, zc + 0.03))
	# Sitze 2+2, Vis-a-vis; Haltestangen
	for z0 in [-6.4, -2.9, -1.1, 0.7, 6.0, 7.8]:
		for sx in [-1.0, 1.0]:
			for e in [0.0, 1.0]:
				var zz: float = z0 + e * 1.25 - 0.2
				if zz > HALF - 0.6 or absf(zz - DOORS[0]) < 0.95 or absf(zz - DOORS[1]) < 0.95: continue
				var x0: float = 0.32 * sx; var x1: float = 1.24 * sx
				b.box(mat("seat"), Vector3(minf(x0, x1), 1.38, zz - 0.21), Vector3(maxf(x0, x1), 1.46, zz + 0.21))
				b.box(mat("skirt"), Vector3(minf(x0 + 0.2 * sx, x1), 1.0, zz - 0.12), Vector3(maxf(x0 + 0.2 * sx, x1), 1.36, zz + 0.12))
				b.box(mat("beige"), Vector3(minf(x0, x1), 1.35, zz - 0.22), Vector3(maxf(x0, x1), 1.39, zz + 0.22))
				var bz: float = zz + (0.22 if e > 0.5 else -0.27)
				b.box(mat("seat"), Vector3(minf(x0, x1), 1.42, bz), Vector3(maxf(x0, x1), 1.98, bz + 0.05))
				var bo: float = bz + (0.052 if e > 0.5 else -0.022)       # Sitzschale und Griffbuegel
				b.box(mat("beige"), Vector3(minf(x0 - 0.02 * sx, x1), 1.38, bo), Vector3(maxf(x0 - 0.02 * sx, x1), 2.0, bo + 0.02))
				var gx: float = 0.36 * sx; var gz := bz + 0.025
				b.bar(mat("pole"), Vector3(gx, 1.98, gz), Vector3(gx, 2.26, gz), 0.02)
				b.bar(mat("pole"), Vector3(gx + 0.13 * sx, 1.98, gz), Vector3(gx + 0.13 * sx, 2.26, gz), 0.02)
				b.bar(mat("pole"), Vector3(gx - 0.02 * sx, 2.27, gz), Vector3(gx + 0.15 * sx, 2.27, gz), 0.022)
	for dz in DOORS:       # Trennwaende, Haltestangen, Entwerter
		for sx in [-1.0, 1.0]:
			for e in [-0.80, 0.80]:
				b.box(mat("beige"), Vector3(minf(sx * 0.62, sx * 1.26), FL, dz + e - 0.02), Vector3(maxf(sx * 0.62, sx * 1.26), 1.82, dz + e + 0.02))
				b.quad(mat("screen"), Vector3(sx * 0.62, 1.82, dz + e), Vector3(sx * 1.26, 1.82, dz + e), Vector3(sx * 1.26, 2.9, dz + e), Vector3(sx * 0.62, 2.9, dz + e), Vector3(0, 2, dz + e * 3))
				b.cyl(mat("pole"), Vector3(sx * 0.60, FL, dz + e), Vector3(sx * 0.60, 3.2, dz + e), 0.02, 8, false)
				b.box(mat("rubber"), Vector3(sx * 0.60 - 0.035, 2.05, dz + e - 0.035), Vector3(sx * 0.60 + 0.035, 2.2, dz + e + 0.035))
		b.box(mat("valid"), Vector3(0.52, 1.95, dz + 0.68), Vector3(0.68, 2.32, dz + 0.78))
		b.box(mat("black"), Vector3(0.55, 2.2, dz + 0.67), Vector3(0.65, 2.22, dz + 0.681))
		b.box(mat("red"), Vector3(0.55, 2.12, dz + 0.67), Vector3(0.65, 2.135, dz + 0.681))
	for z in [-3.2, 0.0, 3.0, 6.9]:
		for sx in [-0.34, 0.34]: b.cyl(mat("pole"), Vector3(sx, 1.4, z), Vector3(sx, 3.2, z), 0.018, 8, false)
	# Fuehrerpult
	var zd := -HALF + 0.42
	b.quad(mat("desk"), Vector3(-1.05, 1.72, zd + 0.02), Vector3(1.05, 1.72, zd + 0.02), Vector3(1.12, 1.60, zd + 0.62), Vector3(-1.12, 1.60, zd + 0.62), Vector3(0, 0, 0))
	b.box(mat("desk"), Vector3(-1.12, 1.45, zd + 0.60), Vector3(1.12, 1.60, zd + 0.63))
	b.box(mat("desk"), Vector3(-1.1, FL, zd + 0.1), Vector3(1.1, 1.5, zd + 0.3))
	b.quad(mat("desk2"), Vector3(-0.55, 1.71, zd + 0.13), Vector3(0.55, 1.71, zd + 0.13), Vector3(0.55, 1.93, zd + 0.03), Vector3(-0.55, 1.93, zd + 0.03), Vector3(0, 0, -30))
	b.box(mat("desk"), Vector3(-0.57, 1.69, zd - 0.02), Vector3(0.57, 1.95, zd + 0.02))
	for i in 9:
		var m: Material = [mat("red"), mat("green"), mat("pole"), mat("seat2")][i % 4]
		b.cyl(m, Vector3(0.35 + (i % 3) * 0.09, 1.62, zd + 0.30 + (i / 3) * 0.09), Vector3(0.35 + (i % 3) * 0.09, 1.675 - (i / 3) * 0.018, zd + 0.30 + (i / 3) * 0.09), 0.018, 10)
	for sx in [-1.0, 1.0]:
		b.box(mat("desk"), Vector3(minf(sx * 0.98, sx * 1.24), FL, zd + 0.6), Vector3(maxf(sx * 0.98, sx * 1.24), 1.58, zd + 1.25))
		b.box(mat("desk2"), Vector3(minf(sx * 1.0, sx * 1.22), 1.58, zd + 0.62), Vector3(maxf(sx * 1.0, sx * 1.22), 1.6, zd + 1.22))
		for i in 4: b.box(mat("seat2" if i % 2 else "line"), Vector3(sx * 1.11 - 0.05, 1.6, zd + 0.70 + i * 0.12), Vector3(sx * 1.11 + 0.05, 1.615, zd + 0.77 + i * 0.12))
	b.box(mat("rubber"), Vector3(0.80, 1.66, zd + 0.22), Vector3(0.88, 1.71, zd + 0.46))      # Funkhoerer
	b.box(mat("rubber"), Vector3(0.79, 1.70, zd + 0.20), Vector3(0.89, 1.75, zd + 0.27))
	b.box(mat("rubber"), Vector3(0.79, 1.68, zd + 0.42), Vector3(0.89, 1.73, zd + 0.49))
	b.box(mat("rubber"), Vector3(0.06, 1.725, zd + 0.065), Vector3(0.42, 1.735, zd + 0.13))
	b.box(mat("line"), Vector3(-0.57, 1.945, zd - 0.02), Vector3(0.57, 1.962, zd + 0.035))
	b.quad(mat("seat2"), Vector3(-0.44, 1.685, zd + 0.24), Vector3(-0.14, 1.685, zd + 0.24), Vector3(-0.14, 1.652, zd + 0.45), Vector3(-0.44, 1.652, zd + 0.45), Vector3(0, 0, 0))      # Fahrplanblatt
	b.box(mat("seat"), Vector3(-0.27, 1.45, zc + -0.75), Vector3(0.27, 1.53, zc - 0.28))
	b.box(mat("seat"), Vector3(-0.25, 1.5, zc - 0.3), Vector3(0.25, 2.15, zc - 0.2))

func _interior() -> void:
	add_child(_shared("innen", _fitting))
	var zd := -HALF + 0.42
	for z in [-4.5, 0.0, 4.5]:
		var o := OmniLight3D.new()
		o.position = Vector3(0, 2.75, z)
		o.omni_range = 5.5
		o.light_color = Color(1, 0.96, 0.88)
		o.light_energy = 0.8
		o.visible = false
		add_child(o)
		lamps.append(o)
	var cl := OmniLight3D.new()       # Pultbeleuchtung
	cl.position = Vector3(0.0, 2.35, -HALF + 1.05)
	cl.omni_range = 1.5
	cl.light_energy = 0.12
	cl.visible = false
	add_child(cl)
	lamps.append(cl)
	# Tacho
	var g := Node3D.new()
	g.position = Vector3(-0.27, 1.823, zd + 0.082)
	g.rotation.x = -0.427
	add_child(g)
	var face := MB.new()
	face.cyl(mat("rubber"), Vector3(0, 0, -0.01), Vector3(0, 0, 0.002), 0.097, 28)
	for i in 9:
		var an := deg_to_rad(225.0 - i * 30.0)
		var dirv := Vector3(cos(an), sin(an), 0)
		face.bar(mat("white"), dirv * 0.078 + Vector3(0, 0, 0.004), dirv * 0.092 + Vector3(0, 0, 0.004), 0.0015)
		var t := Label3D.new()
		t.text = str(i * 10)
		t.font_size = 32
		t.pixel_size = 0.0005
		t.outline_size = 0
		t.position = dirv * 0.063 + Vector3(0, 0, 0.004)
		g.add_child(t)
	g.add_child(face.node())
	needle = Node3D.new()
	var nb := MB.new()
	nb.bar(mat("red"), Vector3(-0.015, 0, 0.007), Vector3(0.075, 0, 0.007), 0.0022)
	needle.add_child(nb.node())
	g.add_child(needle)
	cab_text = Label3D.new()
	cab_text.position = Vector3(0.23, 1.822, zd + 0.088)
	cab_text.rotation.x = -0.427
	cab_text.font_size = 40
	cab_text.pixel_size = 0.00058
	cab_text.outline_size = 0
	cab_text.modulate = Color(0.5, 1, 0.6)
	cab_text.shaded = false
	add_child(cab_text)
	# Fahr-/Bremshebel
	lever = Node3D.new()
	lever.position = Vector3(-0.72, 1.62, zd + 0.38)
	var lb := MB.new()
	lb.bar(mat("steel"), Vector3.ZERO, Vector3(0, 0.17, 0), 0.012)
	lb.bar(mat("rubber"), Vector3(-0.055, 0.18, 0), Vector3(0.055, 0.18, 0), 0.022)
	lever.add_child(lb.node())
	add_child(lever)

func set_inner(on: bool) -> void:
	for l in lamps: l.visible = on

func set_cab(kmh: float, h: float, txt: String) -> void:
	if needle == null: return
	needle.rotation.z = deg_to_rad(225.0 - clampf(kmh, 0, 82) * 3.0)
	lever.rotation.x = -h * 0.6
	cab_text.text = txt
