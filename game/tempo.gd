extends RefCounted
## Match the cadence of the two formats in seconds, independent of render FPS.
const UNIT := 400.0 / 1242.0
const SMALL := 22 * UNIT
const LARGE := 28 * UNIT
const HOMING_SPEED := 90 * UNIT
# Supply intervals by encounter, grouped in tens.
const BOSS_PERIOD := [
	2.5,4.0,4.0,4.0,3.0,4.0,4.0,4.0,4.0,4.0,
	4.0,4.0,4.0,3.5,3.0,3.0,2.0,3.0,3.0,3.0,
	4.0,4.0,2.0,4.0,4.0,3.0,4.0,4.0,4.0,3.0,
	3.0,4.0,3.0,4.0,4.0,4.0,4.0,4.0,4.0,4.0,
	2.5,2.5,4.0,3.0,3.0,3.0,3.0,3.0,3.0,3.0,1.5]
const WARNING := 1.0
const GROWTH := .6
const PICKUP_SECONDS := 14.0
const CLASSICS := [30, 0, 31, 14, 13, 33, 4, 24, 19, 6, 32]
# Jules' own extras replace the component upgrades in the final tier.
const ROOM_POOL := [32, 9, 0, 30, 33, 5, 19, 31, 24, 6, 13, 8, 14, 4, 18, 3, 16, 1, 2]
const THRESHOLDS := [5,10,20,30,40,50]
const COUNTS := [4,6,8,10,12,15,19]
const BOSS_POOL := [0,1,2,5,14,19,24,30,31,33,34,36,38,39,41,43,44,47,48,49,50,51]


static func grow(u: float) -> float:
	var x := clampf(u, 0, 1) - 1.0
	return 1.0 + x*x*(2.70158*x+1.70158)


static func interval(level: int, seconds: float) -> float:
	if level > 0: return maxf(6, 30 - 2 * (level / 20)) / 60.0
	if seconds < 5.0: return 10.0 / 60.0
	var t := floori(seconds / 5) * 5
	return maxi(2, 11 - t / (20 + t / 20)) / 60.0


static func item_period(level: int) -> float:
	return 4.0 if level == 0 else maxf(3, 5 - .3 * (level / 20))


static func choose_power(a) -> int:
	if a.practice_item >= 0: return a.practice_item
	if a.boss:
		return BOSS_POOL[a.rng.randi_range(0,BOSS_POOL.size()-1)]
	if a.level:
		var tier := THRESHOLDS.bsearch(a.level, false)
		if a.level>=6 and a.rng.randf()<.18:return a.rng.randi_range(36,a.ITEMS.size()-1)
		if a.level < 50 or a.rng.randf() < .8:
			return ROOM_POOL[a.rng.randi_range(0, COUNTS[tier]-1)]
	elif a.content_rng.randf()<.072:
		return 60
	elif a.rng.randf() < .64:
		return CLASSICS[a.rng.randi_range(0,10)]
	if a.rng.randf()<.45:
		var original:int=a.rng.randi_range(36,53)
		if not a.level and preload("res://game/rules.gd").ART_TOOLS and a.content_rng.randf()<.25:
			return a.content_rng.randi_range(54,59)
		return original
	return a.rng.randi_range(0,53)


static func available(a, id: int) -> bool:
	if a.items.size() >= (1 if a.level and not a.boss else 3): return false
	if id in [24,27,60] and a.jet.busy():return false
	if id==60:
		if a.buffs.has(24) or a.buffs.has(27):return false
		for obj in a.items:
			if obj.id in [24,27]:return false
		if a.director.pending:return false
	if id in [24,27] and a.items.any(func(it):return it.id==60):return false
	if id>=54 and id<=59:
		for active in a.buffs:
			if active>=54 and active<=59:return false
		for obj in a.items:
			if obj.id>=54 and obj.id<=59:return false
	if not a.level and a.practice_item<0 and id==21 and (a.boss or a.director.pending or a.director.eta<4.6):return false
	if id in [4,6,13,14,19,24,33] or id>=36:
		if a.buffs.has(id): return false
		for item in a.items:
			if item.id == id: return false
		if id == 4:
			for area in a.pools:
				if area.kind == 4: return false
	return true
