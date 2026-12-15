extends RefCounted
## Published balance values. The game never reads local benchmark reports.
const MIN_PRESSURE := 0.80
const MAX_PRESSURE := 1.12
# Only publish rooms passing both paired checks. See docs/balance.md.
const ROOMS := {44: .90, 149: .86, 156: .90, 210: .86}

static func factor(level: int) -> float:
	if level < 1 or level > 255:
		return 1.0
	return clampf(float(ROOMS.get(level, 1.0)), MIN_PRESSURE, MAX_PRESSURE)
