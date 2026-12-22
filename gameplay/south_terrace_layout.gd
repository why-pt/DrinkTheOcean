extends RefCounted
const Housing = preload("res://gameplay/isle_housing_layout.gd")
const PAD := Rect2(17.45,24.80,5.55,4.70)
const STREET_TAP := 7
const BRANCH: Array[Vector2] = [Vector2(16.40,40.10),Vector2(18.75,39.27),Vector2(20.05,37.18),Vector2(21.05,34.05),Vector2(21.30,31.0),Vector2(20.60,28.80),Vector2(20.15,27.70)]
const STOPS: Array[Vector2] = [Vector2(19.15,26.99),Vector2(20.18,26.75),Vector2(21.20,26.91)]
const BENCH := Vector2(20.18,25.81)
const BENCH_HALF := Vector2(1.43,.30)
const POSTS: Array[Vector2] = [Vector2(18.57,25.48),Vector2(21.79,25.48),Vector2(18.57,27.24),Vector2(21.79,27.24)]
const WAYMARK := Vector2(18.73,28.13)
const RACK := Vector2(22.40,26.50)
const ROOF := Rect2(18.29,25.16,3.78,2.38)
const SHORE_LOOK := Vector2(20.95,21.5)
const MODEL_ACTION := &"south_terrace"
const REST_SECONDS := 7.5

static func active(rank:int)->bool:
	return rank>0

static func approach(index:int,occupied:int,stand:int)->Dictionary:
	var site := posmod(index,clampi(occupied,1,Housing.SITES.size()))
	var trail := PackedVector2Array()
	for waypoint in range(int(Housing.TAPS[site]),STREET_TAP+1):
		trail.append(Housing.STREET[waypoint])
	for waypoint in range(1,BRANCH.size()):
		trail.append(BRANCH[waypoint])
	trail.append(STOPS[posmod(stand,STOPS.size())])
	var index_at_stop:=trail.size()-1
	for prior in range(index_at_stop-1,-1,-1):
		trail.append(trail[prior])
	trail.append(Housing.home_anchor(site,index))
	return {"points":trail,"stop":index_at_stop}

static func obstacles(rank:int)->Array:
	var out := []
	if not active(rank): return out
	out.append({"center":BENCH,"half":BENCH_HALF,"yaw":0.0,"top":.73})
	out.append({"center":WAYMARK,"half":Vector2(.042,.05),"yaw":0.0,"top":1.47})
	if rank>=2:
		for at:Vector2 in POSTS:
			out.append({"center":at,"half":Vector2(.061,.061),"yaw":0.0,"top":2.20})
		out.append({"center":ROOF.get_center(),"half":ROOF.size*.5,"yaw":0.0,"bottom":2.06,"top":2.25})
	if rank>=7:
		out.append({"center":RACK,"half":Vector2(.35,.76),"yaw":0.0,"top":1.42})
	return out

static func scenery_excluded(at:Vector2,margin:float)->bool:
	if PAD.grow(margin).has_point(at): return true
	for i in range(1,BRANCH.size()):
		if Geometry2D.get_closest_point_to_segment(at,BRANCH[i-1],BRANCH[i]).distance_to(at)<.94+margin:
			return true
	return false
