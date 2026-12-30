class_name UI extends RefCounted
## Farben, Schriften und Bedienelemente im Lila der Linie U6.

const LINE := Color("7d3c98")
const LIGHT := Color("c792dd")
const BG := Color("15121b")
const PANEL := Color(0.085, 0.07, 0.11, 0.86)
const DIM := Color(0.70, 0.68, 0.75)

static var _fonts := {}

## Schriften werden geteilt: jede eigene Schrift belegt einen eigenen Atlas im Grafikspeicher.
static func font(w := 400) -> SystemFont:
	if _fonts.has(w): return _fonts[w]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Noto Sans", "Adwaita Sans", "Cantarell", "DejaVu Sans", "Liberation Sans", "sans-serif"])
	f.font_weight = w
	_fonts[w] = f
	return f

static func box(c: Color, r := 8, m := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = m
	s.content_margin_right = m
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 18
	for c in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, box(Color("2a2432")))
		t.set_stylebox("hover", c, box(Color("3b2f49")))
		t.set_stylebox("pressed", c, box(LINE))
		t.set_stylebox("disabled", c, box(Color("201c27")))
		var f := box(Color(0, 0, 0, 0))
		f.set_border_width_all(2)
		f.border_color = LIGHT
		t.set_stylebox("focus", c, f)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 12, 22))
	t.set_stylebox("panel", "PopupMenu", box(Color("241e2c")))
	t.set_stylebox("hover", "PopupMenu", box(LINE, 4))
	var sl := box(Color("3a3145"), 4, 0)
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", box(LINE, 4, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(LIGHT, 4, 0))
	return t

static func primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal", box(LINE))
	b.add_theme_stylebox_override("hover", box(LINE.lightened(0.15)))
	b.add_theme_font_override("font", font(700))

static func text(par: Node, s: String, size := 18, c := Color.WHITE, w := 400) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_override("font", font(w))
	l.add_theme_color_override("font_color", c)
	par.add_child(l)
	return l

static func button(par: Node, s: String, cb: Callable, w := 240.0, h := 44.0) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(w, h)
	b.pressed.connect(cb)
	par.add_child(b)
	return b
