extends Node2D
## One transparent sheet for the entire flight. Paint never owns gameplay state.
## Map art is rasterized at twice the game scale, even on low-resolution displays.
const FIELD := Vector2i(400, 620)
const SCALE := 2
const SHEET := FIELD * SCALE
const OPACITY := 0.52
const CACHE_LIMIT := 180
const SIZES := [62, 76, 92, 108]

# Each brush has a wet, rounded contour and its own spray. The same pigment is
# used throughout. The double stroke gives the impression of a drying edge.
const BRUSHES := [
	# Six rounded lobes and an escaping jet.
	["M23 30C17 28 14 21 19 20C24 18 24 26 30 23C36 20 28 11 34 9C40 7 37 20 42 22C48 25 48 17 53 20C58 24 46 28 50 33C53 38 64 32 62 39C61 45 52 38 48 43C45 47 55 54 49 57C42 60 46 48 37 49C29 49 32 61 26 59C19 57 28 48 24 44C20 39 10 47 10 40C10 33 24 39 23 30Z",
	"<circle cx='9' cy='28' r='2.6'/><circle cx='14' cy='31' r='1.1'/><ellipse cx='55' cy='52' rx='1.7' ry='2.3'/><circle cx='45' cy='10' r='1.4'/>"],
	# A comet-shaped smear, with a narrow neck leading to a second pool.
	["M26 26C33 20 43 24 47 30C52 37 54 35 59 34C68 33 66 43 59 42C51 39 49 42 46 46C41 52 31 52 26 46C20 40 16 46 14 42C12 38 21 38 20 34C19 25 10 27 11 21C12 16 19 18 20 22C21 27 22 30 26 26Z",
	"<circle cx='8' cy='14' r='1.4'/><circle cx='32' cy='13' r='2.6'/><ellipse cx='42' cy='58' rx='2.3' ry='3.7'/><circle cx='46' cy='65' r='1.1'/><circle cx='21' cy='54' r='1.2'/>"],
	# Heavy rounded five-point splash.
	["M29 23C31 23 31 18 33 13C35 8 41 11 41 17C41 25 47 27 54 24C64 21 65 30 57 33C48 37 47 41 52 47C60 57 49 60 44 54C38 45 33 47 28 54C22 63 15 57 20 50C24 44 27 38 17 36C6 34 9 24 17 26C22 27 25 26 29 23Z",
	"<ellipse cx='24' cy='17' rx='1.6' ry='2.1'/><circle cx='50' cy='13' r='2.7'/><circle cx='62' cy='44' r='1.8'/><circle cx='27' cy='61' r='1.4'/><circle cx='11' cy='45' r='2.1'/>"],
	# A small cluster of overlapping drops.
	["M22 35C17 30 20 23 26 23C31 23 29 16 35 15C42 14 39 23 45 22C55 21 58 31 52 36C47 40 58 42 55 48C51 54 46 49 41 50C33 51 37 57 31 58C25 59 28 51 23 50C15 48 14 41 22 35Z",
	"<circle cx='13' cy='28' r='3'/><circle cx='16' cy='21' r='1'/><circle cx='39' cy='9' r='1.6'/><circle cx='58' cy='20' r='2.1'/><circle cx='44' cy='58' r='3.1'/><circle cx='40' cy='64' r='1.3'/>"],
	# A starburst and a short shower of flecks.
	["M35 12C38 8 39 25 43 25C47 25 53 16 55 20C57 24 47 29 51 32C56 36 65 34 63 38C61 43 50 37 49 44C48 47 57 53 53 56C49 59 45 47 40 50C36 53 37 67 33 62C31 58 34 49 27 49C24 49 16 56 15 52C14 48 26 43 21 39C18 37 5 38 9 33C12 30 25 35 24 29C22 24 13 15 19 16C24 17 26 26 31 25C34 24 33 14 35 12Z",
	"<circle cx='14' cy='12' r='1.9'/><circle cx='10' cy='46' r='1.3'/><circle cx='59' cy='18' r='1.7'/><circle cx='47' cy='59' r='2.3'/>"],
	# Two spreading pools joined by a thin spill.
	["M21 29C28 27 24 20 30 18C37 16 39 24 41 27C45 33 51 31 54 25C59 16 69 28 61 32C53 35 50 34 48 40C46 46 52 52 46 53C42 54 41 46 33 48C25 50 23 45 19 50C12 58 5 50 10 45C14 42 20 47 21 40C21 36 14 32 21 29Z",
	"<circle cx='21' cy='22' r='1.6'/><circle cx='50' cy='17' r='2.6'/><ellipse cx='60' cy='43' rx='1.9' ry='1.6'/><circle cx='39' cy='62' r='1.4'/><circle cx='31' cy='56' r='2.1'/>"]
]

var enabled := true
var _sheet: Image
var _texture: ImageTexture
var _dirty := false
static var _brushes := {}


static func _base(idx: int, col: Color, size: int) -> Image:
	# One cached raster per pigment, size and contour. Native flips on a
	# small copy are far cheaper than parsing SVG in the middle of a combo.
	var key := (col.to_rgba32() << 10) | (size << 3) | idx
	if _brushes.has(key):
		return _brushes[key]
	var brush: Array = BRUSHES[idx]
	var rotation := (idx * 137) % 360
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 72 72">' % [size, size]
	svg += '<g transform="rotate(%d,36,36)" fill="#%s">' % [rotation, col.to_html(false)]
	svg += '<path d="%s" fill-opacity=".77" stroke="#%s" stroke-opacity=".48" stroke-width="1.35"/>' % [brush[0], col.to_html(false)]
	svg += '<g fill-opacity=".89">%s</g></g></svg>' % brush[1]
	var ink := Image.new()
	var err := ink.load_svg_from_string(svg)
	if err != OK:
		push_error("Could not rasterize brush %d (%s)" % [idx, error_string(err)])
		return null
	if _brushes.size() >= CACHE_LIMIT:
		_brushes.erase(_brushes.keys()[0])
	_brushes[key] = ink
	return ink


static func _stamp(radius: float, col: Color, seed_value: int) -> Image:
	var size: int = SIZES[clampi(roundi((radius - 4.8) / 1.65), 0, SIZES.size() - 1)]
	var variation := posmod(seed_value ^ (seed_value >> 5), BRUSHES.size() * 8)
	var base := _base(variation % BRUSHES.size(), col, size)
	if base == null: return null
	var flip := variation / BRUSHES.size()
	if flip == 0: return base
	var ink := base.get_region(Rect2i(Vector2i.ZERO, base.get_size()))
	if flip & 1: ink.flip_x()
	if flip & 2: ink.flip_y()
	if flip & 4: ink.rotate_90(CLOCKWISE)
	return ink


func stain(p: Vector2, r: float, col: Color, seed_value: int) -> void:
	if not enabled or r <= 0.0 or col.a <= 0.0: return
	var ink := _stamp(r, col, seed_value)
	if ink == null: return
	var dest := Vector2i((p * SCALE).round()) - ink.get_size() / 2
	var bounds := Rect2i(dest, ink.get_size()).intersection(Rect2i(Vector2i.ZERO, SHEET))
	if not bounds.has_area(): return
	if _sheet == null:
		_sheet = Image.create_empty(SHEET.x, SHEET.y, false, Image.FORMAT_RGBA8)
	_sheet.blend_rect(ink, Rect2i(bounds.position - dest, bounds.size), bounds.position)
	_dirty = true
	queue_redraw()


func reset() -> void:
	if _sheet != null: _sheet.fill(Color(0, 0, 0, 0))
	_dirty = true
	queue_redraw()


func _draw() -> void:
	if _sheet == null or DisplayServer.get_name() == "headless": return
	# CanvasItem merges queue_redraw requests. Even a full-screen clear uploads once.
	if _texture == null:
		_texture = ImageTexture.create_from_image(_sheet)
	elif _dirty:
		_texture.update(_sheet)
	_dirty = false
	draw_texture_rect(_texture, Rect2(Vector2.ZERO, FIELD), false, Color(1, 1, 1, OPACITY))


func image_copy() -> Image:
	# Gallery copies are rare. Match the on-screen opacity without reading the GPU.
	if _sheet == null: return Image.create_empty(SHEET.x, SHEET.y, false, Image.FORMAT_RGBA8)
	var pixels := _sheet.get_data()
	for i in range(3, pixels.size(), 4):
		if pixels[i] != 0: pixels[i] = roundi(pixels[i] * OPACITY)
	return Image.create_from_data(SHEET.x, SHEET.y, false, Image.FORMAT_RGBA8, pixels)
