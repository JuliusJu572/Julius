extends RefCounted
## Endless encounters are driven by survival time. No pause, room exits or menu.
## Use a separate random stream so a collected item cannot change the boss order.
const OPENING = [16,3,5,9,2,7,4]
const GROUPS = [[0,16,3,9,5,7,2,4],[6,11,8,10,13,14,12,15],[1,9,12,15,16,13,2,11]]
const INTRO_BOSSES = [3,1,2,16,31,7,21]
var next_visit=75.0
var visits=0
var victories=0
var current=0
var eta=0.0
var breathe=0.0
var pending=0
var rng=RandomNumberGenerator.new()
var deck=[]
var last=-1
var pattern=-1

func setup(run_seed:int):
	rng.seed=run_seed^0x75FC3
	deck=INTRO_BOSSES.duplicate()
	# Introduce each of the other faces once before cycling the whole collection.
	_refill(INTRO_BOSSES)

func _refill(exclude:Array):
	var bag=[]
	for id in range(1,52):
		if id not in exclude:bag.append(id)
	while not bag.is_empty():
		var i=rng.randi_range(0,bag.size()-1)
		if bag[i]==last and bag.size()>1:i=(i+1)%bag.size()
		deck.append(bag.pop_at(i))

func next_pattern(elapsed:float,n:int)->int:
	if n<=OPENING.size():
		pattern=OPENING[n-1]
		return pattern
	var tier=mini(2,int(elapsed/70.0))
	var group=GROUPS[rng.randi_range(0,tier) if n%3==0 else tier]
	var i=rng.randi_range(0,group.size()-1)
	if group[i]==pattern:i=(i+1)%group.size()
	pattern=group[i]
	return pattern

func update(a,dt:float):
	breathe=maxf(0,breathe-dt)
	if a.boss:
		eta-=dt
		if eta<=0:
			a.dismiss_visitor(false)
		return
	if a.elapsed>=next_visit-2.5 and not pending:
		if deck.is_empty():_refill([])
		pending=deck.pop_front()
		a.formation.clear()
		a.warning=0.0
		a.wave_cd=5.5
		a.announce("来访   ·   "+a.Boss.title(pending),2.4)
	if pending and a.elapsed>=next_visit:
		visits+=1
		current=pending
		last=pending
		pending=0
		eta=20.0
		a.start_boss(current,minf(48,26+visits*2))
		# Pick the opposite side if the top entrance overlaps a flight path.
		if a.boss.position.distance_to(a.player)<148:
			a.boss.position=Vector2(200,503)
		a.item_cd=minf(a.item_cd,.8)

func end_visit(elapsed:float,won:bool):
	if won:victories+=1
	eta=0
	breathe=3.5
	current=0
	next_visit=elapsed+maxf(35.0,65.0-visits*4.0)
