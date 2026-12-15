extends RefCounted
## Single source for the menu and the platform launch artwork.
const LOGO = [
	"00111 10001 10000 111 10001 01111",
	"00010 10001 10000 010 10001 10000",
	"00010 10001 10000 010 10001 10000",
	"00010 10001 10000 010 10001 01110",
	"00010 10001 10000 010 10001 00001",
	"10010 10001 10000 010 10001 00001",
	"01100 01110 11111 111 01110 11110"
]
const CONFETTI=[Color("ef2856"),Color("277be3"),Color("13b777"),Color("ffb708"),Color("935ee5"),Color("ff6d22"),Color("283963")]

static func draw_on(canvas):
	for row in LOGO.size():
		for j in LOGO[row].length():
			if LOGO[row][j]!="1":continue
			canvas.disk(Vector2(200+(j-16)*9.4,384+row*9.4),4.13,CONFETTI[(j*13+row*29+j*row*3)%7])
