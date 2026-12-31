class_name MenuTouch extends MainMenu
## Hauptmenue fuer Handy und Tablet: grosse Tasten, Seiten links, Inhalt laesst sich wischen.

const NAV := ["Fahrt", "Haltestellen", "Einstellungen", "Info"]
var page := 0
var _scroll: ScrollContainer
var _nav: Array[Button] = []
var _box: HBoxContainer
var _go: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _theme()
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_box = HBoxContainer.new()
	_box.add_theme_constant_override("separation", 26)
	add_child(_box)
	var l := VBoxContainer.new()
	l.custom_minimum_size.x = 214
	l.add_theme_constant_override("separation", 9)
	_box.add_child(l)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	l.add_child(h)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(UI.LINE, 9, 12))
	h.add_child(badge)
	UI.text(badge, "U6", 32, Color.WHITE, 800)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", -3)
	h.add_child(hv)
	UI.text(hv, "Stadtbahn-", 21, Color.WHITE, 800)
	UI.text(hv, "simulator", 21, Color.WHITE, 800)
	UI.text(l, "Gerlingen – Feuerbach\nBahnhof  ·  DT 8.4", 14, UI.DIM)
	for i in NAV.size():
		var b := UI.button(l, NAV[i], show_page.bind(i), 214, 58)
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_nav.append(b)
	var r := VBoxContainer.new()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_constant_override("separation", 12)
	_box.add_child(r)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 14
	r.add_child(_scroll)
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 12)
	_scroll.add_child(_page)
	_go = UI.button(r, "Fahrt beginnen", func() -> void: start.emit(), 0, 72)
	_go.focus_mode = Control.FOCUS_NONE
	UI.primary(_go)
	_go.add_theme_font_size_override("font_size", 25)
	show_page(0)

func _process(_dt: float) -> void:
	var m := Touch.insets(self)
	_box.position = Vector2(m.x + 20.0, m.y + 16.0)
	_box.size = size - Vector2(m.x + m.z + 40.0, m.y + m.w + 32.0)

static func _theme() -> Theme:
	var t := UI.theme()
	t.default_font_size = 19
	for c in ["Button", "OptionButton"]: t.set_stylebox("hover", c, UI.box(Color("2a2432")))      # Finger schweben nicht
	t.set_constant("separation", "HBoxContainer", 8)
	var knob := Image.create_empty(36, 36, false, Image.FORMAT_RGBA8)
	for y in 36:
		for x in 36: knob.set_pixel(x, y, Color(1, 1, 1, clampf(17.0 - Vector2(x - 17.5, y - 17.5).length(), 0.0, 1.0)))
	var tx := ImageTexture.create_from_image(knob)
	for n in ["grabber", "grabber_highlight", "grabber_disabled"]: t.set_icon(n, "HSlider", tx)
	return t

## Zurueck-Geste: erst zur Startseite, dann App verlassen
func back() -> void:
	if page != 0: show_page(0)
	else: get_tree().quit()

func show_page(i: int) -> void:
	page = clampi(i, 0, NAV.size() - 1)
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	for k in _nav.size(): _mark(_nav[k], k == page)
	_scroll.scroll_vertical = 0
	_go.visible = page == 0
	[_ride, _stops, _av, _info][page].call()

static func _mark(b: Button, on: bool) -> void:
	for n in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(n, UI.box(UI.LINE if on or n == "pressed" else Color("2a2432"), 10))
	b.add_theme_font_override("font", UI.font(700 if on else 400))

## Auswahl als nebeneinanderliegende Tasten
func _choice(par: Node, title: String, key: String, items: Array) -> void:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	par.add_child(h)
	var t := UI.text(h, title, 17, UI.DIM)
	t.custom_minimum_size.x = 118
	var bs: Array[Button] = []
	for i in items.size():
		var b := UI.button(h, items[i], func() -> void: pass, 0, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.0
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_font_size_override("font_size", 18)
		b.set_meta("key", key)
		_mark(b, i == int(opt[key]))
		bs.append(b)
		b.pressed.connect(func() -> void:
			opt[key] = i
			for k in bs.size(): _mark(bs[k], k == i)
			changed.emit())

func _slider(par: Node, title: String, key: String) -> void:
	super(par, title, key)
	var h: HBoxContainer = par.get_child(par.get_child_count() - 1)
	h.get_child(0).custom_minimum_size.x = 170
	var s: HSlider = h.get_child(1)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = 52
	s.focus_mode = Control.FOCUS_NONE
	h.get_child(2).custom_minimum_size.x = 62

func _ride() -> void:
	if result.size() > 0:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.box(Color("2a2432"), 10, 14))
		_page.add_child(p)
		var pv := VBoxContainer.new()
		p.add_child(pv)
		UI.text(pv, "Fahrt beendet", 19, UI.LIGHT, 700)
		var t := UI.text(pv, "  ·  ".join(result), 16)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.mouse_filter = Control.MOUSE_FILTER_PASS
	_choice(_page, "Richtung", "dir", ["nach Feuerbach", "nach Gerlingen"])
	_choice(_page, "Zug", "units", ["Einzelzug, 38 m", "Doppelzug, 77 m"])
	_choice(_page, "Tageszeit", "tod", ["Tag", "Abend", "Nacht"])
	_choice(_page, "Wetter", "weather", ["Klar", "Regen", "Nebel"])
	_map = MapView.new()
	_map.route = route
	_map.compact = true
	_map.clip_contents = true
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(_map)

## Rundgang als Fahrgast
func _stops() -> void:
	UI.text(_page, "Als Fahrgast auf dem Bahnsteig umhergehen – Haltestelle antippen:", 17, UI.DIM)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 9)
	g.add_theme_constant_override("v_separation", 9)
	_page.add_child(g)
	for i in route.east.stations.size():
		var b := UI.button(g, String(route.east.stations[i].name).trim_prefix("Weilimdorf "), func() -> void: view.emit(i), 0, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_font_size_override("font_size", 16)
	_choice(_page, "Tageszeit", "tod", ["Tag", "Abend", "Nacht"])
	_choice(_page, "Wetter", "weather", ["Klar", "Regen", "Nebel"])

func _av() -> void:
	_choice(_page, "Grafik", "gfx", ["Hoch", "Mittel", "Niedrig"])
	_choice(_page, "Bildrate", "fps", ["30, sparsam", "60, flüssig"])
	_choice(_page, "Fahrhebel", "side", ["rechts", "links"])
	_slider(_page, "Gesamtlautstärke", "vol")
	_slider(_page, "Ansagen", "vol_voice")
	_slider(_page, "Fahrgeräusche", "vol_train")
	_slider(_page, "Umgebung", "vol_env")

func _para(t: String, s := 16, c := Color(0.86, 0.85, 0.9)) -> void:
	var l := UI.text(_page, t, s, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_PASS

func _info() -> void:
	_para("Version %s  ·  Kein offizielles Produkt der Stuttgarter Straßenbahnen AG. Das Spiel braucht keine Berechtigungen und öffnet keine Netzwerkverbindung." % ProjectSettings.get_setting("application/config/version"))
	_para(_licence())
	var b := UI.button(_page, "Lizenzen der Spiele-Engine Godot anzeigen", func() -> void: pass, 0, 58)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func() -> void:
		b.queue_free()
		for c in Engine.get_copyright_info():
			var t: String = c.name
			for q in c.parts: t += "\n© " + "\n© ".join(q.copyright) + "\nLizenz: " + q.license
			_para(t, 13, UI.DIM)
		for n in Engine.get_license_info(): _para(n + "\n\n" + Engine.get_license_info()[n], 13, UI.DIM))

static func _licence() -> String:
	var t := FileAccess.get_file_as_string("res://data/LIZENZEN.md")
	if t == "": return "Kartendaten © OpenStreetMap-Mitwirkende (ODbL), Overture Maps Foundation  ·  Höhen: Terrain Tiles (AWS Open Data)  ·  Stimmen: Piper „Kerstin“ (CC0), „LJSpeech“ (gemeinfrei)\n\n" + Engine.get_license_text()
	var out := ""
	for a in t.split("\n\n"):       # Absaetze zusammenziehen, Markdown-Zeichen entfernen
		out += a.replace("\n", " ").replace("**", "").replace("## ", "").replace("# ", "").replace("`", "").replace("<", "").replace(">", "").strip_edges() + "\n\n"
	return out.strip_edges()

func _input(_e: InputEvent) -> void: pass
