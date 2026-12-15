extends RefCounted
## The flight area, its clipping mask and all widgets share one local canvas.
## Controls span y=26..781. Let the empty paper at either end extend beneath
## the system bars before shrinking the game on particularly short screens.
const PAGE := Vector2(400, 800)
const CONTENT := Rect2(0, 16, 400, 768)


static func safe_rect(view: Vector2, screen: Vector2i, safe: Rect2i) -> Rect2:
	# Apple's display insets and Android's cutout insets are physical pixels.
	# Canvas-items expansion rounds the two logical axes independently.
	var full := Rect2(Vector2.ZERO, view)
	if screen.x <= 0 or screen.y <= 0 or not safe.has_area(): return full
	var clipped := safe.intersection(Rect2i(Vector2i.ZERO, screen))
	if not clipped.has_area(): return full
	return Rect2(Vector2(clipped.position) / Vector2(screen) * view,
			Vector2(clipped.size) / Vector2(screen) * view)


# Keep the same 400:620 flight geometry and relative input on every screen.
# Allow the frame to grow on tablets, but cap landscape scaling for readability.
const FLIGHT := Rect2(-6,22,412,754)
static func fit(safe: Rect2, flying := false) -> Transform2D:
	var bounds := FLIGHT if flying else CONTENT
	var ratio := safe.size / bounds.size
	var zoom := minf(ratio.x,ratio.y)
	return Transform2D(0,Vector2.ONE*zoom,0,safe.get_center()-bounds.get_center()*zoom)
