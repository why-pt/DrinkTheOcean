extends SceneTree
# Isolated model entry point; no live Session, no save reads/writes or renderer.
const H=preload("res://voyage/hazards.gd")
const W=preload("res://resort_wear/wardrobe.gd")
const V=preload("res://voyage/hazard_visual.gd")
const A=preload("res://resort_wear/wardrobe_art.gd")
var checks:=0
var errors:Array[String]=[]

func ck(v:bool,tag:String)->void:
	checks+=1
	if not v: errors.append(tag);push_error(tag)

func frames(s:Dictionary,count:int)->void:
	for i in count:
		H.advance(s,.25,Vector2(float(s.last_x)+1.05,float(s.last_z)),true)

func _initialize()->void:
	var s:=H.initial()
	ck(H.valid(s),"fresh encounter")
	for i in 40:H.advance(s,.25,Vector2.ZERO,false)
	ck(s==H.initial(),"no idle encounter")
	frames(s,16)
	ck(s.phase==H.Phase.WARNING and s.kind==H.Kind.KRAKEN,"first warning")
	ck(H.speed_scale(s)==1.0 and H.hint(s).contains("колокол"),"warning is harmless, counter named")
	var paused:=H.snapshot(s)
	frames(s,3);H.defend(s,&"lamp");ck(s.phase==H.Phase.WARNING,"wrong response harmless")
	H.defend(s,&"bell");ck(s.phase==H.Phase.RETREAT and s.dodged,"bell repels")
	var once:=H.snapshot(s);H.defend(s,&"bell");ck(s==once,"repeat safe")
	H.advance(s,.25,Vector2.ZERO,false);frames(s,16)
	ck(s.kind==H.Kind.LANTERN_JELLY and s.phase==H.Phase.WARNING,"next encounter independent")
	frames(s,20);ck(s.phase==H.Phase.DRAG and H.speed_scale(s)>.4,"miss slows temporarily")
	H.defend(s,&"lamp");ck(s.dodged and H.speed_scale(s)==1.0,"rescue during drag")
	var manual:=H.snapshot(paused)
	for i in 20:
		H.advance(manual,.25,Vector2(float(manual.last_x)+.6,float(manual.last_z)+.45),true)
	ck(manual.phase==H.Phase.RETREAT and manual.dodged,"course alteration avoids")
	frames(paused,20);frames(paused,12);ck(paused.phase==H.Phase.RETREAT and not paused.dodged,"debility expires")
	var mult:=H.snapshot(paused);frames(paused,8);frames(mult,8);ck(paused==mult,"snapshot restores exactly")
	ck(not H.valid({"v":1}) and H.snapshot({"v":1})==H.initial(),"malformed state harmless")
	ck(V!=null and A!=null,"world-art scripts parse")
	var w:=W.initial()
	ck(W.valid(w) and W.restore(null)==w,"old save default")
	ck(not W.valid([7,3,1,0]) and not W.valid([1,1,1,0]),"invalid ownership rejected")
	var req:=W.stamp(w,0)
	ck(W.propose(w,0,1,req,239999,10000).is_empty(),"insufficient")
	var p:=W.propose(w,0,1,req,240000,10000)
	ck(not p.is_empty() and p.wallet==0 and W.chosen(p.row,0)==1,"one purchase")
	ck(W.propose(p.row,0,1,req,999999,10000).is_empty(),"duplicate rejected")
	ck(W.chosen(w,0)==0 and w==W.initial(),"pure purchase no mutation")
	w=W.restore(p.row)
	var second:=W.propose(w,1,2,W.stamp(w,1),550000,10000);w=second.row
	ck(W.visitor_bonus_points(w,true)==15 and W.visitor_bonus_points(w,false)==8,"cap and disconnected seat")
	ck(W.adjusted_rate(160,w,true,1.)==175 and W.adjusted_rate(160,w,true,.96)==168,"no multiplication of adverts; one wash factor")
	ck(W.adjusted_rate(100,W.initial(),false,.96)==96,"dirty station below baseline")
	ck(W.adjusted_rate(125,[7,2,7,2],true,1.)==140,"two cartographers never stack")
	var unequip:=W.propose(w,0,0,W.stamp(w,0),25,10000);ck(unequip.wallet==25,"base equip free")
	var equip:=W.propose(unequip.row,0,1,W.stamp(unequip.row,0),25,10000);ck(equip.wallet==25,"owned equip free")
	ck(W.cards(equip.row,0,0,10000,true).wardrobe_1.button_text=="Надето","wardrobe status")
	ck(W.cards(equip.row,0,0,10000,false).wardrobe_2.button_state=="locked","old host safe")
	print("Voyage/wardrobe rules: ",checks," checks, failures: ",errors)
	quit(0 if errors.is_empty() else 1)

