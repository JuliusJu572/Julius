extends RefCounted
## Broad phase for stationary flame and frost patches. The original circles
## are still the only narrow-phase test. Retain storage between updates.
const COLS := 15
const ROWS := 22
const SIDE := 32.0
var bins: Array[Array] = []
var used := PackedInt32Array()
var count := 0
var indexed := false
var has_frost := false
var full := []

func _init():
	for i in COLS*ROWS: bins.append([])
	used.resize(COLS*ROWS)

func prepare(pools:Array):
	full=pools
	indexed=pools.size()>8
	has_frost=false
	for i in count: bins[used[i]].clear()
	count=0
	for area in pools:
		if area.kind==9:has_frost=true
		if not indexed:continue
		var p: Vector2 = area.p
		var wiper: bool = area.kind==4
		var radius: float = area.r + (20 if wiper or area.kind==33 else 0)
		var x0=clampi(floori((p.x-radius)/SIDE)+1,0,COLS-1)
		var x1=clampi(floori((p.x+radius)/SIDE)+1,0,COLS-1)
		var y0=0 if wiper else clampi(floori((p.y-radius)/SIDE)+1,0,ROWS-1)
		var y1=ROWS-1 if wiper else clampi(floori((p.y+radius)/SIDE)+1,0,ROWS-1)
		for y in range(y0,y1+1):
			for x in range(x0,x1+1):
				var idx=y*COLS+x
				if bins[idx].is_empty():
					used[count]=idx
					count+=1
				bins[idx].append(area)

func around(p:Vector2)->Array:
	if not indexed:return full
	return bins[clampi(floori(p.y/SIDE)+1,0,ROWS-1)*COLS+clampi(floori(p.x/SIDE)+1,0,COLS-1)]
