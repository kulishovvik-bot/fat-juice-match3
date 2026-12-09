extends SubViewportContainer

var model: Node3D
var elapsed := 0.0
var reaction := "idle"
var reaction_time := 0.0
var root_scale := Vector3.ONE
var base_position := Vector3.ZERO
var pivot: Node3D
var mesh_bounds := AABB()
var view_camera: Camera3D

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    stretch = true
    var vp := SubViewport.new()
    vp.name = "MascotViewport"
    vp.size = Vector2i(548, 548)
    vp.transparent_bg = true
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(vp)
    var world := Node3D.new()
    vp.add_child(world)
    var camera := Camera3D.new()
    camera.position = Vector3(0, 0.15, 3.8)
    camera.look_at(Vector3(0, 0.1, 0), Vector3.UP)
    camera.fov = 42.0
    world.add_child(camera)
    camera.current = true
    view_camera = camera
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-35, -35, 0)
    light.light_energy = 1.8
    world.add_child(light)
    var fill := OmniLight3D.new()
    fill.position = Vector3(-1.5, 1.5, 2.0)
    fill.light_energy = 0.7
    world.add_child(fill)
    var packed := load("res://mascot/character.glb") as PackedScene
    if packed == null:
        push_warning("Mascot GLB could not be imported")
        return
    pivot = Node3D.new()
    world.add_child(pivot)
    model = packed.instantiate() as Node3D
    pivot.add_child(model)
    # Automatically normalize imported mesh size and center it for the camera.
    var bounds := _bounds(model)
    mesh_bounds = bounds
    if bounds.size.length() > 0.001:
        var center := bounds.get_center()
        var factor := _fit_scale(bounds)
        model.scale = Vector3.ONE * factor
        model.position = -center * factor
        root_scale = model.scale
        base_position = model.position

# Find the largest scale that keeps every corner within 90% of the board,
# including a complete turn, maximum jump, reaction tilt and slight growth.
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
    # Max displacement: super jump (0.27), idle bob (0.028).
    for yaw_step in range(36):
        var yaw := TAU * float(yaw_step) / 36.0
        for tilt in [-0.24, 0.0, 0.24]:
            for jump in [0.0, 0.298]:
                for x in [0.0, 1.0]:
                    for y in [0.0, 1.0]:
                        for z in [0.0, 1.0]:
                            var corner := bounds.position + bounds.size * Vector3(x, y, z)
                            var point := (corner - center) * factor * 1.04
                            point = point.rotated(Vector3(0, 0, 1), tilt)
                            point = point.rotated(Vector3.UP, yaw)
                            point.y += jump
                            if view_camera.is_position_behind(point):
                                return false
                            var projected := view_camera.unproject_position(point)
                            if projected.x < margin.x or projected.x > screen.x - margin.x:
                                return false
                            if projected.y < margin.y or projected.y > screen.y - margin.y:
                                return false
    return true

func _bounds(node: Node3D) -> AABB:
    var result := AABB()
    var first := true
    for n in node.find_children("*", "MeshInstance3D", true, false):
        var mesh_node := n as MeshInstance3D
        if mesh_node.mesh == null:
            continue
        var local_box := mesh_node.mesh.get_aabb()
        var xform := node.global_transform.affine_inverse() * mesh_node.global_transform
        for x in [0, 1]:
            for y in [0, 1]:
                for z in [0, 1]:
                    var point := xform * (local_box.position + local_box.size * Vector3(x,y,z))
                    if first:
                        result = AABB(point, Vector3.ZERO)
                        first = false
                    else:
                        result = result.expand(point)
    return result

func react(kind: String) -> void:
    reaction = kind
    reaction_time = 0.0

func _process(delta: float) -> void:
    if model == null:
        return
    elapsed += delta
    reaction_time += delta
    var bob := sin(elapsed * 2.1) * 0.028
    var tilt := sin(elapsed * 1.3) * 0.055
    var bounce := 0.0
    var extra_tilt := 0.0
    match reaction:
        "happy":
            bounce = absf(sin(reaction_time * 11.0)) * 0.14 * maxf(0.0, 1.0 - reaction_time / 1.1)
        "super":
            bounce = absf(sin(reaction_time * 13.0)) * 0.27 * maxf(0.0, 1.0 - reaction_time / 1.7)
            extra_tilt = sin(reaction_time * 9.0) * 0.18 * maxf(0.0, 1.0 - reaction_time / 1.7)
        "victory":
            bounce = absf(sin(reaction_time * 9.0)) * 0.22 * maxf(0.0, 1.0 - reaction_time / 2.4)
        "sad":
            extra_tilt = -0.15 * maxf(0.0, 1.0 - reaction_time / 2.0)
    model.position = base_position + Vector3(0, bob + bounce, 0)
    pivot.rotation.y = fposmod(elapsed * TAU / 10.0, TAU)
    model.rotation.z = tilt + extra_tilt
    model.scale = root_scale * (1.0 + bounce * 0.12)
    if reaction != "idle" and reaction_time > 2.5:
        reaction = "idle"
