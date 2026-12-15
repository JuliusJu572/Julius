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


static func fit(safe: Rect2) -> Transform2D:
	var ratio := safe.size / CONTENT.size
	var zoom := minf(1.0, minf(ratio.x, ratio.y))
	return Transform2D(0, Vector2.ONE * zoom, 0, safe.get_center() - PAGE * (.5 * zoom))
