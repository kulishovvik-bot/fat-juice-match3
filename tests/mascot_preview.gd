extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    root.size = Vector2i(1400, 620)
    root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
    root.content_scale_size = Vector2i.ZERO
    var background := ColorRect.new()
    background.color = Color("263c39")
    background.size = Vector2(1400, 620)
    root.add_child(background)
    for i in range(10):
        var mascot = load("res://mascot_3d.gd").new()
        mascot.position = Vector2((i % 5) * 280, (i / 5) * 310)
        mascot.size = Vector2(280, 280)
        root.add_child(mascot)
        mascot.set_process(false)
        mascot._play_clip(i, 0.0)
        mascot.player.advance(mascot.player.get_animation(mascot.PLAYLIST[i]).length * 0.5)
        var label := Label.new()
        label.text = mascot.PLAYLIST[i]
        label.position = mascot.position + Vector2(8, 280)
        label.add_theme_font_size_override("font_size", 22)
        root.add_child(label)
    await process_frame
    await process_frame
    await RenderingServer.frame_post_draw
    DirAccess.make_dir_recursive_absolute("res://build")
    root.get_texture().get_image().save_png("res://build/mascot-preview.png")
    print("Rendered ten mascot poses")
    quit()
