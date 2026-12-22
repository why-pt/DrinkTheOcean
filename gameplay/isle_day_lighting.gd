extends RefCounted
## Coast light uses one existing DirectionalLight3D. Night readability comes
## from ambient fill, not a stack of lights. This is purely visual.
const Clock=preload("res://gameplay/isle_day_clock.gd")
const Constellation=preload("res://gameplay/isle_sky_constellation.gd")
const Weather=preload("res://economy/isle_spicy_food.gd")
const UPDATE_PERIOD:=.10
var _until:=0.0
var _warmth:=0.0
var _sky_installed:=false

func reset() -> void:
	_until=0.0
	_warmth=0.0

func update(island:Node,sun:DirectionalLight3D,ms:float,weather:int,delta:float,force:=false)->void:
	var target:=1.0 if weather==Weather.HEAT else (-1.0 if weather==Weather.BREEZE else 0.0)
	# A weather message cannot abruptly recolour a whole sunrise or sunset.
	_warmth=target if force else lerpf(_warmth,target,1.0-exp(-maxf(delta,0.0)*.47))
	_until-=maxf(delta,0.0)
	if _until>0.0 and not force:return
	_until=UPDATE_PERIOD
	var palette:=sample(ms,_warmth)
	var env:Environment=island.beach_environment
	var sky:ShaderMaterial=env.sky.sky_material as ShaderMaterial if env.sky else null
	var water:ShaderMaterial=island.sea_material
	var direction:Vector3=palette.direction
	sun.basis=Basis.looking_at(-direction,Vector3.UP)
	sun.light_energy=float(palette.sun_energy)
	sun.light_color=palette.sunlight
	sun.shadow_opacity=float(palette.shadow)
	sun.shadow_enabled=sun.shadow_opacity>.002
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=palette.ambient
	env.ambient_light_energy=float(palette.ambient_energy)
	env.ambient_light_sky_contribution=0.0
	env.fog_enabled=true
	env.fog_sky_affect=0.0
	env.fog_light_color=palette.fog
	env.fog_light_energy=1.0
	env.fog_density=float(palette.fog_density)
	if sky != null:
		if not _sky_installed or sky.get_shader_parameter("star_letters")==null:
			# 81x19 R8 only. Reflections already use the authored coast shader;
			# avoid a large radiance-cubemap update budget as the sun moves.
			env.sky.radiance_size=Sky.RADIANCE_SIZE_32
			env.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
			sky.set_shader_parameter("star_letters",Constellation.texture())
			sky.set_shader_parameter("star_axis",Constellation.AXIS.normalized())
			_sky_installed=true
		sky.set_shader_parameter("horizon_tint",palette.horizon)
		sky.set_shader_parameter("middle_tint",palette.middle)
		sky.set_shader_parameter("zenith_tint",palette.zenith)
		sky.set_shader_parameter("ground_tint",palette.ground)
		sky.set_shader_parameter("solar_direction",direction)
		sky.set_shader_parameter("solar_tint",palette.sunlight)
		sky.set_shader_parameter("solar_disk",palette.sky_sun)
		sky.set_shader_parameter("star_visibility",palette.star_visibility)
	if water != null:
		water.set_shader_parameter("harbor_sun_direction",direction)
		water.set_shader_parameter("sky_reflection",palette.horizon)
		water.set_shader_parameter("high_sky_color",palette.middle)
		water.set_shader_parameter("sunlight_color",palette.sunlight)
		water.set_shader_parameter("wet_sand",palette.water_wet)
		water.set_shader_parameter("lagoon",palette.lagoon)
		water.set_shader_parameter("ocean",palette.ocean)
		water.set_shader_parameter("foam_color",palette.foam)
		water.set_shader_parameter("water_daylight",palette.daylight)
		water.set_shader_parameter("solar_glint",palette.sky_sun)
	if island.day_clouds:
		island.day_clouds.set_day_grade(palette.cloud_light,palette.cloud_base,palette.horizon)
	island.coast_landmarks.set_far_day_grade(palette.daylight,palette.fog)

static func sample(ms:float, warmth:=0.0) -> Dictionary:
	var direction:=Clock.sun_direction(ms)
	var altitude:=direction.y
	var day:=smoothstep(-.19,.47,altitude)
	var dawn_to_dusk:=smoothstep(-.2,.2,-direction.x)
	var twilight:=exp(-pow((altitude-.015)/.145,2.0))*.94
	var dawn:=Color("#eebba9")
	var dusk:=Color("#f8ab78")
	var gold:=dawn.lerp(dusk,dawn_to_dusk)
	var horizon:=Color("#344b6b").lerp(Color("#c0d7e6"),day).lerp(gold,twilight*.80)
	var middle:=Color("#263b64").lerp(Color("#61a9cf"),day).lerp(Color("#c08ba5").lerp(Color("#cb8a8e"),dawn_to_dusk),twilight*.47)
	var zenith:=Color("#142146").lerp(Color("#3a87c0"),day).lerp(Color("#655c88"),twilight*.44)
	var sunlight:=Color("#dce9ff").lerp(Color("#ffedcf"),day).lerp(Color("#ffd0ac").lerp(Color("#ffc093"),dawn_to_dusk),twilight*.78)
	var weather_tone:=Color("#d8eaff").lerp(Color("#ffd5af"),clampf(.5+warmth*.5,0.0,1.0))
	sunlight=sunlight.lerp(weather_tone,absf(warmth)*.18)
	var stars:=1.0-smoothstep(-.31,-.09,altitude)
	var sky_sun:=smoothstep(-.054,.085,altitude)
	return {
		"direction":direction, "daylight":day, "star_visibility":stars,
		"sky_sun":sky_sun,
		"sun_energy":lerpf(.015,.66,smoothstep(-.040,.66,altitude)) + twilight*.123*sky_sun,
		"shadow":.83*smoothstep(-.018,.16,altitude),
		"sunlight":sunlight, "horizon":horizon, "middle":middle, "zenith":zenith,
		"ground":Color("#293d51").lerp(Color("#7cabbd"),day).lerp(gold,twilight*.14),
		"ambient":Color("#a8bfe8").lerp(Color("#d1e6f5"),day).lerp(Color("#c5abc9"),twilight*.26),
		"ambient_energy":lerpf(.325,.415,day),
		"fog":horizon.lerp(zenith,.29-.18*day),
		"fog_density":lerpf(.0074,.0020,day)*(1.0-.12*warmth),
		"cloud_light":Color("#485981").lerp(Color("#faf5e8"),day).lerp(gold,twilight*.69),
		"cloud_base":Color("#354767").lerp(Color("#b0c8db"),day).lerp(Color("#967394"),twilight*.46),
		"water_wet":Color("#416276").lerp(Color("#a8cfae"),day).lerp(Color("#a58882"),twilight*.26),
		"lagoon":Color("#21475e").lerp(Color("#21b3b5"),day).lerp(Color("#629493"),twilight*.27),
		"ocean":Color("#253b64").lerp(Color("#4479a7"),day).lerp(Color("#76546b"),twilight*.23),
		"foam":Color("#819ab7").lerp(Color("#fff6da"),day).lerp(Color("#d8a99b"),twilight*.26),
	}
