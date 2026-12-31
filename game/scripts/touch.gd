class_name Touch extends RefCounted
## Handy und Tablet: Erkennung, Massstab der Anzeigen, Raender an Kameraausschnitt und runden Ecken.
## Am PC zum Ausprobieren: --touch [--dpi=420], die Maus ersetzt dann einen Finger.

static var on := false
static var _dpi := 0.0

static func setup(w: Window, args: Dictionary) -> void:
	on = OS.has_feature("mobile") or args.has("touch")
	if not on: return
	_dpi = float(args.get("dpi", "0"))
	MB.merge = true
	Input.emulate_touch_from_mouse = true       # Maus am Tablet oder am PC gilt als Finger
	fit(w)
	w.size_changed.connect(fit.bind(w))

## Eine Einheit der Oberflaeche entspricht rund 0,125 mm; Tablets bekommen etwas groessere Elemente
static func fit(w: Window) -> void:
	var h := height(w.size, _dpi if _dpi > 0.0 else float(DisplayServer.screen_get_dpi()))
	if w.content_scale_size.y != h: w.content_scale_size = Vector2i(960, h)

static func height(px: Vector2i, dpi: float) -> int:
	return int(clampf(float(mini(px.x, px.y)) / clampf(dpi, 90.0, 900.0) * 25.4 / 0.125, 540.0, 760.0))

## Sicherer Bereich in Einheiten der Oberflaeche: links, oben, rechts, unten
static func insets(c: Control) -> Vector4:
	if not OS.has_feature("mobile"): return Vector4.ZERO
	var px := Vector2(c.get_window().size)
	var r := Rect2(DisplayServer.get_display_safe_area())
	if r.size.x < 100.0 or r.size.y < 100.0 or px.x < 100.0: return Vector4.ZERO
	var k := c.get_viewport_rect().size.x / px.x
	return Vector4(clampf(r.position.x * k, 0.0, 90.0), clampf(r.position.y * k, 0.0, 60.0), clampf((px.x - r.end.x) * k, 0.0, 90.0), clampf((px.y - r.end.y) * k, 0.0, 60.0))
