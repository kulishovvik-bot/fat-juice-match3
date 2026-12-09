extends SubViewportContainer

const PLAYLIST: Array[String] = ["Idle", "Greeting", "Happy", "Celebrate", "Super Combo", "Surprise", "Sad", "Victory", "Walking", "Running"]
const BLEND_SECONDS := 0.35
const BOUNDS = preload("res://mascot/animation_bounds.gd")

var model: Node3D
var pivot: Node3D
var player: AnimationPlayer
var view_camera: Camera3D
var accent_light: OmniLight3D
var mesh_bounds := AABB()
var root_scale := Vector3.ONE
var base_position := Vector3.ZERO
var elapsed := 0.0
var clip_index := 0
var clip_elapsed := 0.0
var clip_hold := 0.0
var time_to_next := 0.0
var completed_cycles := 0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    stretch = true
    var vp := SubViewport.new()
    vp.name = "MascotViewport"
    vp.size = Vector2i(548, 548)
    vp.transparent_bg = true
    vp.own_world_3d = true
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(vp)
    var world := Node3D.new()
    vp.add_child(world)
    view_camera = Camera3D.new()
    world.add_child(view_camera)
    view_camera.position = Vector3(0, 0.15, 3.8)
    view_camera.look_at(Vector3(0, 0.1, 0), Vector3.UP)
    view_camera.fov = 42.0
    view_camera.current = true
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-35, -35, 0)
    light.light_energy = 1.8
    world.add_child(light)
    var fill := OmniLight3D.new()
    fill.position = Vector3(-1.5, 1.5, 2.0)
    fill.light_energy = 0.7
    world.add_child(fill)
    accent_light = OmniLight3D.new()
    accent_light.position = Vector3(0, 0.7, 1.6)
    accent_light.light_color = Color(0.55, 1.0, 0.68)
    accent_light.light_energy = 0.0
    world.add_child(accent_light)
    var packed := load("res://mascot/character.glb") as PackedScene
    if packed == null:
        push_error("Mascot GLB could not be imported")
        return
    pivot = Node3D.new()
    world.add_child(pivot)
    model = packed.instantiate() as Node3D
    pivot.add_child(model)
    player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
    if player == null:
        push_error("Mascot requires a skeletal AnimationPlayer")
        return
    for clip in PLAYLIST:
        if not player.has_animation(clip):
            push_error("Missing mascot animation: " + clip)
            player = null
            return
        var animation := player.get_animation(clip)
        animation.loop_mode = Animation.LOOP_LINEAR if clip in ["Walking", "Running"] else Animation.LOOP_NONE
    player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    # CPU-skinned bounds include all clips, cross-fades and a safety margin.
    mesh_bounds = BOUNDS.ENVELOPE
    var factor := _fit_scale(mesh_bounds)
    model.scale = Vector3.ONE * factor
    model.position = -mesh_bounds.get_center() * factor
    root_scale = model.scale
    base_position = model.position
    for child in model.find_children("*", "MeshInstance3D", true, false):
        var mesh := child as MeshInstance3D
        var mesh_from_model := mesh.global_transform.affine_inverse() * model.global_transform
        mesh.custom_aabb = mesh_from_model * mesh_bounds
    _play_clip(0, 0.0)

func _play_clip(index: int, blend: float = BLEND_SECONDS) -> void:
    clip_index = index
    clip_elapsed = 0.0
    var clip := PLAYLIST[index]
    var repeats := 3 if clip == "Walking" else (4 if clip == "Running" else 1)
    clip_hold = player.get_animation(clip).length * repeats - BLEND_SECONDS
    time_to_next = clip_hold
    player.play(clip, blend)
    player.advance(0.0)

# Largest fixed scale that keeps the animated envelope within the board.
func _fit_scale(bounds: AABB) -> float:
    var low := 0.0
    var high := 8.0 / maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
    for iteration in range(24):
        var mid := (low + high) * 0.5
        if _fits_in_board(bounds, mid):
            low = mid
        else:
            high = mid
    return low * 0.995

func _fits_in_board(bounds: AABB, factor: float) -> bool:
    var center := bounds.get_center()
    var screen := Vector2(548, 548)
    var margin := screen * 0.05
    for yaw_step in range(72):
        var yaw := TAU * float(yaw_step) / 72.0
        for corner_index in range(8):
            var point := (bounds.get_endpoint(corner_index) - center) * factor
            point = point.rotated(Vector3.UP, yaw)
            if view_camera.is_position_behind(point):
                return false
            var projected := view_camera.unproject_position(point)
            if projected.x < margin.x or projected.x > screen.x - margin.x:
                return false
            if projected.y < margin.y or projected.y > screen.y - margin.y:
                return false
    return true

func react(_kind: String) -> void:
    # Preserve the game API; events must not interrupt the endless showcase.
    pass

func _process(delta: float) -> void:
    if player == null:
        return
    elapsed += delta
    var remaining := delta
    while remaining > 0.0:
        var step := minf(remaining, time_to_next)
        player.advance(step)
        clip_elapsed += step
        time_to_next -= step
        remaining -= step
        if time_to_next <= 0.000001:
            var next := (clip_index + 1) % PLAYLIST.size()
            if next == 0:
                completed_cycles += 1
            _play_clip(next)
    pivot.rotation.y = fposmod(elapsed * TAU / 10.0, TAU)
    var glow := sin(PI * clampf(clip_elapsed / clip_hold, 0.0, 1.0))
    accent_light.light_energy = 1.2 * glow * glow if PLAYLIST[clip_index] == "Super Combo" else 0.0
