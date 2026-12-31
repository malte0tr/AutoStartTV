class_name WalkTouch extends Walk
## Rundgang auf Handy und Tablet: links Joystick, rechts wischen zum Umsehen, oben Tasten.

const REACH := 62.0            # Ausschlag des Joysticks
var pad: Pad
var f: Font
var fb: Font
var _stick := Vector2.ZERO
var _base := Vector2.ZERO
var _key := []
var _used := 0.0               # so lange bleibt der Hinweis stehen
var _panel_box: PanelContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme()
	f = UI.font()
	fb = UI.font(700)
	_panel_box = PanelContainer.new()
	_panel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_box.add_theme_stylebox_override("panel", UI.box(UI.PANEL, 10, 12))
	add_child(_panel_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_panel_box.add_child(h)
	var badge := PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", UI.box(UI.LINE, 7, 10))
	h.add_child(badge)
	UI.text(badge, "U6", 22, Color.WHITE, 800)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	h.add_child(v)
	_title = UI.text(v, "", 21, Color.WHITE, 700)
	_sub = UI.text(v, "", 14, UI.LIGHT)
	_say = UI.text(self, "", 17, Color.WHITE, 700)
	_say.add_theme_stylebox_override("normal", UI.box(Color(UI.LINE, 0.94), 8, 16))
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_say.visible = false
	pad = Pad.new()
	add_child(pad)
	pad.add("stick", "stick", _on_stick)
	for e in [["prev", "Vorige", "prev", func() -> void: step(-1)], ["next", "Nächste", "next", func() -> void: step(1)], ["swap", "Bahnsteig", "swap", swap], ["top", "Von oben", "up", toggle_top], ["close", "Menü", "close", func() -> void: leave.emit()]]:
		pad.add(e[0], "tap", e[3], e[1], e[2]).size = 13
	pad.look = func(d: Vector2) -> void: turn(d.x * 0.0045, d.y * 0.0045)
	pad.zoom = func(k: float) -> void: fov = clampf(fov / k, 25.0, 85.0)
	pad.home = func() -> void:
		fov = 68.0
		if not top: pitch = -0.03

## Durchsage am Bahnsteig als Text einblenden
func say(t: String) -> void:
	_say.text = t
	_say.visible = t != ""

func _on_stick(what: String, p: Vector2, d: Vector2) -> void:
	match what:
		"down":
			_base = p
			_stick = Vector2.ZERO
		"drag":
			_stick = (d / REACH).limit_length(1.0)
			_used = 99.0
		_: _stick = Vector2.ZERO

func _process(dt: float) -> void:
	_used += dt
	var m := Touch.insets(self)
	var k := [size, m, top]
	if k != _key:
		_key = k
		var x1 := size.x - m.z - 12.0; var y0 := m.y + 10.0
		_panel_box.position = Vector2(m.x + 12.0, y0)
		var w := 84.0; var x := x1
		for id in ["close", "top", "swap", "next", "prev"]:
			x -= w
			pad.item(id).r = Rect2(x, y0, w, 64)
			x -= 8.0
		pad.item("top").on = top
		pad.item("stick").r = Rect2(0, y0 + 90.0, size.x * 0.42, size.y)
	var sw := minf(size.x - 160.0, 760.0)
	_say.size = Vector2(sw, 0)
	_say.position = Vector2((size.x - sw) / 2.0, _key[1].y + 88.0)
	pad.item("top").on = top
	pad.queue_redraw()
	queue_redraw()

func update(dt: float, cam: Camera3D) -> void:
	var l := _stick.length()
	if l > 0.12: move(Vector2(_stick.x, -_stick.y), dt * clampf(l * 1.15, 0.25, 1.0), l > 0.94)
	super(dt, cam)

func _draw() -> void:
	if _key.is_empty(): return
	var held: bool = pad.item("stick").down
	var c := _base if held else Vector2(_key[1].x + 128.0, size.y - _key[1].w - 118.0)
	draw_circle(c, REACH + 16.0, Color(0.085, 0.07, 0.11, 0.5 if held else 0.34))
	draw_arc(c, REACH + 16.0, 0.0, TAU, 48, Color(1, 1, 1, 0.35 if held else 0.22), 2.0, true)
	for i in 4:
		var u := Vector2.from_angle(i * PI / 2.0)
		draw_colored_polygon(PackedVector2Array([c + u * 72.0, c + u * 61.0 + u.orthogonal() * 7.0, c + u * 61.0 - u.orthogonal() * 7.0]), Color(1, 1, 1, 0.4))
	draw_circle(c + _stick * REACH, 28.0, Color(UI.LINE.lightened(0.1), 0.95 if held else 0.6))
	if _used < 12.0:
		var t := "Links gehen, weit ziehen = schneller  ·  rechts wischen = umsehen  ·  zwei Finger = Zoom"
		var s := 16
		while s > 12 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > size.x - 330.0: s -= 1
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var x := minf((size.x - w) / 2.0 + 90.0, size.x - w - 30.0)
		var y: float = size.y - _key[1].w - 26.0
		draw_style_box(UI.box(Color(0.07, 0.08, 0.1, 0.7), 8), Rect2(x - 14, y - s - 5, w + 28, s + 18))
		draw_string(f, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(0.95, 0.95, 0.97))
