extends SceneTree
## Measures the scene of --scene= for --seconds= and writes the numbers to --result=.

const WARM_UP_USEC: int = 1_000_000
const MEGABYTE: float = 1048576.0

var _options: Dictionary[String, String] = {}
var _samples := PackedFloat64Array()
var _draw_calls: float = 0.0


func _initialize() -> void:
	_measure.call_deferred()


func _measure() -> void:
	for argument: String in OS.get_cmdline_user_args():
		_options[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var started: int = Time.get_ticks_usec()
	var packed := load(_options["--scene"]) as PackedScene
	if packed == null:
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	var load_ms: float = (Time.get_ticks_usec() - started) / 1000.0
	# The first frames compile shaders and start animations.
	var warm: int = Time.get_ticks_usec() + WARM_UP_USEC
	while Time.get_ticks_usec() < warm:
		await process_frame
	# The project may have set its own limit meanwhile.
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var last: int = Time.get_ticks_usec()
	var end: int = last + int(_options["--seconds"]) * 1_000_000
	while last < end:
		await process_frame
		var now: int = Time.get_ticks_usec()
		_samples.append((now - last) / 1000.0)
		_draw_calls = maxf(
			_draw_calls, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		)
		last = now
	_write(load_ms)
	quit()


func _write(load_ms: float) -> void:
	var sorted := _samples.duplicate()
	sorted.sort()
	var adapter: String = RenderingServer.get_video_adapter_name()
	var software: bool = "llvmpipe" in adapter.to_lower() or "swiftshader" in adapter.to_lower() or (
		RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU
	)
	var video: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var file := FileAccess.open(_options["--result"], FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"p50_ms": _at(sorted, 0.5), "p95_ms": _at(sorted, 0.95),
		"worst_ms": _at(sorted, 1.0), "load_ms": snappedf(load_ms, 0.01),
		"memory_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / MEGABYTE, 0.1),
		"video_mb": snappedf(video / MEGABYTE, 0.1), "draw_calls": _draw_calls,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"frames": sorted.size(), "adapter": adapter, "software": software,
	}))
	file.close()


func _at(sorted: PackedFloat64Array, share: float) -> float:
	return snappedf(sorted[floori((sorted.size() - 1) * share)], 0.01)
