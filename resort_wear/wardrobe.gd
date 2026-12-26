extends RefCounted
## Compact optional world field: [owned0, worn0, owned1, worn1].
## Bought per crew seat, starting clothing is free; only the strongest PRESENT
## outfit increases the clock for vacant sales slots. Never changes the price.
const KEY:="_crew_wardrobe_v1"
const PRICES:=[0,24,55]
const BONUS:=[0,8,15]
const TITLES:=["Островитянин","Матрос на выходном","Картограф бухты"]
const DESCRIPTION:=["Привычная одежда. Без бонуса.","Морской воротник и белая бескозырка.","Охристый жилет, брошка-компас и полевая шляпа."]
const ITEMS:=["wardrobe_0","wardrobe_1","wardrobe_2"]
const MAX_BONUS_POINTS:=15

static func initial() -> Array:
	return [1,0,1,0]

static func valid(raw:Variant) -> bool:
	if not raw is Array or raw.size()!=4: return false
	for seat in 2:
		var mask:Variant=raw[seat*2]; var active:Variant=raw[seat*2+1]
		if not mask is int or not active is int or mask<1 or mask>7 or (mask&1)==0 or active<0 or active>2 or (mask&(1<<active))==0:return false
	return true

static func restore(raw:Variant) -> Array:
	return raw.duplicate() if valid(raw) else initial()

static func chosen(row:Array,seat:int) -> int:
	return int(row[seat*2+1]) if seat in [0,1] and valid(row) else 0

static func stamp(row:Array,seat:int)->int:
	return int(row[2*seat])*4+int(row[2*seat+1])

static func propose(row:Array, seat:int, id:int, expected:int, wallet:int, parts:int)->Dictionary:
	if not valid(row) or not seat in [0,1] or id<0 or id>=TITLES.size() or parts<=0 or parts>100000 or wallet<0:return {}
	if expected!=stamp(row,seat) or id==chosen(row,seat): return {}
	var cost:=0 if (int(row[2*seat])&(1<<id))!=0 else int(PRICES[id])*parts
	if wallet<cost: return {}
	var changed:=row.duplicate(); changed[2*seat]=int(row[2*seat])|(1<<id); changed[2*seat+1]=id
	return {"row":changed,"wallet":wallet-cost}

static func visitor_bonus_points(row:Array,guest_present:bool)->int:
	var best:=int(BONUS[chosen(row,0)])
	if guest_present: best=maxi(best,int(BONUS[chosen(row,1)]))
	return clampi(best,0,MAX_BONUS_POINTS)

# Percentage points, not a multiplier on other improvements; strongest present costume only.
static func adjusted_rate(base:int,row:Array,guest_present:bool,cleanliness:float)->int:
	var clean:=clampf(cleanliness,0.96,1.0) if is_finite(cleanliness) else 1.0
	return roundi((base+visitor_bonus_points(row,guest_present))*clean)

static func cards(row:Array,seat:int,wallet:int,parts:int,available:bool)->Dictionary:
	var out:={}
	for id in 3:
		var own:bool=(int(row[seat*2])&(1<<id))!=0
		var active:=chosen(row,seat)==id
		var enough:=wallet>=int(PRICES[id])*parts
		var state:="locked" if not available else ("bought" if active else ("available" if own or enough else "insufficient"))
		var action:="Нет у хоста" if not available else ("Надето" if active else ("Надеть" if own else ("Купить и надеть · %d жет."%PRICES[id] if enough else "Не хватает жетонов")))
		out[ITEMS[id]]={"button_state":state,"button_text":action,"gain":"Темп прихода покупателей: +%d п.п."%BONUS[id],"level":stamp(row,seat),"description":DESCRIPTION[id]}
	return out

