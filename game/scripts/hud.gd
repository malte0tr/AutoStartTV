class_name Hud extends Control
## Instrumente, Streckenband und Hinweise - komplett gezeichnet.

var sim: Sim
var auto := false
var show_help := true
var msg := ""
var msg_t := 0.0
var pts := []
var subtitle := ""
var paused := false
var f: Font
var fb: Font
const Y := Color("f5b800")
const PANEL := Color(0.07, 0.08, 0.10, 0.82)
const DIM := Color(0.68, 0.71, 0.75)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	f = SystemFont.new()
	f.font_names = PackedStringArray(["Noto Sans", "Cantarell", "Adwaita Sans", "DejaVu Sans", "Liberation Sans", "sans-serif"])
	fb = f.duplicate()
	fb.font_weight = 700

func say(t: String) -> void:
	msg = t
	msg_t = 4.0

func _process(dt: float) -> void:
	msg_t -= dt
	for p in pts: p[1] -= dt
	pts = pts.filter(func(p: Array) -> bool: return p[1] > 0.0)
	queue_redraw()

func _t(p: Vector2, s: String, size: int, c := Color.WHITE, bold := false, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(fb if bold else f, p, s, al, w, size, c)

func _panel(r: Rect2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL
	sb.set_corner_radius_all(8)
	draw_style_box(sb, r)

static func clock(t: float) -> String:
	var i := int(t)
	return "%02d:%02d:%02d" % [i / 3600 % 24, i / 60 % 60, i % 60]

func _draw() -> void:
	if sim == null: return
	var sz := size
	var st: Dictionary = sim.stations[sim.idx]
	# --- Oben: Linie, naechster Halt, Fahrplan
	_panel(Rect2(16, 16, 470, 118))
	draw_rect(Rect2(32, 32, 62, 40), Y)
	_t(Vector2(32, 62), "U6", 28, Color.BLACK, true, HORIZONTAL_ALIGNMENT_CENTER, 62)
	_t(Vector2(108, 47), "Haltestelle" if sim.at_station else "Nächster Halt", 15, DIM)
	_t(Vector2(108, 72), st.name, 24, Color.WHITE, true)
	var d: float = st.stop - sim.s
	if not sim.served and absf(d) < 9999: _t(Vector2(330, 47), ("%.1f m" % d) if d < 100.0 else ("%d m" % int(d)), 18, Y if d < 100 else Color.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT, 140)
	_t(Vector2(32, 98), "Uhrzeit  " + clock(sim.time), 17)
	var dep: bool = sim.served or sim.idx == 0
	_t(Vector2(32, 122), ("Abfahrt  " if dep else "Ankunft  ") + clock(st.dep if dep else st.arr), 17, DIM)
	var late: float = sim.time - (st.dep if dep else maxf(st.arr, sim.time) if d > 60.0 else st.arr)
	if late > 5.0: _t(Vector2(230, 122), "+%d:%02d" % [int(late) / 60, int(late) % 60], 17, Color("ff8a5c"), true)
	_t(Vector2(330, 122), "%d Punkte" % sim.score, 17, Y, true, HORIZONTAL_ALIGNMENT_RIGHT, 140)
	# --- Streckenband rechts
	var n := sim.stations.size()
	var rh := 21.0
	var rx := sz.x - 246.0
	_panel(Rect2(rx - 14, 16, 244, n * rh + 20))
	draw_line(Vector2(rx + 6, 36), Vector2(rx + 6, 36 + (n - 1) * rh), Y, 4.0)
	for i in n:
		var p := Vector2(rx + 6, 36 + i * rh)
		var done: bool = i < sim.idx or (i == sim.idx and sim.served)
		draw_circle(p, 6.0, Y)
		draw_circle(p, 3.8, Color(0.07, 0.08, 0.1) if done else Color.WHITE)
		_t(p + Vector2(16, 5), sim.stations[i].name, 14, Color.WHITE if i == sim.idx else DIM if not done else Color(0.45, 0.47, 0.5), i == sim.idx)
	var a0: float = sim.stations[maxi(sim.idx - 1, 0)].stop
	var fr := clampf((sim.s - a0) / maxf(st.stop - a0, 1.0), 0.0, 1.0)
	var ty := 36.0 + (maxi(sim.idx - 1, 0) + (fr if sim.idx > 0 else 0.0)) * rh
	draw_colored_polygon(PackedVector2Array([Vector2(rx - 9, ty - 6), Vector2(rx - 1, ty), Vector2(rx - 9, ty + 6)]), Color.WHITE)
	# --- Unten: Instrumente
	var c := Vector2(130, sz.y - 128)
	_panel(Rect2(16, sz.y - 244, 470, 228))
	draw_arc(c, 92, deg_to_rad(135), deg_to_rad(405), 48, Color(0.3, 0.32, 0.35), 5, true)
	var kmh := sim.v * 3.6
	var lim := sim.limit_now()
	for i in 17:
		var an := deg_to_rad(135.0 + i * 270.0 / 16.0)
		var u := Vector2(cos(an), sin(an))
		draw_line(c + u * 90, c + u * (76 if i % 2 == 0 else 83), Color.WHITE, 2.0, true)
		if i % 4 == 0: _t(c + u * 60 + Vector2(-15, 6), str(i * 5), 14, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, 30)
	draw_arc(c, 97, deg_to_rad(135.0 + lim / 80.0 * 270.0), deg_to_rad(405), 32, Color(0.85, 0.2, 0.15), 4, true)
	var na := deg_to_rad(135.0 + clampf(kmh, 0, 80) / 80.0 * 270.0)
	draw_line(c, c + Vector2(cos(na), sin(na)) * 78, Y, 4.0, true)
	draw_circle(c, 7, Y)
	_t(c + Vector2(-50, 58), str(int(round(kmh))), 34, Color("ff6a50") if kmh > lim + 3 else Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 100)
	_t(c + Vector2(-50, 78), "km/h", 13, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, 100)
	# Hebel
	var hx := 262.0
	var hy := sz.y - 226.0
	draw_rect(Rect2(hx, hy, 18, 180), Color(0.2, 0.21, 0.23))
	var m := hy + 90.0
	var h := sim.handle
	draw_rect(Rect2(hx, minf(m, m - h * 90), 18, absf(h) * 90), Color("4fbf6a") if h > 0 else Color("e8703a"))
	draw_rect(Rect2(hx - 6, m - h * 90 - 3, 30, 6), Color.WHITE)
	_t(Vector2(hx - 30, sz.y - 26), "GEFAHR" if sim.emergency else "Fahren %d %%" % int(h * 100) if h > 0.01 else "Bremsen %d %%" % int(-h * 100) if h < -0.01 else "Rollen", 14, Color("ff5040") if sim.emergency else Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 78)
	# Tempolimit, Signal, Tueren
	var x := 322.0
	var yy := sz.y - 214.0
	_t(Vector2(x, yy), "Zulässig", 13, DIM)
	_t(Vector2(x, yy + 26), "%d km/h" % int(lim), 22, Color.WHITE, true)
	for l in sim.limits:
		if l[0] > sim.s and l[0] - sim.s < 400.0 and l[1] != lim:
			_t(Vector2(x, yy + 47), "→ %d in %d m" % [int(l[1]), int(l[0] - sim.s)], 15, Y if l[1] < lim else DIM)
			break
	var g := sim.next_signal()
	if not g.is_empty() and g.s - sim.s < 400.0:
		_t(Vector2(x, yy + 76), "Signal in %d m" % maxi(0, int(g.s - sim.s)), 13, DIM)
		draw_rect(Rect2(x, yy + 82, 32, 32), Color.BLACK)
		if g.go: draw_rect(Rect2(x + 14, yy + 86, 4, 24), Color.WHITE)
		else: draw_rect(Rect2(x + 4, yy + 96, 24, 4), Color.WHITE)
		_t(Vector2(x + 42, yy + 105), "Fahrt" if g.go else "Halt", 17, Color("6fdc8c") if g.go else Color("ff6a50"), true)
	_t(Vector2(x, yy + 140), "Türen", 13, DIM)
	for k in [["l", 0.0, "Q"], ["r", 78.0, "E"]]:
		var op: bool = sim.door[k[0]] > 0.01
		draw_rect(Rect2(x + k[1], yy + 148, 70, 26), Color("c98a00") if op else Color("23482e"))
		_t(Vector2(x + k[1], yy + 166), ("links" if k[0] == "l" else "rechts"), 14, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 70)
	_t(Vector2(x, yy + 192), "Fahrgäste  %d" % sim.pax, 14, DIM)
	# --- Hinweise
	var hint := _hint(st, d)
	if hint != "": _banner(sz.y - 74, hint, Color(0.07, 0.08, 0.1, 0.82), Color.WHITE, 19)
	if subtitle != "": _banner(sz.y - 122, "♪  " + subtitle, Color(0.96, 0.72, 0.0, 0.92), Color.BLACK, 19)
	if msg_t > 0.0: _banner(170, msg, Color(0.6, 0.1, 0.07, 0.9), Color.WHITE, 22)
	var py := 158.0
	for p in pts.slice(-4):
		_t(Vector2(24, py), "%+d  %s" % [p[0][0], p[0][1]], 16, Color(0.5, 0.95, 0.6, minf(1, p[1])) if p[0][0] >= 0 else Color(1, 0.5, 0.42, minf(1, p[1])), true)
		py += 22
	if auto: _t(Vector2(sz.x / 2 - 150, 40), "AUTOPILOT  (F5)", 18, Y, true, HORIZONTAL_ALIGNMENT_CENTER, 300)
	if paused: _banner(sz.y / 2, "PAUSE  –  P: weiter    Esc: Hauptmenü", Color(0.05, 0.06, 0.08, 0.95), Color.WHITE, 28)
	if show_help: _help(sz)

func _banner(y: float, t: String, bg: Color, fg: Color, s: int) -> void:
	var w := fb.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 40
	var cx := size.x / 2 + (110.0 if y > size.y - 250 else 0.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(6)
	draw_style_box(sb, Rect2(cx - w / 2, y - s - 6, w, s + 20))
	_t(Vector2(cx - w / 2 + 20, y), t, s, fg, true)

func _hint(st: Dictionary, d: float) -> String:
	if sim.finished: return ""
	var key := "Q" if st.side == "l" else "E"
	if sim.emergency: return "Gefahrenbremsung: Hebel mit X auf Rollen, im Stillstand löst sie sich"
	if not sim.doors_closed():
		if sim.exchange > 0.0: return "Fahrgastwechsel läuft …"
		if sim.closing > 0.0: return "Türen schließen …"
		if sim.idx < sim.stations.size() - 1 and sim.time < st.dep - 5.0: return "Fahrgastwechsel beendet – Abfahrt in %d s" % int(st.dep - sim.time)
		return "Türen schließen: %s" % key
	if sim.v < 0.05 and sim.at_station and not sim.served: return "Türen freigeben: %s  (Bahnsteig %s)" % [key, "links" if key == "Q" else "rechts"]
	if sim.served and sim.at_station and sim.v < 0.05:
		var g := sim.next_signal()
		return "Abfahrbereit – mit W anfahren" if g.is_empty() or g.go or g.s - sim.s > 60 else "Auf Fahrtsignal warten"
	if not sim.served and d < 90.0 and d > 0.0 and sim.v > 0.0: return "Halteplatz H in %.0f m – mit S bremsen" % d
	return ""

func _help(sz: Vector2) -> void:
	var L := [["W / S", "Fahr-/Bremshebel vor / zurück"], ["X", "Hebel auf Rollen (0)"], ["Leertaste", "Gefahrenbremsung"], ["Q / E", "Türen links / rechts auf und zu"], ["K", "Glocke"], ["H", "Horn"],
		["N", "Ansage wiederholen"], ["M", "Durchsage „Verzögerung“"], ["L", "Scheinwerfer"], ["C", "Kamera wechseln"], ["Maus rechts / Rad", "Umsehen / Zoom"], ["F5", "Autopilot"], ["F2", "Anzeigen aus/ein"], ["F11", "Vollbild"], ["P / Esc", "Pause / Hauptmenü"], ["F1", "Diese Hilfe"]]
	var r := Rect2(sz.x / 2 - 240, 190, 480, L.size() * 27 + 62)
	_panel(r)
	_t(r.position + Vector2(24, 36), "Bedienung", 22, Y, true)
	for i in L.size():
		_t(r.position + Vector2(24, 68 + i * 27), L[i][0], 17, Color.WHITE, true)
		_t(r.position + Vector2(210, 68 + i * 27), L[i][1], 17, DIM)
