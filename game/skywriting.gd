extends RefCounted
## Endless-only, zero-based. Each whole figure drifts as one group.
## The open side alternates and the next set of four reverses the drift.
const Art = preload("res://game/art.gd")
const CENTER := Vector2(200, 112)
const LETTERS := [
	"H.H..III..!",
	"H.H...I...!",
	"HHH...I...!",
	"H.H...I....",
	"H.H..III..!"
]
const LETTER_INKS := {"H": Art.SKY, "I": Art.MINT, "!": Art.RED}
# One lobe, from the upper notch down to the pointed tip.
const HALF_HEART := [
	Vector2(0, -46), Vector2(18, -62), Vector2(40, -72), Vector2(64, -70),
	Vector2(84, -54), Vector2(93, -32), Vector2(92, -8), Vector2(81, 13),
	Vector2(63, 30), Vector2(42, 46), Vector2(21, 62), Vector2(0, 78)
]


static func wave(index: int) -> Array:
	var dots := []
	var motif := posmod(index, 4)
	var drift := 9.0 if motif % 2 == 0 else -9.0
	if posmod(index, 8) >= 4: drift = -drift
	var velocity := Vector2(drift, 94 + motif * 4)
	match motif:
		0:
			for offset: Vector2 in HALF_HEART:
				var tint := Art.PINK if offset.y < 0 else Art.RED
				dots.append([CENTER + offset, velocity, 0, tint])
				if offset.x > 0:
					dots.append([CENTER + Vector2(-offset.x, offset.y), velocity, 0, tint])
		1:
			for row in LETTERS.size():
				for col in LETTERS[row].length():
					var letter: String = LETTERS[row][col]
					if letter == ".": continue
					var offset := Vector2(col - 5, row - 2) * 21.0
					dots.append([CENTER + offset, velocity, 0, LETTER_INKS[letter]])
		2:
			for i in 20:
				var offset := Vector2.from_angle(TAU * i / 20) * 83.0
				dots.append([CENTER + offset, velocity, 0, Art.SUN])
			for x in [-27, 27]:
				dots.append([CENTER + Vector2(x, -24), velocity, 0, Art.VIOLET])
			for i in range(-2, 3):
				var offset := Vector2.DOWN.rotated(i * .53) * 47.0
				dots.append([CENTER + offset, velocity, 0, Art.VIOLET])
		3:
			# Sample both corners and edges so the five points stay legible.
			var corners := PackedVector2Array()
			for i in 10:
				var radius := 88.0 if i % 2 == 0 else 43.0
				corners.append(Vector2.UP.rotated(TAU * i / 10) * radius)
			for i in 10:
				var edge := corners[i].lerp(corners[(i + 1) % 10], .5)
				var tint := Art.SUN if i % 2 == 0 else Art.SKY
				dots.append([CENTER + corners[i], velocity, 0, tint])
				dots.append([CENTER + edge, velocity, 0, Art.SKY])
	return dots
