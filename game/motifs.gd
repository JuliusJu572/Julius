extends RefCounted
## Third page of the practice book. Each vertex is a real shot from the source.
## Distances below are speeds. A moving contour is a family of straight rays.
static func vectors(index:int, wave:int, delta:int, down:float)->PackedVector2Array:
	var points:=PackedVector2Array()
	match index:
		0: # Five fronts. The last can catch the first after leaving the source.
			var side:=3+delta
			for j in range(-side,side+1):
				var tilt:=sin((wave/5)*1.9)*.43
				points.append(Vector2(0,down*(132+wave%5*20)).rotated(tilt+j*.76/side))
		1: # A folding fan with a moving slit.
			var side:=7+2*delta
			for j in range(-side,side+1):
				if j==0:continue
				points.append(Vector2(0,down*178).rotated(.65*sin(wave*.86)+j*1.02/side))
		2: # Two open crescents, reversed every other wave.
			var size:=14+delta*4
			for side in [-1,1]:
				for j in size:
					var t:=lerpf(-1.33,1.33,float(j)/(size-1))
					points.append(Vector2(side*(49+93*cos(t)),128*sin(t)).rotated(wave*PI*.5))
		3: # Keep both threads clear at the crossing.
			var size:=22+delta*4
			for j in 2*size:
				var t:float=(j+.5)*PI/size
				points.append(Vector2(177*sin(t),82*sin(2*t)).rotated(wave*.61))
		4:
			var corners:=[Vector2(-119,66),Vector2(-90,141),Vector2(-42,95),Vector2(0,177),
				Vector2(42,95),Vector2(90,141),Vector2(119,66)]
			var steps:=4+delta
			for j in 6*steps+1:
				var k:=mini(5,j/steps)
				var v:Vector2=corners[k].lerp(corners[k+1],float(j-k*steps)/steps)
				points.append(Vector2(v.x,v.y*down).rotated(.26*sin(wave*1.6)))
		5: # Six branched spokes with a clear center.
			for j in 6:
				var axis:=Vector2.RIGHT.rotated(wave*PI/6+j*TAU/6)
				for k in 4+delta:points.append(axis*lerpf(54,177,float(k)/(3+delta)))
				for side in [-1,1]:points.append(axis*128+axis.orthogonal()*(side*41))
		6: # A slanted lightning fold.
			var corners:=[Vector2(-86,59),Vector2(33,90),Vector2(-23,121),Vector2(84,170)]
			var steps:=6+delta*2
			for j in 3*steps+1:
				var k:=mini(2,j/steps)
				var v:Vector2=corners[k].lerp(corners[k+1],float(j-k*steps)/steps)
				points.append(v*Vector2(1 if wave%2==0 else -1,down))
		7:
			var size:=21+delta*4
			for side in [-1,1]:
				for j in size:
					var t:=lerpf(-2.5,2.5,float(j)/(size-1))
					var v:=Vector2(side*(85+76*cos(t)),76*sin(t))
					points.append(v.rotated(.71*wave))
		8:
			var size:=22+delta*4
			var angle:=.55*sin(wave*1.6)+PI*(wave%2)
			for j in size:
				var t:=j*TAU/size
				points.append(Vector2(32+124*cos(t),70*sin(t)).rotated(angle))
			for side in [-1,1]:
				for k in 4+delta:
					points.append(Vector2(-92-(k+1)*16,side*(k+1)*12).rotated(angle))
		9:
			var reach:=3+delta
			for lane in range(-1,2):
				for k in range(-reach,reach+1):
					var x:=float(k)/reach
					points.append(Vector2(lane*85+x*31,down*(160-absf(x)*38-absf(lane)*39)).rotated(.17*sin(wave*1.2)))
	return points
