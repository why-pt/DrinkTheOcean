extends RefCounted
## First shore stage. OceanVolume keeps exact intake accounting; this only
## derives one surface elevation for the playable coast from that pair.
const Ocean=preload("res://economy/ocean_volume.gd")
const FULL_SURFACE := -0.245
const SHEET_LIFT := 0.045
const LOCAL_MAX_DROP := 0.24
const WORLD_MAX_DROP := 0.35
const MAX_DROP := LOCAL_MAX_DROP+WORLD_MAX_DROP
const LOW_TIDE_MM := -165
const HIGH_TIDE_RESERVE_MM := 120
# Local scale is an authored shoreline progression, NOT a global sea-height
# conversion. At a full ledger the current first stage is capped at .59 m;
# actual disappearance of the ocean needs new terrain and routes.
const LOCAL_ML: Array[int] = [0,20_000,120_000,1_000_000,20_000_000,1_000_000_000,100_000_000_000,Ocean.ML_PER_KM3]
const LOCAL_METRES: Array[float] = [0.0,.003,.025,.071,.138,.187,.219,LOCAL_MAX_DROP]

static func drawdown_m(used_km3:int,used_ml:int)->float:
	var whole:=clampi(used_km3,0,Ocean.TOTAL_KM3)
	var ml:=clampi(used_ml,0,Ocean.ML_PER_KM3)
	var local:=LOCAL_MAX_DROP if whole>0 else _local_m(ml)
	# F can return inaccessible guest cargo only when the exact reserve is
	# already nearly exhausted. The last km³ is flat at this stage ceiling:
	# an exact accounting refund never re-floods the developed shoreline.
	var fraction:=clampf((float(whole)+float(ml)/float(Ocean.ML_PER_KM3))/float(Ocean.TOTAL_KM3-1),0.,1.)
	return clampf(local+WORLD_MAX_DROP*fraction,0.,MAX_DROP)

static func _local_m(ml:int)->float:
	for i in LOCAL_ML.size()-1:
		if ml>LOCAL_ML[i+1]:continue
		var bottom:=float(LOCAL_ML[i])
		var top:=float(LOCAL_ML[i+1])
		var amount:=float(ml)
		var t:=amount/top if bottom==0.0 else log(amount/bottom)/log(top/bottom)
		# Fade smoothly into every scale so a milestone doesn't snap the line.
		return lerpf(LOCAL_METRES[i],LOCAL_METRES[i+1],smoothstep(0.0,1.0,clampf(t,0.0,1.0)))
	return LOCAL_MAX_DROP

static func surface_y(used_km3:int,used_ml:int,tide_mm:int)->float:
	return FULL_SURFACE-drawdown_m(used_km3,used_ml)+float(clampi(tide_mm,LOW_TIDE_MM,HIGH_TIDE_RESERVE_MM))*.001

static func legacy_preview_surface_y(remaining:int,total:int,tide:float)->float:
	# Historic art/regression fixtures sometimes pass a normalized demo
	# amount instead of a Session. Live trade always passes the exact level.
	return FULL_SURFACE-MAX_DROP*(1.0-clampf(float(remaining)/maxf(float(total),1.0),0.,1.))+tide
