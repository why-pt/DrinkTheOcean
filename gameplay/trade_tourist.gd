extends RefCounted
## Original buyer lineup. Wrapper coordinates: metres, soles at y≈0, front +Z.

const ASSETS: Array[PackedScene] = [
	preload("res://gameplay/buyers/01_Tourist.glb"),
	preload("res://gameplay/buyers/02_Fisher.glb"),
	preload("res://gameplay/buyers/03_Grandma.glb"),
	preload("res://gameplay/buyers/04_Lifter.glb"),
	preload("res://gameplay/buyers/05_Hangover.glb"),
	preload("res://gameplay/buyers/06_Cyclist.glb"),
	preload("res://gameplay/buyers/07_Scientist.glb"),
	preload("res://gameplay/buyers/08_Lifeguard.glb"),
	preload("res://gameplay/buyers/09_Kid.glb"),
	preload("res://gameplay/buyers/10_Bathrobe.glb"),
]
const STYLE_COUNT := 10
const BUYER_IDS := [
	"01_Tourist", "02_Fisher", "03_Grandma", "04_Lifter", "05_Hangover",
	"06_Cyclist", "07_Scientist", "08_Lifeguard", "09_Kid", "10_Bathrobe",
]
const DISPLAY_NAMES := [
	"Турист", "Рыбак", "Бабушка", "Качок", "С похмелья",
	"Велосипедист", "Учёный", "Спасатель", "Ребёнок", "Покупатель в халате",
]

static func make(style: int) -> Node3D:
	var index := posmod(style, STYLE_COUNT)
	var model := Node3D.new()
	model.name = BUYER_IDS[index]
	model.set_meta(&"buyer_id", BUYER_IDS[index])
	model.set_meta(&"style", index)
	var original := ASSETS[index].instantiate() as Node3D
	original.name = &"OriginalBuyer"
	model.add_child(original)
	return model

static func display_name(style: int) -> String:
	return DISPLAY_NAMES[posmod(style, STYLE_COUNT)]
