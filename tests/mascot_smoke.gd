extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var mascot = load("res://mascot_3d.gd").new()
    mascot.size = Vector2(548, 548)
    root.add_child(mascot)
    mascot.set_process(false)
    assert(mascot.player != null, "Missing AnimationPlayer")
    var skeleton: Skeleton3D = mascot.model.find_children("*", "Skeleton3D", true, false)[0]
    assert(skeleton.get_bone_count() == 52)
    assert(mascot._fits_in_board(mascot.mesh_bounds, mascot.root_scale.x))
    var seen: Array[String] = ["Idle"]
    var last: int = mascot.clip_index
    var moved := false
    var start := skeleton.get_bone_pose_rotation(0)
    for frame in range(4200):
        mascot._process(1.0 / 60.0)
        if skeleton.get_bone_pose_rotation(0).angle_to(start) > 0.01:
            moved = true
        if mascot.clip_index != last:
            seen.append(mascot.PLAYLIST[mascot.clip_index])
            last = mascot.clip_index
        var current: String = mascot.player.current_animation
        mascot.react("super")
        assert(mascot.player.current_animation == current, "Gameplay interrupted playlist")
        assert(mascot.model.position.is_equal_approx(mascot.base_position), "Root drift")
    assert(moved, "Skeleton never moved")
    assert(mascot.completed_cycles >= 2, "Playlist failed to loop")
    for i in range(21):
        assert(seen[i] == mascot.PLAYLIST[i % 10], "Incorrect playlist order")
    assert(absf(sin(mascot.pivot.rotation.y)) < 0.001, "Ten-second rotation changed")
    print("MASCOT PASS: 52 bones, 10 clips, two endless cycles, gameplay isolation, fixed bounds and 10-second rotation")
    quit()
