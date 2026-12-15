extends SceneTree
## Independent sensitivity check. Only the time between steering decisions
## changes. No room data, safety flags or published calibration are edited.
const Pilot=preload("res://scripts/pilot.gd")
const SEEDS=[127,416,943,2827,7101,7102,7103,7104,7105,7106,7107,7108,7109,7110,7111,7112]
func _initialize():
	run.call_deferred()

func run():
	var pilot=Pilot.new()
	var results=[]
	for frames in [10,5]:
		var cleared=0
		for value in SEEDS:
			var trial=pilot.fly(root,255,value,1.0,180,frames)
			trial.decision_frames=frames
			results.append(trial)
			if trial.won:cleared+=1
		print("Stage 255, decision every %d frames, %d/%d clears."%[frames,cleared,SEEDS.size()])
	print(JSON.stringify(results))
	quit()
