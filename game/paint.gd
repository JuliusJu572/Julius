extends Node2D
## One transparent sheet for the entire flight. Paint never owns gameplay state.
## Map art is rasterized at twice the game scale, even on low-resolution displays.
const FIELD := Vector2i(400, 620)
const SCALE := 2
const SHEET := FIELD * SCALE
# Apply alpha once to the finished sheet. Even a hundred same-colour stamps
# at the same location cannot darken the paper past this value.
const OPACITY := .15
const CACHE_LIMIT := 180
const SIZES := [60, 72, 86, 100]

# Six uneven, low relief silhouettes. Elongated cuts and tapered flecks
# stay distinct from the circular enemies. No rings or dark drying edges.
const BRUSHES := [
	"M7 38C10 31 30 40 17 19Q16 15 27 23C38 29 31 12 39 10Q37 33 53 20Q62 17 53 27Q43 36 67 38C62 44 41 35 51 54Q51 58 39 49C30 43 30 59 24 59Q32 40 12 49Q9 48 17 43Q25 39 7 38Z M10 27L16 28L13 30Z",
	"M8 46Q32 35 12 25C28 32 24 20 32 17C38 28 42 27 55 17Q44 33 66 29Q64 33 55 36Q49 38 60 48C39 38 45 55 38 56Q34 42 21 51Q29 43 8 46Z M45 54L51 58L47 59Z",
	"M7 31Q31 33 23 14C35 29 38 25 47 16Q42 33 63 27C49 40 57 39 62 49C43 39 39 55 30 59Q36 41 13 48Q30 40 7 31Z M8 40L14 39L11 42Z",
	"M9 41Q32 37 15 20Q33 34 40 13C36 28 42 28 64 19Q45 34 60 44C41 36 48 58 42 57Q37 39 18 55Q32 40 9 41Z M24 16L30 20L27 21Z",
	"M6 38Q33 35 13 17Q32 35 35 9Q38 36 53 15Q44 31 66 33Q45 36 58 53Q40 37 37 62Q35 38 16 56Q32 37 6 38Z M53 58L56 56L61 61Z",
	"M9 46C14 39 27 38 20 21Q29 35 40 12C38 29 47 31 59 22Q42 36 64 41C46 47 48 36 38 56Q34 39 18 53Q25 40 9 46Z M11 24L17 27L14 29Z"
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
	var rotation := (idx * 137 + 18) % 360
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 72 72">' % [size, size]
	svg += '<path transform="translate(36,36) rotate(%d) scale(1,.76) translate(-36,-36)" fill="#%s" d="%s"/></svg>' % [rotation,col.to_html(false),BRUSHES[idx]]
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
	# Full-strength interiors replace the old colour. Only antialiased edges
	# mix on the source image. Display opacity is applied after all stamping.
	_sheet.blend_rect(ink, Rect2i(bounds.position - dest, bounds.size), bounds.position)
	_dirty = true
	queue_redraw()


func reset() -> void:
	if _sheet != null: _sheet.fill(Color(0, 0, 0, 0))
	_dirty = true
	queue_redraw()


func draw_fresh(c: Node2D, drops: Array, flecks: Array, now: float) -> void:
	# Mix white into the paint before compositing. Overlapping marks cannot
	# build back up into a full-strength enemy. Leave light, broken edges.
	for drop in drops:
		var age: float = now-drop[3]
		if age>=.30: continue
		var u := smoothstep(0,.18,age)
		var tint: Color = drop[1].lerp(Color.WHITE,.68)
		tint.a = .88*(1-smoothstep(.045,.30,age))
		var p: Vector2 = drop[0]
		var v := Vector2.from_angle(drop[4]*2.4) * float(drop[2]) * (.82+.88*u)
		var n := v.orthogonal()*.64
		c.draw_colored_polygon(PackedVector2Array([p-v,p-v*.20+n*.66,p+v*.12+n*1.26,
			p+v*.31+n*.33,p+v*1.12,p+v*.28-n*.53,p+v*.04-n*1.19,p-v*.42-n*.45]),tint)
	# Slivers travel on the same paths as the old particles. Keep these
	# behind live dots and pickups, and avoid circular particles altogether.
	for fleck in flecks:
		var left: float = fleck.life
		if left<=.11 or left>=.34: continue
		var fade := smoothstep(.11,.30,left)
		var p: Vector2 = fleck.p
		var v: Vector2 = fleck.v.normalized()
		var tint: Color = fleck.c.lerp(Color.WHITE,.42)
		tint.a = .82*fade
		c.draw_line(p,p+v*(2+3.5*fade),tint,.65+.84*fade,true)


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
