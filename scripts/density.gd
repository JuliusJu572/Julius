extends SceneTree
## Each seed runs once with a replenished shield (equal length samples),
## then once with normal collisions. JSON rows preserve raw half-second counts.
const Pilot=preload("res://scripts/pilot.gd")
const Arena=preload("res://game/arena.gd")
const Profile=preload("res://game/profile.gd")
func _initialize():
	main.call_deferred()
func main():
	var report=[]
	var total=[0,0,0,0]
	var samples=[0,0,0,0]
	for rs in [127,416,943,2827,221,911,1209,1149]:
		for hit_test in [false,true]:
			var a=Arena.new()
			root.add_child(a)
			a.setup(0,0,{"seed":rs},Profile.new().data)
			a.paint.enabled=false
			var pilot=Pilot.new()
			var finger=Pilot.HOME
			var bins=[[],[],[],[]]
			var warnings=[[],[],[],[]]

			a.begin_drag(finger)
			for tick in 90*60:
				if not hit_test and a.shield<1:a.shield=1
				if tick%Pilot.REACTION==0:pilot.wish=pilot._choose(a)
				pilot.velocity=pilot.velocity.move_toward(pilot.wish,Pilot.ACCELERATION*Pilot.STEP)
				var delta=pilot.velocity*Pilot.STEP/a.sensitivity
				if not Rect2(0,0,400,620).has_point(finger+delta):
					a.end_drag()
					finger=Pilot.HOME
					a.begin_drag(finger)
				finger+=delta
				a.drag_to(finger,delta)
				a.step(Pilot.STEP)
				if tick%30==0:
					var count=0
					var warm=0
					for dot in a.dots:
						if Rect2(0,0,400,620).has_point(dot.p):
							count+=1
							if dot.warm>0:warm+=1
					var bin=0 if tick<900 else (1 if tick<2700 else (2 if tick<4500 else 3))
					bins[bin].append(count)
					warnings[bin].append(warm)
					if not hit_test:
						total[bin]+=count
						samples[bin]+=1
				if a.done:break
			report.append({"seed":rs,"real":hit_test,"life":a.elapsed,"kills":a.kills,"hits":a.hits,"counts":bins,"warming":warnings})
			a.free()
	for i in 4:
		print(["0–15","15–45","45–75","75–90"][i],"s (protected), mean %.1f, n=%d"%[float(total[i])/samples[i],samples[i]])
	print(JSON.stringify(report))
	quit()
