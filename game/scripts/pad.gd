class_name Pad extends Control
## Bedienflaechen fuer mehrere Finger zugleich. Finger auf freier Flaeche: umsehen, zwei Finger: Zoom,
## Doppeltippen: Blick zuruecksetzen. Jeder Eintrag: id, r (Rechteck), kind (tap, lever, stick), cb, label, icon.

var items: Array[Dictionary] = []
var fingers := {}               # Fingernummer -> {it, p0, p, t, far}
var enabled := true:
	set(v):
		if enabled != v: release()
		enabled = v
var look := Callable()          # look.call(relativ: Vector2)
var zoom := Callable()          # zoom.call(Faktor: float)
var home := Callable()          # Doppeltippen
var tapped := Callable()        # kurzes Tippen auf freier Flaeche
var sheet := Rect2()            # Tafel hinter den Zusatztasten, faengt Beruehrungen ab
var _tap := -10.0
var _span := 0.0
var f: Font
var fb: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	f = UI.font()
	fb = UI.font(700)

func add(id: String, kind: String, cb: Callable, label := "", icon := "") -> Dictionary:
	var it := {"id": id, "kind": kind, "cb": cb, "label": label, "icon": icon, "r": Rect2(), "show": true, "on": false, "hot": false, "down": false, "col": Color.TRANSPARENT, "size": 14}
	items.append(it)
	return it

func item(id: String) -> Dictionary:
	for it in items:
		if it.id == id: return it
	return {}

func hit(p: Vector2) -> Dictionary:
	for i in range(items.size() - 1, -1, -1):
		if items[i].show and (items[i].r as Rect2).grow(5.0).has_point(p): return items[i]
	return {}

## Alle Finger vergessen (Pause, Wechsel in eine andere App)
func release() -> void:
	for k in fingers.keys(): _up(k, true)
	fingers.clear()
	queue_redraw()

func _input(e: InputEvent) -> void:
	if not enabled or not is_visible_in_tree(): return
	if e is InputEventScreenTouch:
		if e.pressed and not e.canceled: _down(e.index, e.position)
		else: _up(e.index, e.canceled)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_drag(e.index, e.position)
		get_viewport().set_input_as_handled()

func _free_fingers() -> Array:
	return fingers.keys().filter(func(k: int) -> bool: return fingers[k].it.is_empty())

func _down(i: int, p: Vector2) -> void:
	if fingers.has(i): _up(i, true)
	var it := hit(p)
	if it.is_empty() and sheet.has_area() and sheet.has_point(p): return      # knapp neben eine Zusatztaste getippt
	if not it.is_empty() and it.down and it.kind != "tap": it = {}      # Hebel haelt schon ein anderer Finger
	fingers[i] = {"it": it, "p0": p, "p": p, "t": Time.get_ticks_msec(), "far": false}
	_span = 0.0
	if it.is_empty(): return
	it.down = true
	if it.kind == "tap": it.cb.call()
	else: it.cb.call("down", p, Vector2.ZERO)
	queue_redraw()

func _drag(i: int, p: Vector2) -> void:
	if not fingers.has(i): return
	var g: Dictionary = fingers[i]
	var rel: Vector2 = p - g.p
	if not g.far and p.distance_to(g.p0) > 9.0: g.far = true
	g.p = p
	if not g.it.is_empty():
		if g.it.kind != "tap": g.it.cb.call("drag", p, p - g.p0)
		return
	var fr := _free_fingers()
	if fr.size() >= 2:
		var d: float = (fingers[fr[0]].p as Vector2).distance_to(fingers[fr[1]].p)
		if _span > 20.0 and zoom.is_valid(): zoom.call(d / _span)
		_span = d
	elif g.far and look.is_valid(): look.call(rel)

func _up(i: int, cancel := false) -> void:
	if not fingers.has(i): return
	var g: Dictionary = fingers[i]
	fingers.erase(i)
	_span = 0.0
	if not g.it.is_empty():
		g.it.down = false
		for q in fingers.values(): if not q.it.is_empty() and q.it.id == g.it.id: g.it.down = true
		if g.it.kind != "tap": g.it.cb.call("up" if g.far or cancel else "tap", g.p, g.p - g.p0)
		queue_redraw()
		return
	if cancel or g.far or Time.get_ticks_msec() - g.t > 260: return
	if tapped.is_valid() and tapped.call(): return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _tap < 0.35 and home.is_valid():
		home.call()
		_tap = -10.0
	else: _tap = now

# ---------------------------------------------------------------- Zeichnen
func _draw() -> void:
	if sheet.has_area():
		draw_style_box(UI.box(Color(0.085, 0.07, 0.11, 0.97), 14), sheet)
	for it in items:
		if it.show and it.kind == "tap": _button(it)

func _button(it: Dictionary) -> void:
	var r: Rect2 = it.r
	var bg := Color(0.085, 0.07, 0.11, 0.70)
	var fg := Color(0.95, 0.94, 0.97)
	if it.col.a > 0.0: bg = it.col
	if it.on: bg = Color(UI.LINE, 0.92)
	if it.hot:       # jetzt faellig: heller, im Takt pulsierend
		bg = Color("f0b400").lerp(Color("c98a00"), 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0))
		fg = Color(0.10, 0.08, 0.04)
	if it.down: bg = bg.lightened(0.28)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.16)
	draw_style_box(sb, r)
	var c := r.get_center()
	var s: int = it.size
	if it.label == "": Icons.put(self, it.icon, c, minf(r.size.x, r.size.y) * 0.30, fg)
	elif it.icon == "": _fit(it.label, Vector2(r.position.x + 6, c.y + s * 0.36), r.size.x - 12, s, fg)
	else:
		Icons.put(self, it.icon, c - Vector2(0, s * 0.62), minf(r.size.x * 0.30, r.size.y * 0.24), fg)
		_fit(it.label, Vector2(r.position.x + 4, r.end.y - s * 0.62), r.size.x - 8, s, fg)

func _fit(t: String, p: Vector2, w: float, s: int, c: Color) -> void:
	var z := s
	while z > 9 and fb.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x > w: z -= 1
	draw_string(fb, p, t, HORIZONTAL_ALIGNMENT_CENTER, w, z, c)
