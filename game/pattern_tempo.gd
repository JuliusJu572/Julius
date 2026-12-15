extends RefCounted
## Apply the same time curve to a complete volley. Curved outlines retain their
## proportions, and the word assembler consumes scaled time only once.
enum Kind { NATIVE, SLOW, FAST, SURGE, BRAKE, HOLD }
const LABELS := ["原速","慢速","快速","突快","突慢","停冲"]
const SPACING := ["宽松","标准","密集"]

static func rate(kind: int, t: float) -> float:
	match kind:
		Kind.SLOW: return .82
		Kind.FAST: return 1.28
		Kind.SURGE: return .68 if t < 1.30 else 1.47
		Kind.BRAKE:
			if t < .87:return 1.38
			if t < 1.22:return .58
			return 1.24
		Kind.HOLD:
			if t < 1.02: return 1.0
			return 0.0 if t < 1.48 else 1.49
	return 1.0

static func warning(kind: int, t: float) -> bool:
	match kind:
		Kind.SURGE: return t >= 1.00 and t < 1.30
		Kind.BRAKE: return t >= .57 and t < 1.22
		Kind.HOLD: return t >= 1.02 and t < 1.48
	return false

# A separate RNG leaves the order of source shapes and sites untouched.
static func roll(random: RandomNumberGenerator, seconds: float) -> Vector2i:
	var pace := random.randi_range(0,99)
	var spacing := random.randi_range(0,99)
	if seconds < 60:
		return Vector2i(Kind.SLOW if pace < 20 else Kind.NATIVE, 0 if spacing < 60 else 1)
	if seconds < 120:
		var kind: int = [Kind.NATIVE,Kind.SLOW,Kind.FAST,Kind.SURGE,Kind.BRAKE][pace/20]
		return Vector2i(kind, 0 if spacing < 30 else (1 if spacing < 85 or kind in [Kind.FAST,Kind.SURGE] else 2))
	# Keep occasional breathing space even during long attempts.
	var late: int = [Kind.NATIVE,Kind.SLOW,Kind.FAST,Kind.SURGE,Kind.BRAKE,Kind.HOLD][mini(5,pace/17)]
	return Vector2i(late, 0 if spacing < 18 else (1 if spacing < 60 else 2))
