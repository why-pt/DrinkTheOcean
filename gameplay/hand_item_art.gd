extends RefCounted
## Compact vector prints on dark enamel. Keys 1–5 reference ITEM ids, not slots.
## A rig upgrade gets its own profile; selection and ownership live in Session.
const Rules=preload("res://economy/trade_rules.gd")
const Gear=preload("res://economy/isle_scoop_gear.gd")
const ART:={
	"coconut":'<path d="M5 16q2 15 11 15t11-15" fill="#ad7650"/><ellipse cx="16" cy="16" rx="11" ry="5" fill="#fff1cd"/><ellipse cx="16" cy="16" rx="8" ry="3" fill="#63a99c"/><path d="M9 22l3 4m2-2 1 4"/>',
	"bucket":'<path d="M7 12q0-9 9-9t9 9" fill="none"/><path d="M5 13h22l-4 16H9z" fill="#75ada3"/><path d="M6 17h20m-15 4 1 4"/>',
	"can":'<path d="M11 10V6h8v4m3-1V5h5v5" fill="none"/><path d="M8 11h13l6 4v13H6V14z" fill="#82aca1"/><path d="m10 15 11 10m0-10-11 10"/>',
	"field":'<rect x="7" y="7" width="18" height="22" rx="6" fill="#cf8655"/><path d="M12 8V4h8v4m-9 4v13m10-13v13"/><path d="M15 14h3v9h-3z" fill="#70cbbb"/>',
	"boot":'<path d="M12 5h11l-2 12 4 4 4 2-1 5H5l1-7 6-2z" fill="#ce945d"/><path d="M13 8h9M6 25h21m-12-9 4-2"/>',
	"samovar":'<path d="M9 11h14l-2 12-5 3-5-3z" fill="#d49d50"/><path d="M8 10h16m-12-3h8m-4-1V3m-4 23-2 3h12l-2-3m3-11h4v-3m-18 2H5v5h5"/>',
	"barrel":'<path d="M7 8q9-4 17 0l1 14q-9 5-18 0z" fill="#b48762"/><path d="M7 11h17M7 20h17m-11-9v9m6-9v9"/><circle cx="10" cy="27" r="2"/><circle cx="23" cy="27" r="2"/>',
	"bus":'<rect x="4" y="10" width="24" height="15" rx="4" fill="#82a4a8"/><path d="M6 14h20m-6-4V6H9v4m2 9h10"/><circle cx="9" cy="26" r="2"/><circle cx="23" cy="26" r="2"/>',
	"pack":'<rect x="9" y="7" width="14" height="21" rx="5" fill="#c17d54"/><path d="M12 8V4h8v4m-9 7h10m-9 5h8M8 11Q2 14 6 25m18-14q6 4 3 12"/>',
	"truck":'<path d="M3 11q0-5 5-5h10q4 0 4 5v9H3z" fill="#91ae9c"/><path d="M22 14h4l4 5v5H3v-4h19z" fill="#c18d59"/><circle cx="9" cy="26" r="2"/><circle cx="24" cy="26" r="2"/>',
	"ladle":'<path d="m18 18 10-12 2 2-11 13" fill="#c3925b"/><path d="M4 19h17l-2 7q-2 3-7 3t-7-4z" fill="#87b4ac"/><path d="M7 22h4"/>',
	"hose":'<path d="M4 9h12q9 0 9 8v3q0 7-6 7t-6-6v-2" stroke="#7fc6b2" stroke-width="4" fill="none"/><path d="M3 7h5v5H3zm8 10h5v4h-5z" fill="#d09c56"/>',
	"bag":'<path d="M10 7h12l-1 7 6 10-2 5H7l-2-5 6-10z" fill="#7fa999"/><path d="M10 10h12m-12 12 4 1 4-2 4 1"/>',
	"compass":'<path d="M13 5q0-4 3-4t3 4" fill="none"/><circle cx="16" cy="18" r="12" fill="#ba9350"/><circle cx="16" cy="18" r="9" fill="#254e55"/><path d="m21 10-3 10-7 6 3-10z" fill="#f3dfb2"/><path d="m21 10-3 10-4-4z" fill="#e98269" stroke="none"/>'
}
const TIERS:=["coconut","bucket","can","field","boot","samovar","barrel","bus","pack","truck"]
const MODS:={2:"ladle",3:"hose",4:"bag"}
static var textures:Dictionary={}
static func title(id:int,tier:int,compass:=false)->String:
	if compass:return "Карманный компас"
	if id==1:return Rules.TOOL_NAMES[clampi(tier,0,Rules.TOOL_NAMES.size()-1)]
	if id>=2 and id<=4:return Gear.NAMES[id-1]
	return "Пустая ячейка"
static func texture(id:int,tier:int,compass:=false)->Texture2D:
	var key: String = "compass" if compass else (TIERS[clampi(tier,0,TIERS.size()-1)] if id==1 else MODS.get(id,""))
	if key.is_empty():return null
	if not textures.has(key):
		var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g stroke="#f1dfb6" stroke-width="1.45" stroke-linecap="round" stroke-linejoin="round" fill="none">'+String(ART[key])+'</g></svg>'
		var image:=Image.new()
		if image.load_svg_from_string(svg,3.0)!=OK:return null
		image.generate_mipmaps()
		textures[key]=ImageTexture.create_from_image(image)
	return textures[key]
