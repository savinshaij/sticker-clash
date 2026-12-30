extends RefCounted
class_name UiTheme
## Builds a real Godot 4.8 bitmap FontFile directly from the Kenney outlined alphabet
## inside res://assets/PNG/Interface/Tilemap/tilemap_packed.png (rows 5..7, cols 0..12).
## Uses exact per-glyph pixel bounding boxes and 1px outline-merging advance so text
## matches the tight, crisp reference style ("YOU WILL NEVER DEFEAT ME").

static var _bitmap_font: FontFile = null
static var _theme: Theme = null
static var _clean_fonts: Dictionary = {}
static var _mono_fonts: Dictionary = {}

const FILL_WHITE := Color(1.0, 1.0, 1.0, 1.0)
const FILL_BEVEL := Color(0.765, 0.776, 0.914, 1.0) # #c3c6e9 from Kenney palette
const OUTLINE_DARK := Color(0.278, 0.196, 0.294, 1.0) # #47324b from Kenney palette

static func get_font() -> FontFile:
	if _bitmap_font != null:
		return _bitmap_font
	_bitmap_font = _build_kenney_font()
	return _bitmap_font

static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	var f: FontFile = get_font()
	t.default_font = f
	t.default_font_size = 8
	_theme = t
	return _theme

static func _measure_glyph_x_bounds(img: Image, ox: int, oy: int) -> Vector2i:
	var minx: int = 16
	var maxx: int = -1
	for y in range(16):
		for x in range(16):
			if img.get_pixel(ox + x, oy + y).a > 0.05:
				if x < minx:
					minx = x
				if x > maxx:
					maxx = x
	if maxx < minx:
		return Vector2i(3, 12)
	return Vector2i(minx, maxx)

static func _build_kenney_font() -> FontFile:
	var src_img: Image = AssetCatalog.INTERFACE_TEX.get_image()
	if src_img == null:
		return null
	if src_img.is_compressed():
		src_img.decompress()
	if src_img.get_format() != Image.FORMAT_RGBA8:
		src_img.convert(Image.FORMAT_RGBA8)

	# 256x128 RGBA8 atlas holds all 39 Kenney glyphs + punctuation glyphs (16x16 cells -> 16 cols x 8 rows)
	var atlas := Image.create(256, 128, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))

	var font := FontFile.new()
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.generate_mipmaps = false
	font.multichannel_signed_distance_field = false
	font.fixed_size = 16
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	font.set_cache_ascent(0, 16, 13.0)
	font.set_cache_descent(0, 16, 3.0)
	font.set_cache_scale(0, 16, 1.0)

	var slot: int = 0
	var glyph_positions: Dictionary = {}

	# 1. Copy authentic Kenney outlined glyphs: row 5 (%+-0..9), row 6 (A..M), row 7 (N..Z)
	var rows_data: Array = [
		{"row": 5, "chars": "%+-0123456789"},
		{"row": 6, "chars": "ABCDEFGHIJKLM"},
		{"row": 7, "chars": "NOPQRSTUVWXYZ"},
	]
	for entry in rows_data:
		var src_row: int = int(entry["row"])
		var chars: String = str(entry["chars"])
		for i in range(chars.length()):
			var ch: String = chars[i]
			var dx: int = (slot % 16) * 16
			var dy: int = floori(float(slot) / 16.0) * 16
			var src_rect := Rect2i(i * 16, src_row * 16, 16, 16)
			atlas.blit_rect(src_img, src_rect, Vector2i(dx, dy))
			var bounds: Vector2i = _measure_glyph_x_bounds(atlas, dx, dy)
			var gw: int = bounds.y - bounds.x + 1
			# Merge the 1px dark outline cleanly between adjacent glyphs (matches reference image!)
			var adv: float = maxf(4.0, float(gw) - 1.0)
			glyph_positions[ch] = {"x": dx + bounds.x, "y": dy, "w": float(gw), "adv": adv}
			slot += 1

	# 2. Synthesize crisp matching 16x16 outlined glyphs ONLY for missing punctuation
	var punct_patterns := {
		".": ["  ", "  ", "  ", "  ", "  ", "  ", "  ", "  ", "  ", "##", "##"],
		",": ["  ", "  ", "  ", "  ", "  ", "  ", "  ", "  ", "  ", "##", "##", " #", "# "],
		":": ["  ", "  ", "##", "##", "  ", "  ", "  ", "  ", "##", "##"],
		";": ["  ", "  ", "##", "##", "  ", "  ", "  ", "  ", "##", "##", " #", "# "],
		"!": ["##", "##", "##", "##", "##", "##", "  ", "  ", "##", "##"],
		"?": ["####", "#  #", "   #", "  ##", " ## ", " ## ", "    ", "    ", " ## ", " ## "],
		"/": ["   #", "   #", "  # ", "  # ", " #  ", " #  ", "#   ", "#   ", "#   "],
		"\\": ["#   ", "#   ", " #  ", " #  ", "  # ", "  # ", "   #", "   #", "   #"],
		"(": [" ##", "#  ", "#  ", "#  ", "#  ", "#  ", "#  ", "#  ", "#  ", " ##"],
		")": ["## ", "  #", "  #", "  #", "  #", "  #", "  #", "  #", "  #", "## "],
		"[": ["###", "#  ", "#  ", "#  ", "#  ", "#  ", "#  ", "#  ", "#  ", "###"],
		"]": ["###", "  #", "  #", "  #", "  #", "  #", "  #", "  #", "  #", "###"],
		"_": ["     ", "     ", "     ", "     ", "     ", "     ", "     ", "     ", "     ", "#####", "#####"],
		"=": ["    ", "    ", "    ", "####", "    ", "    ", "####"],
		"*": ["    ", " #  ", "# # ", " ###", "# # ", " #  "],
		"'": ["##", "##", "# "],
		"\"": ["# #", "# #", "# #"],
		"|": ["#", "#", "#", "#", "#", "#", "#", "#", "#", "#"],
		"<": ["  ##", " ## ", "##  ", " ## ", "  ##"],
		">": ["##  ", " ## ", "  ##", " ## ", "##  "],
		"&": [" ## ", "#  #", " ## ", "# ##", "#  #", " ## "],
		"·": ["  ", "  ", "  ", "  ", "##", "##"],
		"—": ["     ", "     ", "     ", "     ", "#####", "#####"],
		"@": [
			" #### ",
			"#    #",
			"#  ## ",
			"# #  #",
			"# #  #",
			"#  ###",
			"#     ",
			" #### ",
		],
	}
	for pk in punct_patterns.keys():
		var pat: Array = punct_patterns[pk]
		var dx: int = (slot % 16) * 16
		var dy: int = floori(float(slot) / 16.0) * 16
		var pw: int = str(pat[0]).length()
		var ox: int = clampi(floori(float(14 - pw) * 0.5), 2, 6)
		var oy: int = 1 if pat.size() >= 13 else (2 if pat.size() > 11 else 3)
		for py in range(pat.size()):
			var line_s: String = str(pat[py])
			for px in range(line_s.length()):
				if line_s[px] == "#":
					for oy2 in range(-1, 2):
						for ox2 in range(-1, 2):
							var ax: int = clampi(dx + ox + px + ox2, dx, dx + 15)
							var ay: int = clampi(dy + oy + py + oy2, dy, dy + 15)
							atlas.set_pixel(ax, ay, OUTLINE_DARK)
		for py in range(pat.size()):
			var line_s: String = str(pat[py])
			for px in range(line_s.length()):
				if line_s[px] == "#":
					var col_px: Color = FILL_BEVEL if py >= pat.size() - 2 else FILL_WHITE
					var bx: int = clampi(dx + ox + px, dx, dx + 15)
					var by: int = clampi(dy + oy + py, dy, dy + 15)
					atlas.set_pixel(bx, by, col_px)
		var bounds_p: Vector2i = _measure_glyph_x_bounds(atlas, dx, dy)
		var gw_p: int = bounds_p.y - bounds_p.x + 1
		var adv_p: float = maxf(3.0, float(gw_p) - 0.5)
		glyph_positions[pk] = {"x": dx + bounds_p.x, "y": dy, "w": float(gw_p), "adv": adv_p}
		slot += 1

	font.set_texture_image(0, Vector2i(16, 0), 0, atlas)
	# Compact space width matching reference screenshot ("YOU WILL NEVER DEFEAT ME")
	font.set_glyph_advance(0, 16, 32, Vector2(4.5, 0.0))

	for ch_key in glyph_positions.keys():
		var ch_s: String = str(ch_key)
		var info: Dictionary = glyph_positions[ch_key]
		var gx: float = float(info["x"])
		var gy: float = float(info["y"])
		var gw_f: float = float(info["w"])
		var adv_f: float = float(info["adv"])
		var cp: int = ch_s.unicode_at(0)
		_register_glyph(font, cp, gx, gy, gw_f, adv_f)
		if ch_s >= "A" and ch_s <= "Z":
			_register_glyph(font, ch_s.to_lower().unicode_at(0), gx, gy, gw_f, adv_f)

	return font

static func _register_glyph(font: FontFile, cp: int, gx: float, gy: float, gw: float, adv: float) -> void:
	font.set_glyph_texture_idx(0, Vector2i(16, 0), cp, 0)
	font.set_glyph_uv_rect(0, Vector2i(16, 0), cp, Rect2(gx, gy, gw, 16.0))
	font.set_glyph_offset(0, Vector2i(16, 0), cp, Vector2(0.0, -13.0))
	font.set_glyph_size(0, Vector2i(16, 0), cp, Vector2(gw, 16.0))
	font.set_glyph_advance(0, 16, cp, Vector2(adv, 0.0))

static func make_nine_patch(col: int, row: int, tint: Color = Color.WHITE) -> NinePatchRect:
	var np := NinePatchRect.new()
	var at := AtlasTexture.new()
	at.atlas = AssetCatalog.INTERFACE_TEX
	at.region = Rect2(col * 16, row * 16, 48, 48)
	np.texture = at
	np.patch_margin_left = 10
	np.patch_margin_right = 10
	np.patch_margin_top = 10
	np.patch_margin_bottom = 10
	np.modulate = tint
	np.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return np

static var _btn_styles_cache: Dictionary = {}

static func _get_btn_style(col: int, row: int, tint: Color, pad_x: float = 10.0, pad_y: float = 5.0) -> StyleBoxTexture:
	var key: String = "%d_%d_%s_%d_%d" % [col, row, tint.to_html(true), int(pad_x), int(pad_y)]
	if _btn_styles_cache.has(key):
		return _btn_styles_cache[key] as StyleBoxTexture
	var at := AtlasTexture.new()
	at.atlas = AssetCatalog.INTERFACE_TEX
	at.region = Rect2(col * 16, row * 16, 48, 48)
	at.filter_clip = true
	var sb := StyleBoxTexture.new()
	sb.texture = at
	sb.texture_margin_left = 6
	sb.texture_margin_right = 6
	sb.texture_margin_top = 6
	sb.texture_margin_bottom = 6
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.modulate_color = tint
	_btn_styles_cache[key] = sb
	return sb

static func make_btn_style(reg: AtlasTexture, tint: Color) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = reg
	sb.texture_margin_left = 6
	sb.texture_margin_right = 6
	sb.texture_margin_top = 6
	sb.texture_margin_bottom = 6
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	sb.modulate_color = tint
	return sb

static func style_button(btn: Button, is_primary: bool, font_size: int = 9) -> void:
	# Authentic Kenney Interface 9-slice pixel-art buttons (matching original design)
	var is_mobile: bool = OS.has_feature("android") or OS.has_feature("mobile")
	var pad_x: float = 6.0 if font_size <= 7 else 10.0
	var pad_y: float = 3.0 if font_size <= 7 else 5.0
	var cell: Vector2i = AssetCatalog.UI_BTN_CRIMSON if is_primary else AssetCatalog.UI_PANEL_SLATE
	btn.add_theme_stylebox_override("normal", _get_btn_style(cell.x, cell.y, Color(1.0, 1.0, 1.0, 1.0), pad_x, pad_y))
	if is_mobile:
		btn.add_theme_stylebox_override("hover", _get_btn_style(cell.x, cell.y, Color(1.0, 1.0, 1.0, 1.0), pad_x, pad_y))
		btn.add_theme_stylebox_override("focus", _get_btn_style(cell.x, cell.y, Color(1.0, 1.0, 1.0, 1.0), pad_x, pad_y))
	else:
		btn.add_theme_stylebox_override("hover", _get_btn_style(cell.x, cell.y, Color(1.12, 1.08, 1.02, 1.0), pad_x, pad_y))
		btn.add_theme_stylebox_override("focus", _get_btn_style(cell.x, cell.y, Color(1.10, 1.06, 1.02, 1.0), pad_x, pad_y))
	btn.add_theme_stylebox_override("pressed", _get_btn_style(cell.x, cell.y, Color(0.84, 0.80, 0.86, 1.0), pad_x, pad_y))
	btn.add_theme_stylebox_override("disabled", _get_btn_style(cell.x, cell.y, Color(0.65, 0.62, 0.68, 0.8), pad_x, pad_y))
	var f: FontFile = get_font()
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color("#fff7ec"))
	if is_mobile:
		# Prevent sticky yellow/orange hover or focus text after touching buttons on mobile.
		btn.add_theme_color_override("font_hover_color", Color("#fff7ec"))
		btn.add_theme_color_override("font_focus_color", Color("#fff7ec"))
		btn.add_theme_color_override("font_pressed_color", Color("#fff7ec"))
		btn.add_theme_color_override("font_hover_pressed_color", Color("#fff7ec"))
		btn.focus_mode = Control.FOCUS_NONE
		btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	else:
		btn.add_theme_color_override("font_hover_color", Color("#ffd982"))
		btn.add_theme_color_override("font_focus_color", Color("#ffd982"))
		btn.add_theme_color_override("font_pressed_color", Color("#ffeec2"))
	btn.add_theme_color_override("font_disabled_color", Color("#b8b2c4"))
	btn.remove_theme_color_override("font_outline_color")
	btn.remove_theme_constant_override("outline_size")
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.set_meta("ui_is_primary", is_primary)
	btn.set_meta("ui_font_size", font_size)

static func make_label(text: String, font_size: int = 8, color: Color = Color("#fff7ec")) -> Label:
	var lbl := Label.new()
	lbl.text = text
	var f: FontFile = get_font()
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return lbl

static func get_clean_font(weight: int = 400) -> Font:
	if _clean_fonts.has(weight):
		return _clean_fonts[weight] as Font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["DM Sans", "Inter", "Roboto", "Segoe UI", "Helvetica Neue", "Arial", "sans-serif"])
	sf.font_weight = weight
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	_clean_fonts[weight] = sf
	return sf

static func get_mono_font(weight: int = 400) -> Font:
	if _mono_fonts.has(weight):
		return _mono_fonts[weight] as Font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["JetBrains Mono", "Roboto Mono", "Consolas", "Menlo", "DejaVu Sans Mono", "monospace"])
	sf.font_weight = weight
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	_mono_fonts[weight] = sf
	return sf

static func make_clean_label(text: String, font_size: int = 10, color: Color = Color("#fff7ec"), weight: int = 400, monospace: bool = false) -> Label:
	var lbl := Label.new()
	lbl.text = text
	var f: Font = get_mono_font(weight) if monospace else get_clean_font(weight)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.remove_theme_color_override("font_outline_color")
	lbl.remove_theme_constant_override("outline_size")
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return lbl
