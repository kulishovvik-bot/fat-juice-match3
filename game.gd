extends Control

const W = 6
const H = 6
const ICON_PATHS = ["res://assets/juice.png", "res://assets/zhigulevskoe.png", "res://assets/ohota.png", "res://assets/corvus.png", "res://assets/energy.png"]
const KINDS = 5
const GOLD = 5 # Gold variants occupy 5..9, matching the five base kinds
const COLORS = [Color("#e9b44c"),Color("#38a856"),Color("#a16d47"),Color("#d73547"),Color("#e6c14d"),Color("#ffd700"),Color("#ffd700"),Color("#ffd700"),Color("#ffd700"),Color("#ffd700")]
var icons: Array[Texture2D] = []
var approved_gold_texture: Texture2D
var approved_play_texture: Texture2D
var golden_material: ShaderMaterial
var emerald_material: ShaderMaterial
var coin_icon_viewport: SubViewport
var level := 1
var highest_completed := 0
var emerald_count := 0
var level_target := 1000
var level_label: Label
var target_label: Label
var emerald_label: Label
var emerald_icon: TextureRect
var victory_layer: Control
var game_finished := false
var successful_moves := 0
const SAVE_PATH = "user://golden_juice_progress.cfg"
var game_panel: VBoxContainer
var menu_layer: Control
var rules_layer: Control
var levels_layer: Control
var levels_grid: GridContainer
var level_buttons: Array[Button] = []
var level_buttons_created := false
var max_level_buttons := 60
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
var transition_layer: Control
var transition_dim: ColorRect
var transition_flash: ColorRect
var transition_title: Label
var transitioning := false
var last_player_destination := Vector2i(-1,-1)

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
    # Same gentle wobble as the bottles, for Juice and every other tile.
    var tilt:float = deg_to_rad(idle_rng.randf_range(2.0,3.8))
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


func _ready() -> void:
    for path in ICON_PATHS:
        icons.append(load(path))
    # Use the imported texture directly; avoid GPU texture readback on Android.
    for kind in range(KINDS):
        icons.append(icons[kind])
    golden_material = ShaderMaterial.new()
    golden_material.shader = load("res://gold_juice.gdshader")
    emerald_material = ShaderMaterial.new()
    emerald_material.shader = load("res://emerald_juice.gdshader")
    load_progress()
    idle_rng.randomize()
    build_ui()
    reset_idle_clocks()
    build_menu()
    build_transition_layer()
    new_game()
    show_menu()

func four_gold_groups() -> Array:
    var groups: Array = []
    for kind in range(KINDS):
        for y in range(H):
            for x in range(W - 3):
                if x > 0 and board[y][x - 1] == kind:
                    continue
                if x + 4 < W and board[y][x + 4] == kind:
                    continue
                if board[y][x] == kind and board[y][x + 1] == kind and board[y][x + 2] == kind and board[y][x + 3] == kind:
                    groups.append({"kind":kind,"cells":[Vector2i(x,y),Vector2i(x+1,y),Vector2i(x+2,y),Vector2i(x+3,y)]})
        for x in range(W):
            for y in range(H - 3):
                if y > 0 and board[y - 1][x] == kind:
                    continue
                if y + 4 < H and board[y + 4][x] == kind:
                    continue
                if board[y][x] == kind and board[y + 1][x] == kind and board[y + 2][x] == kind and board[y + 3][x] == kind:
                    groups.append({"kind":kind,"cells":[Vector2i(x,y),Vector2i(x,y+1),Vector2i(x,y+2),Vector2i(x,y+3)]})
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
    var sprite := floating_icon(board[center.y][center.x],rect.position,rect.size)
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
    logo_top.custom_minimum_size = Vector2(640, 160)
    panel.add_child(logo_top)
    var top_info := HBoxContainer.new()
    top_info.alignment = BoxContainer.ALIGNMENT_CENTER
    panel.add_child(top_info)
    level_label = Label.new()
    level_label.add_theme_font_size_override("font_size",32)
    level_label.add_theme_font_override("font",load("res://assets/menu_font.ttf"))
    level_label.add_theme_color_override("font_color",Color("#ffdd6c"))
    level_label.add_theme_color_override("font_shadow_color",Color("#623208"))
    level_label.add_theme_constant_override("shadow_offset_x",3)
    level_label.add_theme_constant_override("shadow_offset_y",4)
    level_label.add_theme_color_override("font_outline_color",Color("#a05d0c"))
    level_label.add_theme_constant_override("outline_size",3)
    level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top_info.add_child(level_label)
    var emerald_box := HBoxContainer.new()
    emerald_box.add_theme_constant_override("separation",5)
    top_info.add_child(emerald_box)
    emerald_icon = TextureRect.new()
    var icon_coin := create_emerald_coin(192)
    coin_icon_viewport = icon_coin["viewport"] as SubViewport
    emerald_icon.texture = coin_icon_viewport.get_texture()
    emerald_icon.custom_minimum_size = Vector2(48,48)
    emerald_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    emerald_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    emerald_box.add_child(emerald_icon)
    emerald_label = Label.new()
    emerald_label.add_theme_font_size_override("font_size",28)
    emerald_box.add_child(emerald_label)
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
    target_label = Label.new()
    target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    target_label.add_theme_font_size_override("font_size",23)
    panel.add_child(target_label)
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
    var restart := make_menu_button("НОВАЯ ИГРА",new_game)
    restart.custom_minimum_size = Vector2(430,72)
    panel.add_child(restart)
    var menu_button := make_menu_button("ГЛАВНОЕ МЕНЮ",show_menu)
    menu_button.custom_minimum_size = Vector2(430,68)
    panel.add_child(menu_button)
    build_victory_ui()

func make_logo() -> Control:
    var holder := Control.new()
    holder.custom_minimum_size = Vector2(640, 205)
    holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    var image := TextureRect.new()
    image.texture = load("res://assets/golden_logo.png")
    image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    image.mouse_filter = Control.MOUSE_FILTER_IGNORE
    holder.add_child(image)
    return holder

func approved_gold_image(blank_center:bool) -> Texture2D:
    if blank_center and approved_gold_texture != null:
        return approved_gold_texture
    if not blank_center and approved_play_texture != null:
        return approved_play_texture
    var image := (load("res://assets/approved_gold_button.jpg") as Texture2D).get_image()
    image.convert(Image.FORMAT_RGBA8)
    var width := image.get_width()
    var height := image.get_height()
    for y in range(height):
        for x in range(width):
            var p := image.get_pixel(x,y)
            var u := float(x)/float(width)
            var v := float(y)/float(height)
            if blank_center and u > 0.21 and u < 0.79 and v > 0.17 and v < 0.82:
                var sample_y := clampi(int(float(height)*(0.12+0.065*sin(float(x)*0.071+float(y)*0.11))),1,height-2)
                p = image.get_pixel(x,sample_y)
            if p.r > 0.91 and p.g > 0.91 and p.b > 0.91 and absf(p.r-p.g) < 0.045:
                p.a = 0.0
            image.set_pixel(x,y,p)
    var result := ImageTexture.create_from_image(image)
    if blank_center:
        approved_gold_texture = result
    else:
        approved_play_texture = result
    return result

func make_menu_button(text_value:String, callback:Callable) -> Button:
    var btn := Button.new()
    var is_play := text_value == "ИГРАТЬ"
    btn.text = "" if is_play else text_value
    btn.custom_minimum_size = Vector2(430,104)
    btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    btn.add_theme_font_size_override("font_size",32 if text_value.length() > 8 else 39)
    btn.add_theme_font_override("font",load("res://assets/menu_font.ttf"))
    btn.add_theme_color_override("font_color",Color("#4a1b00"))
    btn.add_theme_color_override("font_outline_color",Color("#f9bb40"))
    btn.add_theme_constant_override("outline_size",3)
    btn.add_theme_color_override("font_hover_color",Color("#532100"))
    btn.add_theme_color_override("font_pressed_color",Color("#331400"))
    btn.add_theme_color_override("font_shadow_color",Color("#6b2b00"))
    btn.add_theme_constant_override("shadow_offset_x",2)
    btn.add_theme_constant_override("shadow_offset_y",3)
    var normal := StyleBoxTexture.new()
    normal.texture = approved_gold_image(not is_play)
    normal.texture_margin_left = 25
    normal.texture_margin_right = 25
    normal.texture_margin_top = 18
    normal.texture_margin_bottom = 18
    normal.content_margin_left = 20
    normal.content_margin_right = 20
    normal.content_margin_top = 10
    normal.content_margin_bottom = 10
    var hover := normal.duplicate() as StyleBoxTexture
    hover.modulate_color = Color(1.09,1.08,1.02,1)
    var pressed := normal.duplicate() as StyleBoxTexture
    pressed.modulate_color = Color(0.76,0.72,0.65,1)
    var disabled := normal.duplicate() as StyleBoxTexture
    disabled.modulate_color = Color(0.55,0.53,0.49,1)
    btn.add_theme_stylebox_override("normal",normal)
    btn.add_theme_stylebox_override("hover",hover)
    btn.add_theme_stylebox_override("pressed",pressed)
    btn.add_theme_stylebox_override("focus",normal)
    btn.add_theme_stylebox_override("disabled",disabled)
    btn.focus_mode = Control.FOCUS_NONE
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
    greeting.add_theme_font_override("font",load("res://assets/menu_font.ttf"))
    greeting.add_theme_color_override("font_color",Color("#ffd36a"))
    greeting.add_theme_color_override("font_outline_color",Color("#743308"))
    greeting.add_theme_constant_override("outline_size",3)
    stack.add_child(greeting)
    stack.add_child(make_menu_button("ИГРАТЬ", start_game))
    stack.add_child(make_menu_button("УРОВЕНЬ", show_levels))
    stack.add_child(make_menu_button("ПРАВИЛА ИГРЫ", show_rules))
    build_levels_ui()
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
    rules.text = "Соединяй одинаковые фишки, меняя местами соседние.\n\n3 в ряд — фишки исчезают, ты получаешь очки.\n\n4 одинаковые фишки в ряд — золотая версия этой фишки.\n\nПередвинь любую золотую фишку — взрыв 3×3.\n\n5 одинаковых фишек — мощная комбинация.\nДля пивных бутылок — взрыв области 4×4.\n\nПроходи уровни, набирая нужные очки за отведённые ходы.\\nЗа каждый новый пройденный уровень получи изумрудного Джуса!"
    rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    rules.add_theme_font_size_override("font_size", 23)
    rules_stack.add_child(rules)
    rules_stack.add_child(make_menu_button("НАЗАД", show_menu))

func show_menu() -> void:
    if animating:
        return
    game_panel.visible = false
    if victory_layer != null:
        victory_layer.visible = false
    if levels_layer != null:
        levels_layer.visible = false
    menu_layer.visible = true
    rules_layer.visible = false
    if levels_layer != null:
        levels_layer.visible = false

func show_rules() -> void:
    menu_layer.visible = false
    rules_layer.visible = true

func start_game() -> void:
    level = highest_completed + 1
    open_level(level)

func open_level(chosen_level:int) -> void:
    if animating or transitioning or chosen_level < 1 or chosen_level > highest_completed + 1:
        return
    transition_to_level(chosen_level)

func build_transition_layer() -> void:
    transition_layer = Control.new()
    transition_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    transition_layer.mouse_filter = Control.MOUSE_FILTER_STOP
    transition_layer.visible = false
    add_child(transition_layer)
    transition_dim = ColorRect.new()
    transition_dim.color = Color(0.055,0.015,0.10,0.0)
    transition_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    transition_layer.add_child(transition_dim)
    transition_flash = ColorRect.new()
    transition_flash.color = Color(1.0,0.78,0.26,0.0)
    transition_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    transition_layer.add_child(transition_flash)
    transition_title = Label.new()
    transition_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    transition_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    transition_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    transition_title.add_theme_font_override("font",load("res://assets/menu_font.ttf"))
    transition_title.add_theme_font_size_override("font_size",57)
    transition_title.add_theme_color_override("font_color",Color("#ffe681"))
    transition_title.add_theme_color_override("font_outline_color",Color("#8c4207"))
    transition_title.add_theme_constant_override("outline_size",5)
    transition_layer.add_child(transition_title)

func transition_to_level(chosen_level:int) -> void:
    if transitioning:
        return
    transitioning = true
    transition_layer.visible = true
    transition_title.text = "УРОВЕНЬ %d" % chosen_level
    transition_title.modulate.a = 0.0
    transition_title.scale = Vector2(1.16,1.16)
    transition_title.pivot_offset = get_viewport_rect().size * 0.5
    transition_dim.color.a = 0.0
    transition_flash.color.a = 0.0
    var darken := create_tween().set_parallel(true)
    darken.tween_property(transition_dim,"color:a",0.92,0.23)
    darken.tween_property(transition_flash,"color:a",0.82,0.23).set_trans(Tween.TRANS_CUBIC)
    await darken.finished
    level = chosen_level
    save_progress()
    menu_layer.visible = false
    rules_layer.visible = false
    if levels_layer != null:
        levels_layer.visible = false
    game_panel.visible = true
    new_game()
    var reveal := create_tween().set_parallel(true)
    reveal.tween_property(transition_flash,"color:a",0.0,0.35)
    reveal.tween_property(transition_title,"modulate:a",1.0,0.22)
    reveal.tween_property(transition_title,"scale",Vector2.ONE,0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    await reveal.finished
    await get_tree().create_timer(0.19).timeout
    var finish := create_tween().set_parallel(true)
    finish.tween_property(transition_dim,"color:a",0.0,0.32)
    finish.tween_property(transition_title,"modulate:a",0.0,0.25)
    await finish.finished
    transition_layer.visible = false
    transitioning = false

func build_levels_ui() -> void:
    levels_layer = Control.new()
    levels_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    levels_layer.visible = false
    add_child(levels_layer)
    var shade := ColorRect.new()
    shade.color = Color(0.035,0.02,0.09,0.96)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    levels_layer.add_child(shade)
    var stack := VBoxContainer.new()
    stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    stack.offset_left = 22
    stack.offset_right = -22
    stack.offset_top = 65
    stack.offset_bottom = -45
    stack.add_theme_constant_override("separation",22)
    levels_layer.add_child(stack)
    var heading := Label.new()
    heading.text = "ВЫБОР УРОВНЯ"
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size",38)
    heading.add_theme_font_override("font",load("res://assets/menu_font.ttf"))
    heading.add_theme_color_override("font_outline_color",Color("#683007"))
    heading.add_theme_constant_override("outline_size",4)
    heading.add_theme_color_override("font_color",Color("#ffe08a"))
    stack.add_child(heading)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.scroll_deadzone = 12
    scroll.follow_focus = false
    stack.add_child(scroll)
    levels_grid = GridContainer.new()
    levels_grid.columns = 4
    levels_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    levels_grid.add_theme_constant_override("h_separation",10)
    levels_grid.add_theme_constant_override("v_separation",12)
    scroll.add_child(levels_grid)
    stack.add_child(make_menu_button("НАЗАД",show_menu))
    call_deferred("ensure_level_buttons")

func ensure_level_buttons() -> void:
    var required := maxi(max_level_buttons,highest_completed + 8)
    if level_buttons.size() >= required:
        return
    for number in range(level_buttons.size() + 1,required + 1):
        var btn := make_menu_button(str(number),open_level.bind(number))
        btn.custom_minimum_size = Vector2(125,110)
        btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        btn.mouse_filter = Control.MOUSE_FILTER_PASS
        btn.add_theme_font_size_override("font_size",32)
        levels_grid.add_child(btn)
        level_buttons.append(btn)

func update_level_buttons() -> void:
    for i in range(level_buttons.size()):
        var number := i + 1
        var btn := level_buttons[i]
        var unlocked := number <= highest_completed + 1
        var passed := number <= highest_completed
        btn.disabled = not unlocked
        btn.text = ("◆ %d" % number) if passed else (str(number) if unlocked else "✦ %d" % number)
        btn.add_theme_color_override("font_color",Color("#663405") if unlocked else Color("#876f4c"))
        btn.add_theme_color_override("font_disabled_color",Color("#79674b"))
        btn.add_theme_color_override("font_shadow_color",Color("#ffdf88") if unlocked else Color("#a88c5d"))
        var style := btn.get_theme_stylebox("normal") as StyleBoxTexture
        if style != null:
            var gold := style.duplicate() as StyleBoxTexture
            gold.modulate_color = Color.WHITE if unlocked else Color(0.58,0.54,0.47)
            btn.add_theme_stylebox_override("normal",gold)
            btn.add_theme_stylebox_override("disabled",gold)

func show_levels() -> void:
    # Construct once; later openings only change visibility and unlock styling.
    ensure_level_buttons()
    update_level_buttons()
    menu_layer.visible = false
    rules_layer.visible = false
    levels_layer.visible = true

func new_game() -> void:
    if animating:
        return
    selected = Vector2i(-1,-1)
    score = 0
    moves = maxi(10,30 - (level-1)*3)
    level_target = 1000 + (level-1)*300
    successful_moves = 0
    game_finished = false
    if victory_layer != null:
        victory_layer.visible = false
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
    if animating or moves <= 0 or game_finished:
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
    if animating or moves <= 0 or game_finished:
        return
    animating = true
    selected = Vector2i(-1,-1)
    refresh()
    await play_swap(a,b)
    swap(a,b)
    last_player_destination = b
    refresh()
    if board[b.y][b.x] >= GOLD or board[a.y][a.x] >= GOLD:
        moves -= 1
        var gold_center := b if board[b.y][b.x] >= GOLD else a
        await activate_gold(gold_center)
        var gold_hits := gold_area(gold_center)
        await clear_hits_animated(gold_hits)
        await resolve_animated()
        await check_level_end()
    elif find_matches().is_empty() and special_groups().is_empty() and four_gold_groups().is_empty():
        message_label.text = "Нужна комбинация из трёх!"
        await play_swap(a,b)
        swap(a,b)
    else:
        moves -= 1
        await resolve_animated()
        await check_level_end()
    last_player_destination = Vector2i(-1,-1)
    animating = false
    refresh()

func tile_rect(p:Vector2i) -> Rect2:
    var rect:Rect2 = (tiles[p.y][p.x] as Button).get_global_rect()
    return Rect2(rect.position - animation_layer.global_position, rect.size)

func floating_icon(kind:int, at:Vector2, dimensions:Vector2) -> TextureRect:
    var sprite := TextureRect.new()
    sprite.texture = icons[kind]
    if kind >= GOLD:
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
                            if kind < 0 or kind >= GOLD or board[q.y][q.x] != kind:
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
    score += hits.size() * 10 * score_multiplier()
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

func animate_gold_transformation(cell:Vector2i) -> void:
    var rect := tile_rect(cell)
    var center := rect.position + rect.size * 0.5
    var glow := effect_particle(center,rect.size * 1.15,Color("#ffe681"))
    glow.z_index = 24
    var flash := create_tween().set_parallel(true)
    flash.tween_property(glow,"scale",Vector2(2.2,2.2),0.34).set_trans(Tween.TRANS_BACK)
    flash.tween_property(glow,"modulate:a",0.0,0.34)
    await flash.finished
    glow.queue_free()

func resolve_animated() -> void:
    var combo := 0
    var explosions := 0
    while true:
        var hits := find_matches()
        var groups := special_groups()
        var fours := four_gold_groups()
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
            var cells:Array = four["cells"]
            var spawn:Vector2i = cells[1]
            if combo == 1 and cells.has(last_player_destination):
                spawn = last_player_destination
            var blocked := false
            for p in cells:
                if centers.has(p):
                    blocked = true
            if blocked:
                continue
            if gold_spawns.has(spawn):
                continue
            # Keep one of the four tiles and turn it gold after clearing.
            gold_spawns[spawn] = GOLD + int(four["kind"])
            for p in cells:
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
        # Reward player-triggered matches; cap cascade amplification.
        var cascade_factor := 1.0 if combo == 1 else 0.60
        score += roundi(float(hits.size() * 10 * score_multiplier()) * cascade_factor)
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
            board[spawn.y][spawn.x] = int(gold_spawns[spawn])
        refresh()
        for spawn in gold_spawns.keys():
            await animate_gold_transformation(spawn)
        await fall_animated()
    if explosions > 0:
        message_label.text = "ВЗРЫВ x%d! Комбо x%d!" % [explosions,combo]
    else:
        message_label.text = "Комбо x%d!" % combo if combo > 1 else "Отлично! Собирай дальше"

func pick_refill_kind(next_board:Array,x:int,y:int) -> int:
    # Favor colors that do not instantly create three in a row.
    # A small chance of a natural cascade remains for excitement.
    if randf() < 0.18:
        return randi_range(0,KINDS-1)
    var choices: Array[int] = []
    for kind in range(KINDS):
        if x >= 2 and next_board[y][x-1] == kind and next_board[y][x-2] == kind:
            continue
        if y >= 2 and next_board[y-1][x] == kind and next_board[y-2][x] == kind:
            continue
        if y + 2 < H and next_board[y+1][x] == kind and next_board[y+2][x] == kind:
            continue
        if y >= 1 and y + 1 < H and next_board[y-1][x] == kind and next_board[y+1][x] == kind:
            continue
        choices.append(kind)
    return choices.pick_random() if not choices.is_empty() else randi_range(0,KINDS-1)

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
            var kind:int = pick_refill_kind(next_board,x,y)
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
            if board[y][x] >= 0 and board[y][x] < GOLD and e-x >= 3:
                for i in range(x,e):
                    hits[Vector2i(i,y)] = true
            x = e
    for x in range(W):
        var y := 0
        while y < H:
            var e := y+1
            while e < H and board[e][x] == board[y][x]:
                e += 1
            if board[y][x] >= 0 and board[y][x] < GOLD and e-y >= 3:
                for i in range(y,e):
                    hits[Vector2i(x,i)] = true
            y = e
    return hits

func refresh() -> void:
    level_label.text = "УРОВЕНЬ %d" % level
    target_label.text = "ЦЕЛЬ: %d / %d" % [score,level_target]
    emerald_label.text = "× %d" % emerald_count
    score_label.text = "Очки: %d" % score
    moves_label.text = "Ходы: %d" % moves
    for y in range(H):
        for x in range(W):
            var tile:Button = tiles[y][x]
            var kind:int = board[y][x]
            var art:TextureRect = tile.get_node("Art")
            art.texture = icons[kind]
            art.modulate = Color.WHITE
            if kind >= GOLD:
                var wanted_shader:Shader = golden_material.shader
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
            glow.modulate.a = 0.88 if kind >= GOLD else (0.24 if selected != Vector2i(x,y) else 0.62)
            glow.self_modulate = COLORS[kind]

func score_multiplier() -> int:
    # Scaling the reward with target/move ratio keeps late levels achievable.
    var turns := maxi(10,30 - (level-1)*3)
    var target := 1000 + (level-1)*300
    return maxi(1,ceili(float(target) / float(turns * 38)))

func load_progress() -> void:
    var config := ConfigFile.new()
    if config.load(SAVE_PATH) == OK:
        highest_completed = maxi(0,int(config.get_value("progress","highest_completed",0)))
        emerald_count = maxi(0,int(config.get_value("progress","emeralds",0)))
        level = maxi(1,int(config.get_value("progress","level",1)))

func save_progress() -> void:
    var config := ConfigFile.new()
    config.set_value("progress","highest_completed",highest_completed)
    config.set_value("progress","emeralds",emerald_count)
    config.set_value("progress","level",level)
    config.save(SAVE_PATH)

func check_level_end() -> void:
    successful_moves += 1
    # No automatic score floor: success must come from actual combinations.
    refresh()
    if score >= level_target:
        game_finished = true
        await award_level()
    elif moves <= 0:
        game_finished = true
        message_label.text = "ХОДЫ ЗАКОНЧИЛИСЬ — ПОПРОБУЙ ЕЩЁ!"
        victory_layer.visible = true
        victory_title.text = "НЕ ХВАТИЛО ОЧКОВ"
        victory_button.text = "ПОВТОРИТЬ УРОВЕНЬ"

var victory_title: Label
var victory_button: Button

func build_victory_ui() -> void:
    victory_layer = Control.new()
    victory_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    victory_layer.visible = false
    victory_layer.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(victory_layer)
    var shade := ColorRect.new()
    shade.color = Color(0.025,0.055,0.045,0.88)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    victory_layer.add_child(shade)
    var stack := VBoxContainer.new()
    stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    stack.alignment = BoxContainer.ALIGNMENT_CENTER
    stack.add_theme_constant_override("separation",30)
    victory_layer.add_child(stack)
    victory_title = Label.new()
    victory_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    victory_title.add_theme_font_size_override("font_size",43)
    victory_title.add_theme_color_override("font_color",Color("#8cffbb"))
    stack.add_child(victory_title)
    victory_button = make_menu_button("СЛЕДУЮЩИЙ УРОВЕНЬ",next_level)
    stack.add_child(victory_button)

func next_level() -> void:
    if animating or transitioning:
        return
    var chosen := level
    if score >= level_target:
        chosen = mini(level + 1,highest_completed + 1)
    transition_to_level(chosen)

func award_level() -> void:
    message_label.text = "УРОВЕНЬ ПРОЙДЕН!"
    if level > highest_completed:
        # Save before animation to prevent duplicate rewards after interruptions.
        highest_completed = level
        emerald_count += 1
        save_progress()
        await animate_emerald_reward()
    victory_title.text = "УРОВЕНЬ %d ПРОЙДЕН!" % level
    victory_button.text = "СЛЕДУЮЩИЙ УРОВЕНЬ"
    victory_layer.visible = true
    refresh()

func create_emerald_coin(resolution:int) -> Dictionary:
    # Render a genuine thick 3D emerald coin into a transparent 2D texture.
    var viewport := SubViewport.new()
    viewport.size = Vector2i(resolution,resolution)
    viewport.transparent_bg = true
    viewport.own_world_3d = true
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(viewport)
    var scene := Node3D.new()
    viewport.add_child(scene)
    var spinner := Node3D.new()
    scene.add_child(spinner)

    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 0.94
    cylinder.bottom_radius = 0.94
    cylinder.height = 0.43
    cylinder.radial_segments = 24
    cylinder.rings = 2
    var edge := MeshInstance3D.new()
    edge.mesh = cylinder
    edge.rotation.x = PI * 0.5
    var edge_material := StandardMaterial3D.new()
    edge_material.albedo_color = Color("#078b4c")
    edge_material.metallic = 0.53
    edge_material.roughness = 0.18
    edge_material.emission_enabled = true
    edge_material.emission = Color("#005e36")
    edge_material.emission_energy_multiplier = 0.35
    edge.material_override = edge_material
    spinner.add_child(edge)
    # Triangulated gemstone facets around the rim, not just a smooth cylinder.
    var facet_mesh := SurfaceTool.new()
    facet_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    var facets := 24
    for i in range(facets):
        var a0 := TAU * float(i) / float(facets)
        var a1 := TAU * float(i+1) / float(facets)
        var midpoint := (a0+a1)*0.5
        var shade := 0.62 + 0.36 * absf(sin(float(i)*2.71))
        var facet_color := Color(0.015*shade,0.72*shade,0.30*shade,1.0)
        var p0 := Vector3(cos(a0)*0.945,sin(a0)*0.945,-0.215)
        var p1 := Vector3(cos(a1)*0.945,sin(a1)*0.945,-0.215)
        var p2 := Vector3(cos(midpoint)*0.985,sin(midpoint)*0.985,0.0)
        var p3 := Vector3(cos(a0)*0.945,sin(a0)*0.945,0.215)
        var p4 := Vector3(cos(a1)*0.945,sin(a1)*0.945,0.215)
        for vertex in [p0,p1,p2,p3,p2,p1,p2,p3,p4]:
            facet_mesh.set_color(facet_color)
            facet_mesh.add_vertex(vertex)
    facet_mesh.generate_normals()
    var facet_instance := MeshInstance3D.new()
    facet_instance.mesh = facet_mesh.commit()
    var facet_material := StandardMaterial3D.new()
    facet_material.vertex_color_use_as_albedo = true
    facet_material.metallic = 0.38
    facet_material.roughness = 0.11
    facet_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    facet_instance.material_override = facet_material
    spinner.add_child(facet_instance)

    # Uneven natural emerald crystal on the front and back annular surface.
    # The smooth face is not part of this geometry and stays un-faceted.
    for side in range(2):
        var ring_surface := SurfaceTool.new()
        ring_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        var segments := 32
        var outer_radius := 0.955
        var inner_radius := 0.68
        var z_sign := 1.0 if side == 0 else -1.0
        for i in range(segments):
            var a0 := TAU * float(i) / float(segments)
            var a1 := TAU * float(i + 1) / float(segments)
            var mid := (a0+a1)*0.5
            var noise: float = sin(float(i)*12.9898)*43758.5453
            var frac: float = noise - floor(noise)
            var noise2: float = sin(float(i)*78.233)*15631.743
            var frac2: float = noise2 - floor(noise2)
            var inner: float = inner_radius + (frac-.5)*0.095
            var outer: float = outer_radius + (frac2-.5)*0.06
            var height_offset: float = (frac-.5)*0.085
            var v0 := Vector3(cos(a0)*inner,sin(a0)*inner,z_sign*(0.232+height_offset))
            var v1 := Vector3(cos(a1)*inner,sin(a1)*inner,z_sign*(0.232-height_offset*0.4))
            var v2 := Vector3(cos(mid)*outer,sin(mid)*outer,z_sign*(0.257+height_offset*0.8))
            var v3 := Vector3(cos(a0)*outer,sin(a0)*outer,z_sign*(0.225+height_offset*0.4))
            var v4 := Vector3(cos(a1)*outer,sin(a1)*outer,z_sign*(0.237-height_offset))
            var green_a := Color(0.018,0.42+frac*0.43,0.14+frac2*0.26,1)
            var green_b := Color(0.018,0.24+frac2*0.47,0.12+frac*0.24,1)
            for vertex in [v0,v1,v2]:
                ring_surface.set_color(green_a)
                ring_surface.add_vertex(vertex)
            for vertex in [v3,v2,v4]:
                ring_surface.set_color(green_b)
                ring_surface.add_vertex(vertex)
        ring_surface.generate_normals()
        var natural_ring := MeshInstance3D.new()
        natural_ring.mesh = ring_surface.commit()
        var crystal_material := StandardMaterial3D.new()
        crystal_material.vertex_color_use_as_albedo = true
        crystal_material.metallic = 0.30
        crystal_material.roughness = 0.12
        crystal_material.cull_mode = BaseMaterial3D.CULL_DISABLED
        crystal_material.emission_enabled = true
        crystal_material.emission = Color("#075b36")
        crystal_material.emission_energy_multiplier = 0.28
        natural_ring.material_override = crystal_material
        spinner.add_child(natural_ring)

    var face_shader := ShaderMaterial.new()
    face_shader.shader = load("res://emerald_coin_face.gdshader")
    face_shader.set_shader_parameter("face_texture",load("res://assets/approved_emerald_juice.jpg"))
    for side in range(2):
        var face := MeshInstance3D.new()
        var quad := QuadMesh.new()
        quad.size = Vector2(1.84,1.84)
        face.mesh = quad
        face.material_override = face_shader
        face.position.z = 0.221 if side == 0 else -0.221
        if side == 1:
            face.rotation.y = PI
        spinner.add_child(face)

    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 2.55
    camera.position = Vector3(0,0,4)
    viewport.add_child(camera)
    camera.look_at(Vector3.ZERO,Vector3.UP)
    camera.current = true
    var key_light := DirectionalLight3D.new()
    key_light.rotation_degrees = Vector3(-35,-35,0)
    key_light.light_energy = 2.0
    viewport.add_child(key_light)
    var fill := OmniLight3D.new()
    fill.position = Vector3(-1.3,1.5,2.0)
    fill.light_energy = 1.7
    viewport.add_child(fill)
    return {"viewport":viewport,"spinner":spinner}

func animate_emerald_reward() -> void:
    var grid_center := (tiles[2][2] as Button).get_global_rect().get_center()
    var cell_size := (tiles[0][0] as Button).size.x
    var final_size := cell_size * 3.0
    var coin := create_emerald_coin(512)
    var coin_viewport := coin["viewport"] as SubViewport
    var spinner := coin["spinner"] as Node3D
    var reward := TextureRect.new()
    reward.texture = coin_viewport.get_texture()
    reward.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    reward.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
    reward.z_index = 80
    reward.size = Vector2(final_size,final_size)
    reward.pivot_offset = reward.size * 0.5
    reward.position = grid_center - reward.size * 0.5
    reward.scale = Vector2(0.001,0.001)
    reward.modulate.a = 0.0
    animation_layer.add_child(reward)
    var grow := create_tween().set_parallel(true)
    grow.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    grow.tween_property(reward,"scale",Vector2.ONE,1.35)
    grow.tween_property(reward,"modulate:a",1.0,0.65)
    await grow.finished
    var spin := create_tween()
    spin.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    spin.tween_property(spinner,"rotation:y",TAU,1.8)
    await spin.finished
    var destination := emerald_icon.get_global_rect().get_center()
    var fly := create_tween().set_parallel(true)
    fly.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    fly.tween_property(reward,"position",destination - reward.size * 0.5,0.78)
    fly.tween_property(reward,"scale",Vector2(0.10,0.10),0.78)
    await fly.finished
    reward.queue_free()
    coin_viewport.queue_free()
    var pulse := create_tween()
    emerald_icon.pivot_offset = emerald_icon.size * 0.5
    pulse.tween_property(emerald_icon,"scale",Vector2(1.45,1.45),0.14)
    pulse.tween_property(emerald_icon,"scale",Vector2.ONE,0.20)
    await pulse.finished
