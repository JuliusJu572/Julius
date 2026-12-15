extends RefCounted
## Published balance values. The game never reads local benchmark reports.
const MIN_PRESSURE := 0.80
const MAX_PRESSURE := 1.12
# Only 4 of 255 rooms passed both paired checks. See docs/balance.md.
const ROOMS := {14: .90, 97: .90, 204: .90, 206: .86}

static func factor(level: int) -> float:
	if level < 1 or level > 255:
		return 1.0
	return clampf(float(ROOMS.get(level, 1.0)), MIN_PRESSURE, MAX_PRESSURE)
