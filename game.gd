extends Control

const W = 6
const H = 6
const ICON_PATHS = ["res://assets/juice.png", "res://assets/zhigulevskoe.png", "res://assets/ohota.png", "res://assets/corvus.png", "res://assets/energy.png"]
const KINDS = 5
const GOLD = 5
const COLORS = [Color("#e9b44c"),Color("#38a856"),Color("#a16d47"),Color("#d73547"),Color("#e6c14d"),Color("#ffd700")]
var icons: Array[Texture2D] = []
var golden_material: ShaderMaterial
var blink_shader: Shader
var juice_blink_frames: Array[Texture2D] = []
var blink_frame_by_tile: Dictionary = {}
var game_panel: VBoxContainer
var menu_layer: Control
var rules_layer: Control
var board: Array = []
var tiles: Array = []
var selected := Vector2i(-1,-1)
var score := 0
var moves := 30
var score_label: Label
var moves_label: Label
var message_label: Label
var animation_layer: Control
var animating := false
const SWAP_TIME := 0.22
const CLEAR_TIME := 0.30
const FALL_TIME := 0.42
const BLAST_CHARGE_TIME := 0.64
const BLAST_FLASH_TIME := 0.55
const SWIPE_THRESHOLD := 24.0
var touch_origin := Vector2i(-1,-1)
var touch_start := Vector2.ZERO

var idle_clocks: Array = []
var idle_next: Array = []
var idle_tweens: Dictionary = {}
var idle_rng := RandomNumberGenerator.new()

func _process(delta:float) -> void:
    if not game_panel or not game_panel.visible or animating:
        return
    for y in range(H):
        for x in range(W):
            var art:TextureRect = tiles[y][x].get_node("Art")
            if not art.visible:
                continue
            idle_clocks[y][x] += delta
            if idle_clocks[y][x] >= idle_next[y][x]:
                idle_clocks[y][x] = 0.0
                idle_next[y][x] = idle_rng.randf_range(1.6,2.4)
                play_idle(art,board[y][x])

func play_idle(art:TextureRect, kind:int) -> void:
    var key := art.get_instance_id()
    if idle_tweens.has(key):
        var previous:Tween = idle_tweens[key]
        if previous.is_running():
            return
    art.pivot_offset = art.size * 0.5
    art.scale = Vector2.ONE
    art.rotation = 0.0
    var tw := create_tween()
    idle_tweens[key] = tw
    if kind == 0 or kind == GOLD:
        # Actual eye image frames: open -> half -> shut -> half -> open.
        # Durations sum to exactly 0.70 seconds.
        tw.tween_callback(func() -> void: set_blink_frame(art,1))
        tw.tween_interval(0.12)
        tw.tween_callback(func() -> void: set_blink_frame(art,2))
        tw.tween_interval(0.16)
        tw.tween_callback(func() -> void: set_blink_frame(art,2))
        tw.tween_interval(0.10)
        tw.tween_callback(func() -> void: set_blink_frame(art,1))
        tw.tween_interval(0.16)
        tw.tween_callback(func() -> void: set_blink_frame(art,0))
        tw.tween_interval(0.16)
    else:
        var tilt := deg_to_rad(idle_rng.randf_range(2.0,3.8))
        if idle_rng.randi_range(0,1) == 0:
            tilt = -tilt
        tw.tween_property(art,"rotation",tilt,0.09)
        tw.tween_property(art,"rotation",-tilt * 0.7,0.11)
        tw.tween_property(art,"rotation",tilt * 0.35,0.09)
        tw.tween_property(art,"rotation",0.0,0.12)
    tw.finished.connect(func() -> void:
        if is_instance_valid(art):
            art.scale = Vector2.ONE
            art.rotation = 0.0
            if art.material is ShaderMaterial:
                (art.material as ShaderMaterial).set_shader_parameter("blink",0.0)
            if juice_blink_frames.size() == 3 and (art.material is ShaderMaterial):
                set_blink_frame(art,0)
        idle_tweens.erase(key)
    )

func reset_idle_clocks() -> void:
    idle_clocks.clear()
    idle_next.clear()
    for y in range(H):
        var clock_row := []
        var next_row := []
        for x in range(W):
            clock_row.append(0.0)
            next_row.append(idle_rng.randf_range(0.15,2.4))
        idle_clocks.append(clock_row)
        idle_next.append(next_row)


# Bake actual eyelid image frames from the original Juice PNG. This is done
# once in memory; no GPU texture readback is needed on Android.
func build_juice_blink_frames() -> void:
    var source := Image.new()
    var error := source.load_png_from_buffer(Marshalls.base64_to_raw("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"))
    if error != OK:
        push_error("Could not decode Juice sprite for blink animation")
        return
    juice_blink_frames.append(ImageTexture.create_from_image(source))
    for openness in [0.5, 0.0]:
        var frame:Image = source.duplicate() as Image
        for center_x in [20.0, 37.0]:
            for py in range(23, 36):
                for px in range(int(center_x) - 7, int(center_x) + 8):
                    if px < 0 or px >= frame.get_width() or py < 0 or py >= frame.get_height():
                        continue
                    var dx:float = (float(px) - float(center_x)) / 6.7
                    var dy:float = (float(py) - 29.2) / 5.2
                    if dx * dx + dy * dy > 1.0:
                        continue
                    var original:Color = source.get_pixel(px,py)
                    if original.a < 0.5:
                        continue
                    # An upper lid moves down over the eye; the cheek, mouth,
                    # beard and outline are copied unchanged from the original.
                    var lid_bottom:float = 24.0 + (1.0 - float(openness)) * 10.0
                    if float(py) > lid_bottom + 0.65:
                        continue
                    var skin:Color = source.get_pixel(px, 23)
                    var edge:float = absf(float(py) - lid_bottom)
                    var shadow:float = 0.70 if edge < 1.2 else 0.96
                    var lid:Color = Color(skin.r * shadow,skin.g * shadow,skin.b * shadow,original.a)
                    var blend:float = clampf((lid_bottom + 0.7 - float(py)) / 1.4,0.0,1.0)
                    frame.set_pixel(px,py,original.lerp(lid,blend))
        juice_blink_frames.append(ImageTexture.create_from_image(frame))

func set_blink_frame(art:TextureRect, frame_index:int) -> void:
    if juice_blink_frames.size() != 3 or not is_instance_valid(art):
        return
    art.texture = juice_blink_frames[clampi(frame_index,0,2)]

func _ready() -> void:
    for path in ICON_PATHS:
        icons.append(load(path))
    # Use the imported texture directly; avoid GPU texture readback on Android.
    icons.append(icons[0])
    golden_material = ShaderMaterial.new()
    golden_material.shader = load("res://gold_juice.gdshader")
    blink_shader = load("res://juice_blink.gdshader")
    idle_rng.randomize()
    build_juice_blink_frames()
    build_ui()
    reset_idle_clocks()
    build_menu()
    new_game()
    show_menu()

func four_juice_groups() -> Array:
    var groups: Array = []
    # Exactly four straight Juice tiles; longer lines keep their 5-match power.
    for y in range(H):
        for x in range(W-3):
            if x > 0 and board[y][x-1] == 0:
                continue
            if x+4 < W and board[y][x+4] == 0:
                continue
            var valid := true
            for k in range(4):
                if board[y][x+k] != 0:
                    valid = false
                    break
            if valid:
                groups.append([Vector2i(x,y),Vector2i(x+1,y),Vector2i(x+2,y),Vector2i(x+3,y)])
    for x in range(W):
        for y in range(H-3):
            if y > 0 and board[y-1][x] == 0:
                continue
            if y+4 < H and board[y+4][x] == 0:
                continue
            var valid := true
            for k in range(4):
                if board[y+k][x] != 0:
                    valid = false
                    break
            if valid:
                groups.append([Vector2i(x,y),Vector2i(x,y+1),Vector2i(x,y+2),Vector2i(x,y+3)])
    return groups

func gold_area(center:Vector2i) -> Dictionary:
    var area := {}
    for dy in range(-1,2):
        for dx in range(-1,2):
            var p := center + Vector2i(dx,dy)
            if p.x >= 0 and p.x < W and p.y >= 0 and p.y < H:
                area[p] = true
    return area

func activate_gold(center:Vector2i) -> void:
    var rect := tile_rect(center)
    var origin := rect.position + rect.size * 0.5
    var sprite := floating_icon(GOLD,rect.position,rect.size)
    sprite.z_index = 28
    set_art_visible(center,false)
    var swell := create_tween().set_parallel(true)
    swell.tween_property(sprite,"scale",Vector2(1.7,1.7),0.28).set_trans(Tween.TRANS_BACK)
    swell.tween_property(sprite,"rotation",0.17,0.28)
    await swell.finished
    var boom := create_tween().set_parallel(true)
    boom.tween_property(sprite,"scale",Vector2(0.05,0.05),0.26)
    boom.tween_property(sprite,"modulate:a",0.0,0.26)
    for p in gold_area(center).keys():
        var target := tile_rect(p).position + tile_rect(p).size * 0.5
        var flash := effect_particle(origin,Vector2(18,18),Color("#ffe45c"))
        boom.tween_property(flash,"position",target,0.26)
        boom.tween_property(flash,"modulate:a",0.0,0.26)
        boom.finished.connect(flash.queue_free)
    await boom.finished
    sprite.queue_free()

func build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color.WHITE
    var aurora_material := ShaderMaterial.new()
    aurora_material.shader = load("res://aurora_background.gdshader")
    bg.material = aurora_material
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var panel := VBoxContainer.new()
    game_panel = panel
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.add_theme_constant_override("separation",12)
    panel.offset_left = 12
    panel.offset_right = -12
    panel.offset_top = 30
    panel.offset_bottom = -25
    add_child(panel)
    var logo_top := make_logo()
    logo_top.custom_minimum_size = Vector2(640, 96)
    panel.add_child(logo_top)
    var stats := HBoxContainer.new()
    stats.alignment = BoxContainer.ALIGNMENT_CENTER
    stats.add_theme_constant_override("separation",45)
    panel.add_child(stats)
    score_label = Label.new()
    score_label.add_theme_font_size_override("font_size",26)
    stats.add_child(score_label)
    moves_label = Label.new()
    moves_label.add_theme_font_size_override("font_size",26)
    stats.add_child(moves_label)
    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(spacer)
    var grid := GridContainer.new()
    grid.columns = W
    grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    grid.add_theme_constant_override("h_separation",4)
    grid.add_theme_constant_override("v_separation",4)
    panel.add_child(grid)
    for y in range(H):
        var row := []
        for x in range(W):
            var tile := Button.new()
            tile.custom_minimum_size = Vector2(100,100)
            tile.clip_contents = true
            tile.focus_mode = Control.FOCUS_NONE
            tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
            var glow := TextureRect.new()
            glow.name = "Glow"
            glow.texture = load("res://assets/glow.png")
            glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
            glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            glow.stretch_mode = TextureRect.STRETCH_SCALE
            glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
            tile.add_child(glow)
            var art := TextureRect.new()
            art.name = "Art"
            art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
            art.offset_left = 4
            art.offset_top = 4
            art.offset_right = -4
            art.offset_bottom = -4
            art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            art.mouse_filter = Control.MOUSE_FILTER_IGNORE
            tile.add_child(art)
            tile.pressed.connect(on_tile.bind(x,y))
            grid.add_child(tile)
            row.append(tile)
        tiles.append(row)
    var spacer2 := Control.new()
    spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(spacer2)
    animation_layer = Control.new()
    animation_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    animation_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(animation_layer)
    message_label = Label.new()
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size",21)
    panel.add_child(message_label)
    var restart := Button.new()
    restart.text = "НОВАЯ ИГРА"
    restart.custom_minimum_size.y = 68
    restart.pressed.connect(new_game)
    panel.add_child(restart)
    var menu_button := Button.new()
    menu_button.text = "ГЛАВНОЕ МЕНЮ"
    menu_button.custom_minimum_size.y = 58
    menu_button.pressed.connect(show_menu)
    panel.add_child(menu_button)

func make_logo() -> Control:
    var holder := Control.new()
    holder.custom_minimum_size = Vector2(640, 150)
    holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    var image := TextureRect.new()
    image.texture = load("res://assets/golden_logo.png")
    image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    holder.add_child(image)
    return holder

func make_menu_button(text_value:String, callback:Callable) -> Button:
    var btn := Button.new()
    btn.text = text_value
    btn.custom_minimum_size = Vector2(360, 88)
    btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    btn.add_theme_font_size_override("font_size", 29)
    btn.pressed.connect(callback)
    return btn

func build_menu() -> void:
    menu_layer = Control.new()
    menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(menu_layer)
    var stack := VBoxContainer.new()
    stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    stack.alignment = BoxContainer.ALIGNMENT_CENTER
    stack.add_theme_constant_override("separation", 35)
    menu_layer.add_child(stack)
    stack.add_child(make_logo())
    var greeting := Label.new()
    greeting.text = "Добро пожаловать в золотую игру!"
    greeting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    greeting.add_theme_font_size_override("font_size", 27)
    stack.add_child(greeting)
    stack.add_child(make_menu_button("ИГРАТЬ", start_game))
    stack.add_child(make_menu_button("ПРАВИЛА ИГРЫ", show_rules))
    rules_layer = Control.new()
    rules_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    rules_layer.visible = false
    add_child(rules_layer)
    var dim := ColorRect.new()
    dim.color = Color(0.035, 0.02, 0.09, 0.91)
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    rules_layer.add_child(dim)
    var rules_stack := VBoxContainer.new()
    rules_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    rules_stack.offset_left = 28
    rules_stack.offset_right = -28
    rules_stack.alignment = BoxContainer.ALIGNMENT_CENTER
    rules_stack.add_theme_constant_override("separation", 24)
    rules_layer.add_child(rules_stack)
    var heading := Label.new()
    heading.text = "ПРАВИЛА ИГРЫ"
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size", 38)
    heading.add_theme_color_override("font_color", Color("#ffda69"))
    rules_stack.add_child(heading)
    var rules := Label.new()
    rules.text = "Соединяй одинаковые фишки, меняя местами соседние.\n\n3 в ряд — фишки исчезают, ты получаешь очки.\n\n4 Джуса в ряд — появляется Золотой Джус.\n\nПередвинь Золотого Джуса — взрыв 3×3.\n\n5 одинаковых фишек — мощная комбинация.\nДля пивных бутылок — взрыв области 4×4.\n\nУ тебя 30 ходов. Набери максимум очков!"
    rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    rules.add_theme_font_size_override("font_size", 23)
    rules_stack.add_child(rules)
    rules_stack.add_child(make_menu_button("НАЗАД", show_menu))

func show_menu() -> void:
    if animating:
        return
    game_panel.visible = false
    menu_layer.visible = true
    rules_layer.visible = false

func show_rules() -> void:
    menu_layer.visible = false
    rules_layer.visible = true

func start_game() -> void:
    menu_layer.visible = false
    rules_layer.visible = false
    game_panel.visible = true
    new_game()

func new_game() -> void:
    if animating:
        return
    selected = Vector2i(-1,-1)
    score = 0
    moves = 30
    board.clear()
    for y in range(H):
        var row := []
        for x in range(W):
            var choices := range(KINDS)
            if x >= 2 and row[x-1] == row[x-2]:
                choices.erase(row[x-1])
            if y >= 2 and board[y-1][x] == board[y-2][x]:
                choices.erase(board[y-1][x])
            row.append(choices.pick_random())
        board.append(row)
    touch_origin = Vector2i(-1,-1)
    message_label.text = ""
    reset_idle_clocks()
    refresh()

func cell_at(screen_pos:Vector2) -> Vector2i:
    for y in range(H):
        for x in range(W):
            if (tiles[y][x] as Button).get_global_rect().has_point(screen_pos):
                return Vector2i(x,y)
    return Vector2i(-1,-1)

func _input(event:InputEvent) -> void:
    if not game_panel.visible or not event is InputEventScreenTouch:
        return
    var touch := event as InputEventScreenTouch
    if touch.pressed:
        touch_start = touch.position
        touch_origin = cell_at(touch.position) if not animating else Vector2i(-1,-1)
    else:
        var origin := touch_origin
        touch_origin = Vector2i(-1,-1)
        if origin.x < 0 or animating:
            return
        var delta := touch.position - touch_start
        if delta.length() < SWIPE_THRESHOLD:
            return
        var direction := Vector2i.ZERO
        if absf(delta.x) > absf(delta.y):
            direction.x = 1 if delta.x > 0 else -1
        else:
            direction.y = 1 if delta.y > 0 else -1
        var target := origin + direction
        if target.x < 0 or target.x >= W or target.y < 0 or target.y >= H:
            return
        get_viewport().set_input_as_handled()
        selected = Vector2i(-1,-1)
        attempt_swap(origin,target)

func on_tile(x:int,y:int) -> void:
    if animating or moves <= 0:
        return
    var p := Vector2i(x,y)
    if selected.x < 0:
        selected = p
    elif selected == p:
        selected = Vector2i(-1,-1)
    elif absi(selected.x-x)+absi(selected.y-y) != 1:
        selected = p
    else:
        var origin := selected
        selected = Vector2i(-1,-1)
        attempt_swap(origin,p)
    refresh()

func attempt_swap(a:Vector2i,b:Vector2i) -> void:
    if animating or moves <= 0:
        return
    animating = true
    selected = Vector2i(-1,-1)
    refresh()
    await play_swap(a,b)
    swap(a,b)
    refresh()
    if board[b.y][b.x] == GOLD or board[a.y][a.x] == GOLD:
        moves -= 1
        var gold_center := b if board[b.y][b.x] == GOLD else a
        await activate_gold(gold_center)
        var gold_hits := gold_area(gold_center)
        await clear_hits_animated(gold_hits)
        await resolve_animated()
        if moves <= 0:
            message_label.text = "Игра окончена! Счёт: %d" % score
    elif find_matches().is_empty() and special_groups().is_empty() and four_juice_groups().is_empty():
        message_label.text = "Нужна комбинация из трёх!"
        await play_swap(a,b)
        swap(a,b)
    else:
        moves -= 1
        await resolve_animated()
        if moves <= 0:
            message_label.text = "Игра окончена! Счёт: %d" % score
    animating = false
    refresh()

func tile_rect(p:Vector2i) -> Rect2:
    var rect:Rect2 = (tiles[p.y][p.x] as Button).get_global_rect()
    return Rect2(rect.position - animation_layer.global_position, rect.size)

func floating_icon(kind:int, at:Vector2, dimensions:Vector2) -> TextureRect:
    var sprite := TextureRect.new()
    sprite.texture = icons[kind]
    if kind == GOLD:
        sprite.material = golden_material
    sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
    sprite.position = at
    sprite.size = dimensions
    sprite.pivot_offset = dimensions * 0.5
    animation_layer.add_child(sprite)
    return sprite

func set_art_visible(p:Vector2i, visible:bool) -> void:
    (tiles[p.y][p.x] as Button).get_node("Art").visible = visible

func play_swap(a:Vector2i,b:Vector2i) -> void:
    var ra := tile_rect(a)
    var rb := tile_rect(b)
    var first := floating_icon(board[a.y][a.x],ra.position,ra.size)
    var second := floating_icon(board[b.y][b.x],rb.position,rb.size)
    set_art_visible(a,false)
    set_art_visible(b,false)
    var tw := create_tween().set_parallel(true)
    tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    tw.tween_property(first,"position",rb.position,SWAP_TIME)
    tw.tween_property(second,"position",ra.position,SWAP_TIME)
    await tw.finished
    first.queue_free()
    second.queue_free()
    set_art_visible(a,true)
    set_art_visible(b,true)

func special_groups() -> Array:
    # Recognize straight lines, L and T shapes only; reject zigzags.
    # Shape templates are 5 cells, rotated/reflected and translated.
    var templates := [
        [Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(3,0),Vector2i(4,0)],
        [Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(2,1),Vector2i(2,2)],
        [Vector2i(0,0),Vector2i(1,0),Vector2i(2,0),Vector2i(1,1),Vector2i(1,2)]
    ]
    var groups: Array = []
    var signatures := {}
    for shape in templates:
        for rotation in range(4):
            for mirror in range(2):
                var transformed: Array[Vector2i] = []
                for p in shape:
                    var q:Vector2i = p
                    if mirror == 1:
                        q.x = -q.x
                    for turn in range(rotation):
                        q = Vector2i(-q.y,q.x)
                    transformed.append(q)
                var min_x := 999
                var min_y := 999
                for p in transformed:
                    min_x = mini(min_x,p.x)
                    min_y = mini(min_y,p.y)
                for i in range(transformed.size()):
                    transformed[i] -= Vector2i(min_x,min_y)
                for oy in range(H):
                    for ox in range(W):
                        var cells: Array[Vector2i] = []
                        var valid := true
                        var kind := -1
                        for p in transformed:
                            var q:Vector2i = p + Vector2i(ox,oy)
                            if q.x >= W or q.y >= H:
                                valid = false
                                break
                            if kind == -1:
                                kind = board[q.y][q.x]
                            if kind < 0 or kind == GOLD or board[q.y][q.x] != kind:
                                valid = false
                                break
                            cells.append(q)
                        if not valid:
                            continue
                        cells.sort_custom(func(c,d): return c.y * W + c.x < d.y * W + d.x)
                        var key := str(cells)
                        if signatures.has(key):
                            continue
                        signatures[key] = true
                        var centroid := Vector2.ZERO
                        for p in cells:
                            centroid += Vector2(p)
                        centroid /= float(cells.size())
                        var center:Vector2i = cells[0]
                        var distance := 1.0e9
                        for p in cells:
                            var dist := Vector2(p).distance_squared_to(centroid)
                            if dist < distance:
                                center = p
                                distance = dist
                        groups.append({"center":center,"cells":cells,"kind":kind})
    return groups

func find_five_centers() -> Array[Vector2i]:
    var centers: Array[Vector2i] = []
    for group in special_groups():
        var center:Vector2i = group["center"]
        if not centers.has(center):
            centers.append(center)
    return centers

func blast_area(centers:Array[Vector2i]) -> Dictionary:
    var area := {}
    for center in centers:
        for dy in range(-1,3):
            for dx in range(-1,3):
                var p := center + Vector2i(dx,dy)
                if p.x >= 0 and p.x < W and p.y >= 0 and p.y < H:
                    area[p] = true
    return area

func effect_particle(at:Vector2, size:Vector2, tint:Color, rounded:bool = true) -> TextureRect:
    var particle := TextureRect.new()
    particle.texture = load("res://assets/glow.png")
    particle.modulate = tint
    particle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    particle.stretch_mode = TextureRect.STRETCH_SCALE
    particle.position = at - size * 0.5
    particle.size = size
    particle.pivot_offset = size * 0.5
    particle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    particle.z_index = 18
    animation_layer.add_child(particle)
    return particle

# Beer-specific 5-match: pressurize bottle, throw real glass shards toward
# the same 4x4 cells that blast_area() removes, and spray foamy bubbles.
func beer_shard(origin:Vector2, target:Vector2, kind:int, delay:float) -> void:
    var shard := Polygon2D.new()
    var radius := randf_range(13.0,23.0)
    shard.polygon = PackedVector2Array([
        Vector2(-radius * 0.4,-radius * 0.95),
        Vector2(radius * 0.8,-radius * 0.35),
        Vector2(radius * 0.35,radius),
        Vector2(-radius * 0.7,radius * 0.25)
    ])
    shard.color = Color("#58f68c") if kind == 1 else Color("#bc6b29")
    shard.position = origin
    shard.rotation = randf_range(-PI,PI)
    shard.z_index = 25
    animation_layer.add_child(shard)
    var glint := Line2D.new()
    glint.points = PackedVector2Array([Vector2(-radius * 0.35,-radius * 0.6),Vector2(radius * 0.25,radius * 0.4)])
    glint.width = 2.5
    glint.default_color = Color(0.95,1.0,0.87,0.9)
    shard.add_child(glint)
    var travel := create_tween().set_parallel(true)
    travel.tween_property(shard,"position",target,BLAST_FLASH_TIME * 0.75).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    travel.tween_property(shard,"rotation",shard.rotation + randf_range(3.0,7.0),BLAST_FLASH_TIME).set_delay(delay)
    travel.tween_property(shard,"modulate:a",0.0,BLAST_FLASH_TIME * 0.35).set_delay(delay + BLAST_FLASH_TIME * 0.65)
    travel.finished.connect(shard.queue_free)

func beer_foam(origin:Vector2, cell_size:Vector2) -> void:
    for j in range(46):
        var angle := TAU * float(j) / 46.0 + randf_range(-0.2,0.2)
        var direction := Vector2(cos(angle),sin(angle))
        var distance := randf_range(cell_size.x * 0.65,cell_size.x * 3.2)
        var diameter := randf_range(8.0,23.0)
        var tint := Color("#fff9df") if j % 4 != 0 else Color("#e6bc62")
        tint.a = randf_range(0.75,1.0)
        var bubble := effect_particle(origin,Vector2(diameter,diameter),tint)
        bubble.z_index = 23
        var motion := create_tween().set_parallel(true)
        motion.tween_property(bubble,"position",origin + direction * distance - Vector2.ONE * diameter * 0.5,BLAST_FLASH_TIME * randf_range(0.85,1.4)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        motion.tween_property(bubble,"modulate:a",0.0,BLAST_FLASH_TIME * 0.8).set_delay(BLAST_FLASH_TIME * 0.35)
        motion.finished.connect(bubble.queue_free)

func play_five_explosions(centers:Array[Vector2i]) -> void:
    var charging: Array[TextureRect] = []
    var charge := create_tween().set_parallel(true)
    charge.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    for center in centers:
        var kind:int = board[center.y][center.x]
        var rect := tile_rect(center)
        var sprite := floating_icon(kind,rect.position,rect.size)
        sprite.z_index = 15
        set_art_visible(center,false)
        charging.append(sprite)
        if kind == 1 or kind == 2:
            # Stretch horizontally to simulate a swelling, pressurized bottle.
            charge.tween_property(sprite,"scale",Vector2(1.95,1.35),BLAST_CHARGE_TIME).set_trans(Tween.TRANS_BACK)
            charge.tween_property(sprite,"rotation",0.09,BLAST_CHARGE_TIME)
            for j in range(9):
                var p := rect.position + rect.size * Vector2(randf_range(0.28,0.72),randf_range(0.3,0.8))
                var fizz := effect_particle(p,Vector2(6,6),Color(1.0,0.94,0.65,0.9))
                var rise := create_tween().set_parallel(true)
                rise.tween_property(fizz,"position",p - Vector2(0,randf_range(15.0,45.0)),BLAST_CHARGE_TIME)
                rise.tween_property(fizz,"modulate:a",0.0,BLAST_CHARGE_TIME)
                rise.finished.connect(fizz.queue_free)
        else:
            charge.tween_property(sprite,"scale",Vector2(1.65,1.65),BLAST_CHARGE_TIME)
            if kind == 0:
                charge.tween_property(sprite,"modulate",Color(1.0,0.17,0.14,1.0),BLAST_CHARGE_TIME)
            else:
                charge.tween_property(sprite,"rotation",0.12,BLAST_CHARGE_TIME)
            if kind == 0:
                for side in [-1,1]:
                    for j in range(4):
                        var start := rect.position + rect.size * Vector2(0.5 + float(side)*0.28,0.34)
                        var puff := effect_particle(start,Vector2(8.0+j*2.0,8.0+j*2.0),Color(0.93,0.95,1.0,0.85))
                        var drift := create_tween().set_parallel(true)
                        drift.tween_property(puff,"position",start + Vector2(float(side)*(14+j*11),-18-j*15),BLAST_CHARGE_TIME)
                        drift.tween_property(puff,"modulate:a",0.0,BLAST_CHARGE_TIME)
                        drift.finished.connect(puff.queue_free)
    await charge.finished
    var burst := create_tween().set_parallel(true)
    burst.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    var affected := blast_area(centers)
    for i in range(centers.size()):
        var kind:int = board[centers[i].y][centers[i].x]
        var rect := tile_rect(centers[i])
        var origin := rect.position + rect.size * 0.5
        var flash_color: Color = COLORS[kind]
        flash_color.a = 0.72
        var flash := effect_particle(origin,rect.size * 1.1,flash_color)
        burst.tween_property(flash,"scale",Vector2(5.0,5.0),BLAST_FLASH_TIME)
        burst.tween_property(flash,"modulate:a",0.0,BLAST_FLASH_TIME)
        burst.finished.connect(flash.queue_free)
        burst.tween_property(charging[i],"scale",Vector2(0.08,0.08),BLAST_FLASH_TIME * 0.65)
        burst.tween_property(charging[i],"modulate:a",0.0,BLAST_FLASH_TIME * 0.65)
        if kind == 1 or kind == 2:
            beer_foam(origin,rect.size)
            # Every targeted cell gets a visible shard impact.
            for cell in affected.keys():
                var target_rect := tile_rect(cell)
                var target := target_rect.position + target_rect.size * 0.5
                beer_shard(origin,target,kind,randf_range(0.0,0.10))
            for j in range(12):
                var angle := TAU * float(j) / 12.0
                var distance := randf_range(rect.size.x * 1.4,rect.size.x * 3.4)
                beer_shard(origin,origin + Vector2(cos(angle),sin(angle)) * distance,kind,0.0)
        else:
            for j in range(28):
                var angle := TAU * float(j) / 28.0 + randf_range(-0.15,0.15)
                var distance := randf_range(rect.size.x * 0.85,rect.size.x * 2.5)
                var direction := Vector2(cos(angle),sin(angle))
                var particle_size := Vector2(8,12)
                var tint := Color("#ff733a")
                if kind == 3:
                    tint = Color("#f4eee0")
                    particle_size = Vector2(14,8)
                elif kind == 4:
                    tint = Color("#f7d94c")
                    particle_size = Vector2(8,16)
                var particle := effect_particle(origin,particle_size,tint)
                particle.rotation = angle if kind != 3 else randf_range(-0.4,0.4)
                var target := origin + direction * distance - particle_size * 0.5
                burst.tween_property(particle,"position",target,BLAST_FLASH_TIME)
                burst.tween_property(particle,"modulate:a",0.0,BLAST_FLASH_TIME)
                if kind == 4:
                    burst.tween_property(particle,"scale",Vector2(2.4,0.6),BLAST_FLASH_TIME)
                burst.finished.connect(particle.queue_free)
    await burst.finished
    for sprite in charging:
        sprite.queue_free()

func clear_hits_animated(hits:Dictionary) -> void:
    score += hits.size() * 10
    score_label.text = "Очки: %d" % score
    var fade := create_tween().set_parallel(true)
    var sprites: Array[TextureRect] = []
    for p in hits.keys():
        var rect := tile_rect(p)
        var sprite := floating_icon(board[p.y][p.x],rect.position,rect.size)
        sprites.append(sprite)
        set_art_visible(p,false)
        fade.tween_property(sprite,"scale",Vector2(0.05,0.05),CLEAR_TIME)
        fade.tween_property(sprite,"modulate:a",0.0,CLEAR_TIME)
    await fade.finished
    for sprite in sprites:
        sprite.queue_free()
    for p in hits.keys():
        board[p.y][p.x] = -1
    await fall_animated()

func resolve_animated() -> void:
    var combo := 0
    var explosions := 0
    while true:
        var hits := find_matches()
        var groups := special_groups()
        var fours := four_juice_groups()
        if hits.is_empty() and groups.is_empty() and fours.is_empty():
            break
        combo += 1
        var centers: Array[Vector2i] = []
        for group in groups:
            var center:Vector2i = group["center"]
            if not centers.has(center):
                centers.append(center)
            for p in group["cells"]:
                hits[p] = true
        var gold_spawns := {}
        for four in fours:
            var spawn:Vector2i = four[1]
            var blocked := false
            for p in four:
                if centers.has(p):
                    blocked = true
            if blocked:
                continue
            # Keep one of the four tiles and turn it gold after clearing.
            gold_spawns[spawn] = true
            for p in four:
                if p != spawn:
                    hits[p] = true
            hits.erase(spawn)
        if not centers.is_empty():
            explosions += centers.size()
            await play_five_explosions(centers)
            var area := blast_area(centers)
            for p in area.keys():
                hits[p] = true
                gold_spawns.erase(p)
        for spawn in gold_spawns.keys():
            hits.erase(spawn)
        score += hits.size() * 10 * combo
        score_label.text = "Очки: %d" % score
        moves_label.text = "Ходы: %d" % moves
        var fade := create_tween().set_parallel(true)
        fade.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
        var sprites: Array[TextureRect] = []
        for p in hits.keys():
            var pos:Vector2i = p
            # Explosion sprites are already hidden, but all affected cells still clear.
            var rect := tile_rect(pos)
            var sprite := floating_icon(board[pos.y][pos.x],rect.position,rect.size)
            sprite.z_index = 12
            sprites.append(sprite)
            set_art_visible(pos,false)
            fade.tween_property(sprite,"scale",Vector2(1.18,1.18),CLEAR_TIME * 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
            fade.tween_property(sprite,"scale",Vector2(0.05,0.05),CLEAR_TIME * 0.64).set_delay(CLEAR_TIME * 0.36)
            fade.tween_property(sprite,"modulate:a",0.0,CLEAR_TIME).set_delay(CLEAR_TIME * 0.12)
            var center := rect.position + rect.size * 0.5
            for j in range(5):
                var angle := TAU * float(j) / 5.0 + randf_range(-0.2,0.2)
                var particle := effect_particle(center,Vector2(16,16),COLORS[board[pos.y][pos.x]])
                fade.tween_property(particle,"position",center + Vector2(cos(angle),sin(angle)) * rect.size.x * 0.65,CLEAR_TIME)
                fade.tween_property(particle,"modulate:a",0.0,CLEAR_TIME)
                fade.finished.connect(particle.queue_free)
        await fade.finished
        for sprite in sprites:
            sprite.queue_free()
        for p in hits.keys():
            board[p.y][p.x] = -1
        for spawn in gold_spawns.keys():
            board[spawn.y][spawn.x] = GOLD
        await fall_animated()
    if explosions > 0:
        message_label.text = "ВЗРЫВ x%d! Комбо x%d!" % [explosions,combo]
    else:
        message_label.text = "Комбо x%d!" % combo if combo > 1 else "Отлично! Собирай дальше"

func fall_animated() -> void:
    var movers: Array[TextureRect] = []
    var targets: Array[Vector2] = []
    var destinations: Array[Vector2i] = []
    var next_board: Array = []
    for y in range(H):
        var row := []
        row.resize(W)
        row.fill(-1)
        next_board.append(row)
    for x in range(W):
        var dest_y := H - 1
        for source_y in range(H-1,-1,-1):
            var kind:int = board[source_y][x]
            if kind < 0:
                continue
            next_board[dest_y][x] = kind
            if dest_y != source_y:
                var source := Vector2i(x,source_y)
                var destination := Vector2i(x,dest_y)
                var source_rect := tile_rect(source)
                var destination_rect := tile_rect(destination)
                movers.append(floating_icon(kind,source_rect.position,source_rect.size))
                targets.append(destination_rect.position)
                destinations.append(destination)
                set_art_visible(source,false)
            dest_y -= 1
        for y in range(dest_y,-1,-1):
            var kind:int = randi_range(0,KINDS-1)
            next_board[y][x] = kind
            var destination := Vector2i(x,y)
            var rect := tile_rect(destination)
            var offset := float(y-dest_y-1) * rect.size.y
            movers.append(floating_icon(kind,rect.position - Vector2(0,rect.size.y * 1.4 + offset),rect.size))
            targets.append(rect.position)
            destinations.append(destination)
    board = next_board
    refresh()
    for destination in destinations:
        set_art_visible(destination,false)
    if not movers.is_empty():
        var fall := create_tween().set_parallel(true)
        fall.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
        for i in range(movers.size()):
            fall.tween_property(movers[i],"position",targets[i],FALL_TIME)
        await fall.finished
        for sprite in movers:
            sprite.queue_free()
    for y in range(H):
        for x in range(W):
            set_art_visible(Vector2i(x,y),true)

func swap(a:Vector2i,b:Vector2i) -> void:
    var v:int = board[a.y][a.x]
    board[a.y][a.x] = board[b.y][b.x]
    board[b.y][b.x] = v

func find_matches() -> Dictionary:
    var hits := {}
    for y in range(H):
        var x := 0
        while x < W:
            var e := x+1
            while e < W and board[y][e] == board[y][x]:
                e += 1
            if board[y][x] >= 0 and board[y][x] != GOLD and e-x >= 3:
                for i in range(x,e):
                    hits[Vector2i(i,y)] = true
            x = e
    for x in range(W):
        var y := 0
        while y < H:
            var e := y+1
            while e < H and board[e][x] == board[y][x]:
                e += 1
            if board[y][x] >= 0 and board[y][x] != GOLD and e-y >= 3:
                for i in range(y,e):
                    hits[Vector2i(x,i)] = true
            y = e
    return hits

func refresh() -> void:
    score_label.text = "Очки: %d" % score
    moves_label.text = "Ходы: %d" % moves
    for y in range(H):
        for x in range(W):
            var tile:Button = tiles[y][x]
            var kind:int = board[y][x]
            var art:TextureRect = tile.get_node("Art")
            art.texture = juice_blink_frames[0] if (kind == 0 or kind == GOLD) and juice_blink_frames.size() == 3 else icons[kind]
            art.modulate = Color.WHITE
            if kind == GOLD or kind == 0:
                var wanted_shader:Shader = golden_material.shader if kind == GOLD else blink_shader
                var existing:ShaderMaterial = art.material as ShaderMaterial
                if existing == null or existing.shader != wanted_shader:
                    existing = ShaderMaterial.new()
                    existing.shader = wanted_shader
                    art.material = existing
            else:
                art.material = null
            var style := StyleBoxFlat.new()
            style.bg_color = Color(0.0,0.0,0.0,0.0)
            style.set_border_width_all(0)
            style.set_corner_radius_all(0)
            style.shadow_size = 0
            tile.add_theme_stylebox_override("normal",style)
            tile.add_theme_stylebox_override("hover",style)
            tile.add_theme_stylebox_override("pressed",style)
            tile.add_theme_stylebox_override("focus",style)
            tile.add_theme_stylebox_override("disabled",style)
            var glow:TextureRect = tile.get_node("Glow")
            glow.modulate.a = 0.88 if kind == GOLD else (0.24 if selected != Vector2i(x,y) else 0.62)
            glow.self_modulate = COLORS[kind]
