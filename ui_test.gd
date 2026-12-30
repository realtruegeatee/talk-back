extends SceneTree

## Menus, settings that survive broken files, the frame rate governor, speech.


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	await process_frame
	var hud: CanvasLayer = game.hud
	var menu: Control = hud.menu
	# Start menu: the street lives on, Milo waits.
	hud.open_menu(true)
	assert(hud.menu_open and not paused and game.player.process_mode == Node.PROCESS_MODE_DISABLED)
	menu.show_page("settings")
	menu.escape()
	assert(menu.page == "main" and hud.menu_open, "Escape leaves a page before the menu")
	menu.escape()
	assert(hud.menu_open, "Escape must not skip the start menu")
	hud.close_menu()
	assert(not hud.menu_open and game.player.process_mode == Node.PROCESS_MODE_INHERIT)
	menu.escape()
	assert(hud.menu_open and paused)
	menu.escape()
	assert(not hud.menu_open and not paused)
	# Settings.
	var path := "user://ui_test_settings.cfg"
	menu._change("sensitivity", 0.005)
	menu._change("quality", 1)
	assert(is_equal_approx(game.mouse_sensitivity, 0.005) and hud.quality.preset == 1)
	menu._write(path)
	menu.values = menu.DEFAULTS.duplicate()
	menu.load_settings(path)
	assert(is_equal_approx(menu.values.sensitivity, 0.005) and menu.values.quality == 1)
	var broken := ConfigFile.new()
	for entry in {"master": "loud", "sensitivity": 900.0, "quality": -7, "resolution": 99, "fullscreen": 3, "field_of_view": NAN}.keys():
		broken.set_value("settings", entry, {"master": "loud", "sensitivity": 900.0, "quality": -7, "resolution": 99, "fullscreen": 3, "field_of_view": NAN}[entry])
	broken.save(path)
	menu.load_settings(path)
	assert(menu.values.master == 0.8 and menu.values.sensitivity == 0.008 and menu.values.quality == 0)
	assert(menu.values.resolution == 4 and menu.values.fullscreen == true and menu.values.field_of_view == 62.0)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("}}} not a config")
	file.close()
	menu.load_settings(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# Governor: resolution first, then quality, and back up again.
	var quality: Node = hud.quality
	quality.choose(2, 0)
	assert(quality.scale == 1.0)
	for i in 40:
		quality.govern(40.0, 24.0)
	assert(is_equal_approx(quality.scale, 0.5) and quality.level() == 0)
	assert(not game.world_environment.environment.ssao_enabled)
	for i in 200:
		quality.govern(60.0, 6.0)
	assert(is_equal_approx(quality.scale, 1.0) and quality.level() == 2)
	for i in 6:
		quality.govern(45.0, 3.0)
	assert(is_equal_approx(quality.scale, 1.0) and quality.level() < 2, "A busy processor is not helped by fewer pixels")
	# Speech: bubble for visible people, line at the bottom for the rest.
	var npc: CharacterBody3D = game.pedestrians[5]
	npc.global_position = game.player.global_position + Vector3(0, 0, -2)
	game.say("Nora", "Nice weather.", npc)
	await process_frame
	await process_frame
	assert(game.speech_bubble.visible and game.speech_bubble.text == "Nice weather.")
	game.say("System", "Message.")
	await process_frame
	await process_frame
	assert(not game.speech_bubble.visible and hud.subtitle.visible and "Message." in hud.subtitle.text)
	game.player.take_hit(80, npc.global_position)
	await process_frame
	await process_frame
	assert(hud.vignette.visible and hud.health_label.text == "Health 20")
	game.queue_free()
	await process_frame
	print("PASS: menus, robust settings, frame rate governor, speech and damage display")
	quit()
