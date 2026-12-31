class_name HudTouch extends Hud
## Anzeigen und Bedienung der Fahrt auf Handy und Tablet: Hebel, Tasten, Instrumente, Pause und Kurzanleitung.

signal cmd(id: String)
signal lever(v: float)

const SHEET := [["announce", "Ansage", "speak"], ["stand_back", "Zurückbleiben", "speak"], ["delay", "Verzögerung", "speak"], ["light", "Licht", "light"], ["auto", "Autopilot", "auto"],
	["door_l", "Türen links", "doors"], ["door_r", "Türen rechts", "doors"], ["bare", "Anzeigen aus", "eye"], ["help", "Bedienung", "help"]]

var pad: Pad
var more := false
var bare := false               # Anzeigen ausgeblendet
var left := false               # Hebel links
var lit := true
var _note := ""
var _note_t := 0.0
var _acc := 1.0
var _key := []                  # Zustand, fuer den das Layout gilt
var _lv := Rect2()              # Hebel
var _in := Rect2()              # Instrumente
var _o := Vector2.ZERO          # linke obere Ecke des nutzbaren Bereichs
var _e := Vector2.ZERO          # rechte untere Ecke
var _h0 := 0.0
var _pause: Control
var _card: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	f = UI.font()
	fb = UI.font(700)
	theme = UI.theme()
	pad = Pad.new()
	add_child(pad)
	pad.add("lever", "lever", _on_lever)
	for e in [["doors", "Türen", "doors"], ["bell", "Glocke", "bell"], ["horn", "Horn", "horn"], ["emergency", "GEFAHR", ""], ["camera", "", "cam"], ["more", "", "more"], ["pause", "", "pause"]]:
		pad.add(e[0], "tap", _press.bind(e[0]), e[1], e[2])
	pad.item("doors").size = 18
	pad.item("emergency").size = 17
	pad.item("emergency").col = Color(0.72, 0.08, 0.06, 0.92)
	for e in SHEET: pad.add(e[0], "tap", _press.bind(e[0]), e[1], e[2]).col = Color(0.20, 0.17, 0.25)
	pad.tapped = func() -> bool:       # neben die Zusatztasten tippen schliesst sie
		if not more: return false
		more = false
		_key = []
		return true
	_pause = _panel_box("Pause", "", [["Weiter", func() -> void: cmd.emit("pause")], ["Bedienung", func() -> void: help_toggled.emit()], ["Hauptmenü", func() -> void: cmd.emit("menu")]])
	_card = _panel_box("So fährst du", "Hebel nach oben: fahren  ·  Mitte: rollen  ·  nach unten: bremsen. Kurz antippen verstellt ihn um eine Raste.\n\nAm Bahnsteig an der Tafel H halten, dann mit „Türen“ öffnen und nach dem Einsteigen schließen. Leuchtet die Taste gelb, ist sie an der Reihe. Bei grünem Signal abfahren.\n\nWischen auf freier Fläche: umsehen  ·  zwei Finger: Zoom  ·  doppelt tippen: Blick geradeaus.\n\nOben rechts: Kamera wechseln, weitere Tasten (Ansagen, Licht, Autopilot) und Pause.",
		[["Verstanden", func() -> void: help_toggled.emit()]])

func _panel_box(title: String, text: String, buttons: Array) -> Control:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.05, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	add_child(dim)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color(0.085, 0.07, 0.11, 0.97), 16, 26))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	UI.text(v, title, 26, UI.LIGHT, 700)
	if text != "":
		var l := UI.text(v, text, 17)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 640
	for b in buttons:
		var x := UI.button(v, b[0], b[1], 300, 60)
		x.focus_mode = Control.FOCUS_NONE
		x.add_theme_font_size_override("font_size", 20)
		if b == buttons[0]: UI.primary(x)
	return dim

## Kurzer Hinweis ohne Warncharakter
func note(t: String) -> void:
	_note = t
	_note_t = 2.2

func _press(id: String) -> void:
	match id:
		"more": more = not more
		"bare":
			bare = not bare
			more = false
		"help":
			more = false
			help_toggled.emit()
		_:
			if more and id not in ["door_l", "door_r", "light"]: more = false
			cmd.emit(id)
	_key = []

func _on_lever(what: String, _p: Vector2, d: Vector2) -> void:
	match what:
		"down": _h0 = sim.handle
		"drag":
			var v := clampf(_h0 - d.y / _half(), -1.0, 1.0)
			lever.emit(0.0 if absf(v) < 0.07 else v)
		"tap":       # antippen ueber / unter dem Griff: eine Raste
			var up := _p.y < _lv.get_center().y - sim.handle * _half()
			lever.emit(clampf(roundf(sim.handle * 10.0) / 10.0 + (0.1 if up else -0.1), -1.0, 1.0))

func _half() -> float: return _lv.size.y / 2.0 - 34.0

# ---------------------------------------------------------------- Anordnung
func _layout() -> void:
	var m := Touch.insets(self)
	_o = Vector2(m.x + 12.0, m.y + 10.0)
	_e = size - Vector2(m.z + 12.0, m.w + 12.0)
	var B := 64.0
	var R := func(id: String, x: float, y: float, w: float, h: float, show := true) -> void:
		var it := pad.item(id)
		it.r = Rect2(x, y, w, h)
		it.show = show
	R.call("pause", _e.x - B, _o.y, B, B)
	R.call("more", _e.x - B * 2 - 8, _o.y, B, B, not bare)
	R.call("camera", _e.x - B * 3 - 16, _o.y, B, B, not bare)
	var full := not bare
	var lx := _o.x if left else _e.x - 100.0           # Hebelspalte
	var bx := _e.x - 156.0 if left else _o.x           # Tuerspalte
	var ly := _o.y + (88.0 if left else B + 10.0)
	R.call("emergency", lx, ly, 100, 52, full or not auto)
	_lv = Rect2(lx, ly + 62.0, 100, _e.y - ly - 62.0)
	R.call("lever", lx, _lv.position.y, 100, _lv.size.y, full or not auto)
	R.call("doors", bx, _e.y - 88, 156, 88, full or not auto)
	R.call("bell", bx, _e.y - 170, 74, 74, full or not auto)
	R.call("horn", bx + 82, _e.y - 170, 74, 74, full or not auto)
	# Zusatztasten
	var w := 164.0; var h := 62.0
	var sx := _e.x - 100.0 - 16.0 - 2 * w - 8 if not left else _e.x - 2 * w - 8
	for i in SHEET.size(): R.call(SHEET[i][0], sx + (i % 2) * (w + 8), _o.y + B + 12 + (i / 2) * (h + 8), w, h, more)
	pad.sheet = Rect2()
	if more:
		for q in SHEET: pad.sheet = pad.item(q[0]).r if not pad.sheet.has_area() else pad.sheet.merge(pad.item(q[0]).r)
		pad.sheet = pad.sheet.grow(10.0)
	elif bare: R.call("bare", _e.x - B * 2 - 8, _o.y, B, B)
	pad.item("bare").label = "" if bare else "Anzeigen aus"
	var a := _o.x + 156.0 + 14.0; var b := _e.x - 100.0 - 14.0
	if left: a = _o.x + 114.0; b = _e.x - 170.0
	var iw := minf(b - a, 520.0)
	_in = Rect2((a + b - iw) / 2.0, _e.y - 112.0, iw, 112.0)

func _process(dt: float) -> void:
	msg_t -= dt
	_note_t -= dt
	for p in pts: p[1] -= dt
	pts = pts.filter(func(p: Array) -> bool: return p[1] > 0.0)
	_pause.visible = paused and not show_help
	_card.visible = show_help
	pad.enabled = not paused and not show_help
	_acc += dt
	if sim == null or (_acc < 0.05 and pad.fingers.is_empty()): return
	_acc = 0.0
	var k := [size, more, bare, left, auto, Touch.insets(self)]
	if k != _key:
		_key = k
		_layout()
	var st: Dictionary = sim.stations[sim.idx]
	var shut := sim.doors_closed()
	var dr := pad.item("doors")
	dr.icon = "doors" if shut else "doors_shut"
	dr.label = "Türen auf" if shut else "Türen zu"
	dr.hot = not auto and _doors_due(st, shut)
	dr.on = not shut and not dr.hot
	pad.item("auto").on = auto
	pad.item("light").on = lit
	pad.item("more").on = more
	pad.queue_redraw()
	queue_redraw()

## Ist jetzt die Tuertaste an der Reihe?
func _doors_due(st: Dictionary, shut: bool) -> bool:
	if sim.v > 0.05 or not sim.at_station or st.has("turn"): return false
	if shut: return not sim.served
	if sim.exchange > 0.0 or sim.closing > 0.0: return false
	if sim.turns and sim.at_end() and sim.east: return sim.ann_t <= 0.0
	return sim.time >= st.dep - 5.0

# ---------------------------------------------------------------- Zeichnen
func _draw() -> void:
	if sim == null or _key.is_empty(): return
	var st: Dictionary = sim.stations[sim.idx]
	var d: float = st.stop - sim.s
	if not bare:
		_top(st, d)
		_strip(st)
		_instruments()
	if not bare or not auto: _lever_draw()
	_texts(st, d)

func _fit(t: String, w: float, s: int, lo := 11) -> int:
	while s > lo and fb.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > w: s -= 1
	return s

func _top(st: Dictionary, d: float) -> void:
	var o := _o
	_panel(Rect2(o, Vector2(404, 78)))
	draw_style_box(UI.box(UI.LINE, 6), Rect2(o + Vector2(10, 9), Vector2(52, 34)))
	_t(o + Vector2(10, 35), "U6", 23, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 52)
	_t(o + Vector2(72, 35), st.name, _fit(st.name, 232, 22), Color.WHITE, true)
	if not sim.served and absf(d) < 9999: _t(o + Vector2(300, 35), ("%.1f m" % d) if d < 100.0 else ("%d m" % int(d)), 19, Y if d < 100 else Color.WHITE, true, HORIZONTAL_ALIGNMENT_RIGHT, 94)
	var dep: bool = sim.served or sim.idx == 0
	var now := clock(sim.time)
	var x := 12.0 + fb.get_string_size("00:00:00", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0
	_t(o + Vector2(12, 66), now, 16, Color.WHITE, true)
	var plan := ("ab " if dep else "an ") + clock(st.dep if dep else st.arr)
	_t(o + Vector2(x, 66), plan, 15, DIM)
	x += f.get_string_size(plan, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 12.0
	var late: float = sim.time - (st.dep if dep else maxf(st.arr, sim.time) if d > 60.0 else st.arr)
	if late > 5.0: _t(o + Vector2(x, 66), "+%d:%02d" % [int(late) / 60, int(late) % 60], 15, Color("ff8a5c"), true)
	_t(o + Vector2(284, 66), "%d Punkte" % sim.score, 15, Y, true, HORIZONTAL_ALIGNMENT_RIGHT, 110)

## Streckenband waagrecht: ein Punkt je Haltestelle
func _strip(st: Dictionary) -> void:
	var a := _o.x + 404.0 + 26.0; var b := _e.x - 64.0 * 3 - 16.0 - 26.0
	if b - a < 150.0: return
	var y := _o.y + 22.0
	_panel(Rect2(a - 16, _o.y, b - a + 32, 44))
	var n := sim.n_real
	var X := func(i: float) -> float: return lerpf(a, b, i / float(n - 1))
	draw_line(Vector2(a, y), Vector2(b, y), UI.LINE.lightened(0.15), 4.0)
	for i in n:
		var done: bool = i < sim.idx or (i == sim.idx and sim.served)
		draw_circle(Vector2(X.call(i), y), 5.5, UI.LINE.lightened(0.15))
		draw_circle(Vector2(X.call(i), y), 3.2, Color(0.07, 0.08, 0.1) if done else Color.WHITE)
	var a0: float = sim.stations[maxi(sim.idx - 1, 0)].stop
	var fr := clampf((sim.s - a0) / maxf(st.stop - a0, 1.0), 0.0, 1.0) if sim.idx > 0 else 0.0
	var x: float = X.call(minf(maxi(sim.idx - 1, 0) + fr, n - 1))
	draw_colored_polygon(PackedVector2Array([Vector2(x - 6, y - 16), Vector2(x + 6, y - 16), Vector2(x, y - 7)]), Color.WHITE)

func _instruments() -> void:
	var o := _in.position
	_panel(_in)
	var kmh := sim.v * 3.6
	var lim := sim.limit_now()
	var c := o + Vector2(62, 60)
	var A := func(v: float) -> float: return deg_to_rad(135.0 + clampf(v, 0, 80) / 80.0 * 270.0)
	draw_arc(c, 47, A.call(0), A.call(80), 40, Color(0.3, 0.32, 0.35), 7, true)
	draw_arc(c, 47, A.call(lim), A.call(80), 24, Color(0.62, 0.16, 0.13), 7, true)
	if kmh > 0.5: draw_arc(c, 47, A.call(0), A.call(kmh), 40, Color("ff6a50") if kmh > lim + 3 else Y, 7, true)
	_t(c + Vector2(-45, 11), str(int(round(kmh))), 33, Color("ff6a50") if kmh > lim + 3 else Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 90)
	_t(c + Vector2(-45, 32), "km/h", 13, DIM, false, HORIZONTAL_ALIGNMENT_CENTER, 90)
	var k := (_in.size.x - 128.0) / 3.0
	var x := o.x + 128.0
	# zulaessige Geschwindigkeit als Schild
	var q := Vector2(x + k / 2.0 - 4.0, o.y + 40)
	draw_circle(q, 28, Color("c8241c"))
	draw_circle(q, 21.5, Color.WHITE)
	_t(q + Vector2(-28, 8), str(int(lim)), 22, Color(0.06, 0.06, 0.07), true, HORIZONTAL_ALIGNMENT_CENTER, 56)
	for l in sim.limits:
		if l[0] > sim.s and l[0] - sim.s < 400.0 and l[1] != lim:
			_t(Vector2(x - 4, o.y + 96), "%d in %d m" % [int(l[1]), int(l[0] - sim.s)], 15, Y if l[1] < lim else DIM, l[1] < lim, HORIZONTAL_ALIGNMENT_CENTER, k)
			break
	# Signal
	x += k
	var g := sim.next_signal()
	var near: bool = not g.is_empty() and g.s - sim.s < 400.0
	_t(Vector2(x, o.y + 24), "Signal %d m" % maxi(0, int(g.s - sim.s)) if near else "Signal", 14, DIM)
	draw_style_box(UI.box(Color.BLACK, 6), Rect2(x, o.y + 34, 28, 62))
	draw_circle(Vector2(x + 14, o.y + 50), 9, Color("ff3a2a") if near and not g.go else Color(0.17, 0.17, 0.18))
	draw_circle(Vector2(x + 14, o.y + 80), 9, Color("35e070") if near and g.go else Color(0.17, 0.17, 0.18))
	if near: _t(Vector2(x + 38, o.y + 72), "Fahrt" if g.go else "Halt", 19, Color("6fdc8c") if g.go else Color("ff6a50"), true)
	# Tueren, Fahrgaeste
	x += k
	_t(Vector2(x, o.y + 24), "Türen", 14, DIM)
	for e in [["l", 0.0], ["r", 52.0]]:
		var op: bool = sim.door[e[0]] > 0.01
		draw_style_box(UI.box(Color("c98a00") if op else Color("23482e"), 5), Rect2(x + e[1], o.y + 34, 46, 32))
		_t(Vector2(x + e[1], o.y + 57), "L" if e[0] == "l" else "R", 18, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 46)
	_t(Vector2(x, o.y + 94), "%d Fahrgäste" % sim.pax, 14, DIM)

func _lever_draw() -> void:
	var r := _lv
	_panel(r)
	var c := r.get_center()
	var hh := _half()
	var h := sim.handle
	var held: bool = pad.item("lever").down
	draw_style_box(UI.box(Color(0.2, 0.21, 0.24), 6), Rect2(c.x - 9, c.y - hh, 18, hh * 2.0))
	var gr := Color("4fbf6a") if h > 0 else Color("e8703a")
	draw_rect(Rect2(c.x - 9, minf(c.y, c.y - h * hh), 18, absf(h) * hh), gr)
	for i in range(-10, 11):
		var y := c.y - i / 10.0 * hh
		var w := 14.0 if i == 0 else 9.0 if i % 5 == 0 else 5.0
		for e in [-1.0, 1.0]: draw_line(Vector2(c.x + e * 17.0, y), Vector2(c.x + e * (17.0 + w), y), Color(1, 1, 1, 0.75 if i == 0 else 0.4), 2.0)
	_t(Vector2(r.position.x, r.position.y + 21), "FAHREN", 14, Color("8fe0a4"), true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_t(Vector2(r.position.x, r.end.y - 9), "BREMSEN", 14, Color("ffb08a"), true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var k := Rect2(r.position.x + 7, c.y - h * hh - 23, r.size.x - 14, 46)
	var sb := UI.box(Color(0.42, 0.42, 0.46) if auto else Color("8a48a6") if held else UI.LINE, 11)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.8)
	draw_style_box(sb, k)
	var t := "GEFAHR" if sim.emergency else "AUTO" if auto else "%d %%" % int(round(absf(h) * 100)) if absf(h) > 0.005 else "0"
	_t(Vector2(k.position.x, k.get_center().y + 7), t, 19 if t.length() < 6 else 16, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, k.size.x)

## Hinweise und Ansagen, umbrochen; liefert die Unterkante
func _box(y: float, t: String, bg: Color, s: int, fg := Color.WHITE) -> float:
	var w := minf(_in.size.x + 190.0, _e.x - _o.x - 250.0)
	var cx := _in.get_center().x
	var q := fb.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, w, s)
	draw_style_box(UI.box(bg, 8), Rect2(cx - q.x / 2.0 - 16.0, y, q.x + 32.0, q.y + 14.0))
	draw_multiline_string(fb, Vector2(cx - w / 2.0, y + 7.0 + fb.get_ascent(s)), t, HORIZONTAL_ALIGNMENT_CENTER, w, s, -1, fg)
	return y + q.y + 22.0

func _texts(st: Dictionary, d: float) -> void:
	var y := _o.y + (90.0 if not bare else 6.0)
	if msg_t > 0.0: y = _box(y, msg, Color(0.6, 0.1, 0.07, 0.92), 18)
	if _note_t > 0.0: y = _box(y, _note, Color(0.07, 0.08, 0.1, 0.85), 18)
	if subtitle != "": y = _box(y, subtitle, Color(UI.LINE, 0.92), 16 if subtitle.length() < 90 else 14)
	if bare: return
	var hint := _hint(st, d)
	if hint != "":
		var s := _fit(hint, _in.size.x + 60.0, 18, 13)
		var w := fb.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x + 32.0
		var hy := _in.position.y - 44.0
		draw_style_box(UI.box(Color(0.07, 0.08, 0.1, 0.84), 8), Rect2(_in.get_center().x - w / 2.0, hy, w, 34))
		_t(Vector2(_in.get_center().x - w / 2.0 + 16.0, hy + 23.0), hint, s, Color.WHITE, true)
	var py := _e.y - 184.0
	var px := _e.x - 260.0 if left else _o.x
	var al := HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT
	for p in pts.slice(-3):
		var col := Color(0.5, 0.95, 0.6, minf(1, p[1])) if p[0][0] >= 0 else Color(1, 0.5, 0.42, minf(1, p[1]))
		var t := "%+d  %s" % [p[0][0], p[0][1]]
		draw_string_outline(fb, Vector2(px + 2, py), t, al, 256, 14, 5, Color(0, 0, 0, 0.6 * minf(1, p[1])))
		draw_string(fb, Vector2(px + 2, py), t, al, 256, 14, col)
		py -= 21.0

func _hint(st: Dictionary, d: float) -> String:
	if sim.finished: return ""
	if auto:
		if not sim.doors_closed(): return "Autopilot: Fahrgastwechsel"
		return "" if d > 90.0 or sim.served else "Autopilot hält in %.0f m" % maxf(d, 0.0)
	if sim.emergency: return "Gefahrenbremsung – im Stillstand Hebel in die Mitte ziehen"
	if not sim.doors_closed():
		if sim.exchange > 0.0: return "Fahrgastwechsel läuft …"
		if sim.closing > 0.0: return "Türen schließen …"
		if sim.turns and sim.at_end() and sim.east: return "Durchsage läuft …" if sim.ann_t > 0.0 else "Türen schließen, dann in die Wendeanlage"
		if sim.idx < sim.stations.size() - 1 and sim.time < st.dep - 5.0: return "Abfahrt in %d s" % int(st.dep - sim.time)
		return "Türen schließen"
	if st.has("turn"):
		return "Wendeanlage: an der Tafel H halten, noch %.0f m" % d if d > 12.0 else "Führerstandswechsel …" if sim.v < 0.05 else ""
	if sim.v < 0.05 and sim.at_station and not sim.served: return "Türen öffnen (Bahnsteig %s)" % ("links" if st.side == "l" else "rechts")
	if sim.served and sim.at_station and sim.v < 0.05:
		var g := sim.next_signal()
		return "Abfahrbereit – Hebel nach oben" if g.is_empty() or g.go or g.s - sim.s > 60 else "Auf Fahrtsignal warten"
	if not sim.served and d < 90.0 and d > 0.0 and sim.v > 0.0: return "Halteplatz H in %.0f m – Hebel nach unten" % d
	return ""
