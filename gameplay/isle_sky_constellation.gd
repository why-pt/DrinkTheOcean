extends RefCounted
## Pixel cells describe individual stars, not a font or overlaid text. The
## sky shader projects them at a fixed heading onto the celestial sphere.
const TEXT := "КТО ПРОЧИТАЛ, ТОТ ЛОХ"
const AXIS := Vector3(-.964,.258,.066)
const GRID := Vector2i(81,19)
const GLYPHS := {
	"К":["10001","10010","10100","11000","10100","10010","10001"],
	"Т":["11111","00100","00100","00100","00100","00100","00100"],
	"О":["01110","10001","10001","10001","10001","10001","01110"],
	"П":["11111","10001","10001","10001","10001","10001","10001"],
	"Р":["11110","10001","10001","11110","10000","10000","10000"],
	"Ч":["10001","10001","10001","01111","00001","00001","00001"],
	"И":["10001","10001","10011","10101","11001","10001","10001"],
	"А":["01110","10001","10001","11111","10001","10001","10001"],
	"Л":["00111","01001","01001","01001","01001","10001","10001"],
	"Х":["10001","10001","01010","00100","01010","10001","10001"],
	",":["00000","00000","00000","00000","00000","00110","00100"],
}
static var _texture: ImageTexture

static func texture() -> ImageTexture:
	if is_instance_valid(_texture):
		return _texture
	var img:=Image.create_empty(GRID.x,GRID.y,false,Image.FORMAT_R8)
	img.fill(Color.BLACK)
	var break_at:=TEXT.find(",")
	var lines: Array[String] = [TEXT.left(break_at+1),TEXT.substr(break_at+2)]
	for line in lines.size():
		var words:=lines[line]
		var first:=floori((GRID.x-float(words.length()*6-1))*.5)
		for index in words.length():
			var glyph: Array=GLYPHS.get(words[index],[])
			for y in glyph.size():
				for x in 5:
					if glyph[y][x]!="1":
						continue
					var px:=first+index*6+x
					var py:=1+line*10+y
					var sparkle:=.72+.28*(.5+.5*sin(float(px*71 + py*46)))
					img.set_pixel(px,py,Color(sparkle,sparkle,sparkle))
	_texture=ImageTexture.create_from_image(img)
	return _texture
