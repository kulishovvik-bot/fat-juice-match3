extends SubViewportContainer

var model: Node3D
var elapsed := 0.0
var reaction := "idle"
var reaction_time := 0.0
var root_scale := Vector3.ONE
var base_position := Vector3.ZERO
var pivot: Node3D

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
    if bounds.size.length() > 0.001:
        var center := bounds.get_center()
        var factor := 4.0 * 1.7 / maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
        model.scale = Vector3.ONE * factor
        model.position = -center * factor
        root_scale = model.scale
        base_position = model.position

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
