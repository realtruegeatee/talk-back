extends Node

## Graphics presets and the governor that defends 60 frames per second.
##
## Every half second it compares the measured GPU and frame time with the
## budget. First the 3D resolution drops (the interface stays sharp), then
## shadows, ambient occlusion and anti-aliasing. It climbs back when there is
## room to spare.

const PRESETS := ["Low", "Medium", "High", "Ultra"]
const SCALES := [0.0, 1.0, 0.85, 0.7, 0.55] # 0 = automatic
const TARGET := 60.0
const LOWEST := 0.5
const STEP := 0.06

var game: Node3D
var preset := 2
var scale_choice := 0
var relief := 0 # how many presets the governor went below the chosen one
var scale := 1.0
var frames := 0
var elapsed := 0.0
var fps := 60.0
var gpu_ms := 0.0
var patience := 0
var calm := 0
var settle := 3.0


func setup(owner_game: Node3D) -> void:
	game = owner_game


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	frames += 1
	elapsed += delta / maxf(Engine.time_scale, 0.001)
	settle = maxf(0.0, settle - delta)
	if elapsed < 0.5:
		return
	fps = frames / elapsed
	frames = 0
	elapsed = 0.0
	gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if scale_choice == 0 and settle <= 0.0 and DisplayServer.window_is_focused():
		govern(fps, gpu_ms)


## Pure decision step, separate so it can be tested with made-up numbers.
func govern(measured_fps: float, measured_gpu: float) -> void:
	var budget := 1000.0 / TARGET
	if measured_fps < TARGET - 2.0:
		calm = 0
		patience += 1
		if patience >= 2:
			patience = 0
			# Without GPU timing assume the graphics card is the bottleneck.
			var gpu_bound := measured_gpu <= 0.01 or measured_gpu > budget * 0.7
			if gpu_bound and scale > LOWEST + 0.001:
				_set_scale(scale - STEP * (2.0 if measured_fps < TARGET * 0.75 else 1.0))
			elif relief < preset:
				relief += 1
				apply()
	else:
		patience = 0
		calm = calm + 1 if measured_gpu > 0.01 and measured_gpu < budget * 0.62 else 0
		if calm >= 8:
			calm = 0
			if relief > 0:
				relief -= 1
				apply()
			elif scale < 1.0:
				_set_scale(scale + STEP)


func _set_scale(value: float) -> void:
	scale = clampf(value, LOWEST, 1.0)
	var viewport := get_viewport()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = scale
	viewport.fsr_sharpness = 0.3


func choose(new_preset: int, new_scale: int) -> void:
	preset = clampi(new_preset, 0, PRESETS.size() - 1)
	scale_choice = clampi(new_scale, 0, SCALES.size() - 1)
	relief = 0
	_set_scale(1.0 if scale_choice == 0 else SCALES[scale_choice])
	apply()


func level() -> int:
	return maxi(preset - relief, 0)


func apply() -> void:
	var now := level()
	settle = 1.5
	var environment: Environment = game.world_environment.environment
	environment.ssao_enabled = now >= 2
	environment.glow_enabled = now >= 1
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if now >= 3 else RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50, 200)
	var viewport := get_viewport()
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][now]
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if now == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][now]
	viewport.mesh_lod_threshold = [3.0, 2.0, 1.4, 1.0][now]
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096, 8192][now], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][now])
	var sun: DirectionalLight3D = game.sun
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if now <= 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = [40.0, 60.0, 85.0, 120.0][now]
	sun.directional_shadow_split_1 = 0.22 if now <= 1 else 0.08
