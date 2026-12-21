extends RefCounted

const MICRODETAIL = preload("res://gameplay/surface_microdetail.png")
const SAND_SHADER = preload("res://gameplay/coast_surface_sand.gdshader")
const WOOD_SHADER = preload("res://gameplay/coast_surface_wood.gdshader")

static var _dry: ShaderMaterial
static var _wet: ShaderMaterial
static var _wood: ShaderMaterial
static var _steel: ShaderMaterial

static func sand(wet: bool) -> Material:
	if wet:
		if _wet == null:
			_wet = ShaderMaterial.new()
			_wet.shader = SAND_SHADER
			_wet.set_shader_parameter("microdetail", MICRODETAIL)
			_wet.set_shader_parameter("wet", 1.0)
		return _wet
	if _dry == null:
		_dry = ShaderMaterial.new()
		_dry.shader = SAND_SHADER
		_dry.set_shader_parameter("microdetail", MICRODETAIL)
	return _dry

static func wood() -> Material:
	if _wood == null:
		_wood = ShaderMaterial.new()
		_wood.shader = WOOD_SHADER
		_wood.set_shader_parameter("microdetail", MICRODETAIL)
	return _wood


static func harbor_steel() -> Material:
	if _steel == null:
		_steel = ShaderMaterial.new()
		_steel.shader = WOOD_SHADER
		_steel.set_shader_parameter("microdetail", MICRODETAIL)
		_steel.set_shader_parameter("finish_kind", 1)
		_steel.set_shader_parameter("warm_color", Color("#59656a"))
		_steel.set_shader_parameter("faded_color", Color("#87908f"))
		_steel.set_shader_parameter("salt_exposure", 0.62)
	return _steel
