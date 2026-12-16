extends RefCounted
## Ordinary and boss rooms use the same three independent stamps.
## Old saves keep the first stamp on every room below their furthest exit.
const FINISH := 1
const CLEAN := 2
const COLLECT := 4
const LAST := 255
const ROOM_MASK := FINISH | CLEAN | COLLECT
const MEDAL_MASK := (1 << 30) - 1
const TOTAL_ITEMS := 61
const COMPLETE_CATALOG := (1 << TOTAL_ITEMS) - 1

# Stable indices for the bits stored in flight.json. Append new entries only.
const CATALOG := [
	["离地", "无尽飞行满 15 秒"],
	["掠风", "无尽飞行满 60 秒"],
	["长航", "无尽飞行满 120 秒"],
	["2016", "无尽飞行满 5 分钟"],
	["只靠翅膀", "无尽不拾道具飞满 30 秒"],
	["轮流上场", "无尽用三架飞机各飞满 60 秒"],

	["彩色尾迹", "一次连消 8 个彩点"],
	["烟花大会", "一次连消 24 个彩点"],
	["挥墨成河", "单局消除 100 个彩点"],
	["满载", "单局拾取 10 件道具"],
	["多多益善", "单局收集 40 金币，不含过关奖"],
	["空中画展", "累计消除 1000 个彩点"],

	["第一扇门", "从第 1 关的出口飞出"],
	["别生气", "通过第 5 关"],
	["破涕为笑", "通过第 15 关"],
	["百关来信", "通过第 100 关"],
	["最后一章", "通过第 240 关"],
	["往日晴空", "通过第 255 关"],

	["千钧一发", "普通关开门后 2 秒内离开"],
	["逆风归来", "受击后仍成功过关"],
	["空手而归", "不拾道具通过普通关"],
	["一尘不染", "无伤通过首领关"],
	["速递员", "25 秒内通过首领关"],
	["身无长物", "不拾道具通过首领关"],

	["六角拼图", "拾取 12 种不同道具"],
	["全都试过", "在正式飞行中拾遍 61 种道具"],
	["纸飞机队", "用全部 8 架飞机完成无尽飞行"],
	["三星入手", "在同一关集齐三颗星"],
	["群星闪耀", "集齐一整章的 45 颗星"],
	["最后的秘密", "？？？"],
]


static func target(level: int) -> int:
	if level>0 and preload("res://game/rules.gd").ROOMS:return preload("res://game/routes.gd").ROOMS[level].goal
	return 2 if level % 5 == 0 else mini(6,(20+level/2)/10)


static func _bits(mask: int) -> int:
	var count := 0
	while mask > 0:
		mask &= mask - 1
		count += 1
	return count


static func mask_for(data: Dictionary, level: int) -> int:
	if level < 1 or level > LAST or level > int(data.get("cleared", 0)):
		return 0
	var saved: Dictionary = data.get("room_stars", {})
	return FINISH | (int(saved.get(str(level), 0)) & ROOM_MASK)


static func rating(data: Dictionary, level: int) -> int:
	return _bits(mask_for(data, level))


static func total(data: Dictionary) -> int:
	var count := 0
	for level in range(1, LAST + 1):
		count += rating(data, level)
	return count


static func list_for(data: Dictionary) -> Array:
	var flags := int(data.get("medals", 0))
	var result := []
	for id in CATALOG.size():
		var earned := (flags & (1 << id)) != 0
		var desc: String = CATALOG[id][1]
		if id == 25 and earned and (int(data.get("items",0)) & COMPLETE_CATALOG) != COMPLETE_CATALOG:
			desc = "此前已集齐全部道具"
		if id == 29 and earned:
			desc = "集齐全部 765 颗星"
		result.append({"name": CATALOG[id][0], "desc": desc, "earned": earned})
	return result


static func _mask_for_checks(checks: Array, first_id: int) -> int:
	var flags := 0
	for i in checks.size():
		if checks[i]:
			flags |= 1 << (first_id + i)
	return flags


static func _historical(data: Dictionary) -> int:
	var pilots := 0
	var veterans := 0
	for score in data.best_by:
		if score > 0.0: pilots += 1
		if score >= 60.0: veterans += 1
	var items := _bits(int(data.items) & COMPLETE_CATALOG)
	var flags := _mask_for_checks([
		data.best >= 15.0, data.best >= 60.0, data.best >= 120.0, data.best >= 300.0,
		false, veterans >= 3, data.chain >= 8, data.chain >= 24, false, false,
		false, data.kills >= 1000, data.cleared >= 1, data.cleared >= 5,
		data.cleared >= 15, data.cleared >= 100, data.cleared >= 240,
		data.cleared == LAST,
	], 0)
	flags |= _mask_for_checks([items >= 12, items == TOTAL_ITEMS, pilots == 8], 24)
	if data.room_stars.size() > 0:
		var star_sets := 0
		var chapter_sets := 0
		for level in range(1, data.cleared + 1):
			if mask_for(data, level) == ROOM_MASK:
				star_sets += 1
				chapter_sets += 1
			if level % 15 == 0:
				if chapter_sets == 15: flags |= 1 << 28
				chapter_sets = 0
		if star_sets > 0: flags |= 1 << 27
		if star_sets == LAST: flags |= 1 << 29
	return flags


static func normalise(data: Dictionary) -> void:
	# JSON object keys are strings. Ignore stray rooms and malformed masks.
	var validated := {}
	for level in range(1, data.cleared + 1):
		var key := str(level)
		var value = data.room_stars.get(key, null)
		if value is int or value is float:
			if is_finite(value) and value == int(value) and value >= 1 and value <= ROOM_MASK:
				validated[key] = int(value) | FINISH
	data.room_stars = validated
	data.medals = (maxi(0, int(data.medals)) & MEDAL_MASK) | _historical(data)


## Called after the profile updates its times, chain, collected items and highest room.
## Only successful exits set room stamps. Completing an easier replay never removes a star.
static func record(data: Dictionary, arena, won: bool) -> Array:
	var old := int(data.medals)
	var level: int = arena.level
	var flags := _mask_for_checks([
		arena.kills >= 100, arena.picked_count >= 10, arena.coins >= 40,
	], 8)
	if level == 0:
		if arena.picked_count == 0 and arena.elapsed >= 30.0:
			flags |= 1 << 4
	elif won:
		var mask := mask_for(data, level) | FINISH
		if arena.hits == 0: mask |= CLEAN
		if arena.picked_count >= target(level): mask |= COLLECT
		data.room_stars[str(level)] = mask
		var boss := level % 5 == 0
		flags |= _mask_for_checks([
			not boss and arena.elapsed <= arena.stage.time + 2.0,
			arena.hits > 0,
			not boss and arena.picked_count == 0,
			boss and arena.hits == 0,
			boss and arena.elapsed <= 25.0,
			boss and arena.picked_count == 0,
		], 18)
	data.medals = old | flags | _historical(data)
	var just_earned := []
	for id in CATALOG.size():
		if ((int(data.medals) ^ old) & (1 << id)) != 0:
			just_earned.append(CATALOG[id][0])
	return just_earned
