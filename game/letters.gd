extends RefCounted
## Three by five type cut into the paper. A point is an independent enemy.
const PHRASES := [["HELLO","WORLD"],["HELLO","JULIUS"],["RESPECT","CHARLES"],
	["ONE","MORE"],["STAY","COOL"],["KEEP","FLYING"],["NICE","DODGE"],["HI","PILOT"]]
# Each integer is one row, high bit on the left.
const TYPE := {
	"A":[2,5,7,5,5],"B":[6,5,6,5,6],"C":[7,4,4,4,7],"D":[6,5,5,5,6],
	"E":[7,4,6,4,7],"F":[7,4,6,4,4],"G":[7,4,5,5,7],"H":[5,5,7,5,5],
	"I":[7,2,2,2,7],"J":[7,1,1,5,7],"K":[5,5,6,5,5],"L":[4,4,4,4,7],
	"M":[5,7,7,5,5],"N":[5,7,7,7,5],"O":[7,5,5,5,7],"P":[7,5,7,4,4],
	"Q":[7,5,5,7,1],"R":[6,5,6,5,5],"S":[7,4,7,1,7],"T":[7,2,2,2,2],
	"U":[5,5,5,5,7],"V":[5,5,5,5,2],"W":[5,5,7,7,5],"X":[5,5,2,5,5],
	"Y":[5,5,2,2,2],"Z":[7,1,2,4,7]
}

static func pixels(word:String)->PackedVector2Array:
	var points:=PackedVector2Array()
	for i in word.length():
		var rows:Array=TYPE[word[i]]
		for y in 5:
			for x in 3:
				if rows[y]&(4>>x):
					points.append(Vector2(x+4*i-2*word.length()+1,y-2))
	return points


static func spread(word:String)->float:
	return minf(15.5,325./(4*word.length()-2))
