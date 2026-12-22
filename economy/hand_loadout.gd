extends RefCounted
## Quick access only; never owns or charges for tools. The GameSession keeps
## the pre-existing gear mask and scoop_equipped as the last vessel in use.
const Gear = preload("res://economy/isle_scoop_gear.gd")
const SLOTS := 5
const BASE_ITEM := 1
const COMPASS := -1
const EMPTY := 0
const WIDTH := SLOTS + 1
const WIRE := "_hands_v1"
var row := [BASE_ITEM, EMPTY, EMPTY, EMPTY, EMPTY]
var active := 1
var last_binding_revision := 0 # server only, input cannot target a reassigned slot
var revision := 0 # demand precondition, reset on new session, never saved

static func owns(mask:int, tier:int, item:int)->bool:
	return item>=1 and item<=4 and Gear.can_equip(mask,tier,item-1)
static func from_legacy(mask:int, tier:int, kit:int):
	var h = new()
	for item in range(2,5):
		if owns(mask,tier,item): h.add_owned(item)
	var old_kit := Gear.normalize_equipped(mask,tier,kit)
	h.active=h.row.find(old_kit+1)+1
	return h
func add_owned(item:int)->void:
	var hole := row.find(EMPTY)
	if item>=1 and item<=4 and not row.has(item) and hole>=0:
		row[hole]=item
func select_slot(index:int, held:int, cargo:int)->bool:
	if index<0 or index>SLOTS or active==index: return false
	if index!=0 and (row[index-1]==EMPTY or (cargo!=0 and row[index-1]!=held+1)):
		return false
	active=index
	return true
func assign(index:int, item:int, held:int, mask:int, tier:int, cargo:int)->bool:
	if cargo!=0 or index<1 or index>SLOTS or item<0 or item>4: return false
	if item!=EMPTY and not owns(mask,tier,item): return false
	var current:int=row[index-1]
	if current==item: return false
	var old:=row.find(item) if item!=EMPTY else -1
	if current==BASE_ITEM and old<0: return false # keep the one base vessel
	if old>=0: row[old]=current
	row[index-1]=item
	if active!=0:
		var retained:=row.find(held+1)
		active=(retained if retained>=0 else row.find(BASE_ITEM))+1
	return true
func packed()->PackedByteArray:
	var out:=PackedByteArray([active])
	for item in row: out.append(int(item))
	return out
static func pack(hands:Array)->PackedByteArray:
	var out:PackedByteArray=hands[0].packed()
	out.append_array(hands[1].packed())
	return out
static func validate(data:Variant, masks:Array, tiers:Array, equipped:Array)->bool:
	if not data is PackedByteArray or data.size()!=WIDTH*2 or masks.size()!=2 or tiers.size()!=2 or equipped.size()!=2:return false
	for i in 2:
		var off:=WIDTH*i
		var sel:int=data[off]
		if sel>SLOTS:return false
		var seen:=0
		for j in range(1,WIDTH):
			var item:int=data[off+j]
			if item==EMPTY: continue
			if not owns(masks[i],tiers[i],item) or (seen & (1<<item))!=0:return false
			seen|=1<<item
		if not (seen & (1<<BASE_ITEM)) or not (seen & (1<<(int(equipped[i])+1))):return false
		if sel!=0 and data[off+sel]!=int(equipped[i])+1:return false
	return true
static func unpack(data:PackedByteArray)->Array:
	var result := []
	for i in 2:
		var h = new()
		h.active=data[i*WIDTH]
		for j in SLOTS:h.row[j]=int(data[i*WIDTH+1+j])
		result.append(h)
	return result
