extends Control

const N = 8
const KINDS = 5
const ICONS = ["res://assets/juice.svg","res://assets/zhigulevskoe.svg","res://assets/ohota.svg","res://assets/corvus.svg","res://assets/energy.svg"]
const COLORS = [Color("#e9b44c"),Color("#38a856"),Color("#a16d47"),Color("#d73547"),Color("#e6c14d")]
var icons: Array[Texture2D] = []
var board: Array = []
var tiles: Array = []
var selected := Vector2i(-1,-1)
var score := 0
var moves := 30
var score_label: Label
var moves_label: Label
var message_label: Label

func _ready() -> void:
	for path in ICON_PATHS:
		icons.append(load(path))
    for path in ICONS:
        icons.append(load(path))
    build_ui()
    new_game()

func build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#20252f")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var panel := VBoxContainer.new()
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.add_theme_constant_override("separation",12)
    panel.offset_left = 12
    panel.offset_right = -12
    panel.offset_top = 30
    panel.offset_bottom = -25
    add_child(panel)
    var title := Label.new()
    title.text = "FAT JUICE MATCH 3"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size",38)
    title.add_theme_color_override("font_color",Color("#ffd166"))
    panel.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "Собери 3 одинаковых предмета!"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size",20)
    panel.add_child(subtitle)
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
    grid.columns = N
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation",3)
    grid.add_theme_constant_override("v_separation",3)
    panel.add_child(grid)
    for y in range(N):
        var row := []
        for x in range(N):
            var tile := Button.new()
            tile.custom_minimum_size = Vector2(70,70)
            tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
            var art := TextureRect.new()
            art.name = "Art"
            art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
            art.offset_left = 3
            art.offset_top = 3
            art.offset_right = -3
            art.offset_bottom = -3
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
    message_label = Label.new()
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size",21)
    panel.add_child(message_label)
    var restart := Button.new()
    restart.text = "НОВАЯ ИГРА"
    restart.custom_minimum_size.y = 68
    restart.pressed.connect(new_game)
    panel.add_child(restart)

func new_game() -> void:
    selected = Vector2i(-1,-1)
    score = 0
    moves = 30
    board.clear()
    for y in range(N):
        var row := []
        for x in range(N):
            var choices := range(KINDS)
            if x >= 2 and row[x-1] == row[x-2]:
                choices.erase(row[x-1])
            if y >= 2 and board[y-1][x] == board[y-2][x]:
                choices.erase(board[y-1][x])
            row.append(choices.pick_random())
        board.append(row)
    message_label.text = "Выбери два соседних предмета"
    refresh()

func on_tile(x:int,y:int) -> void:
    if moves <= 0:
        return
    var p := Vector2i(x,y)
    if selected.x < 0:
        selected = p
    elif selected == p:
        selected = Vector2i(-1,-1)
    elif absi(selected.x-x)+absi(selected.y-y) != 1:
        selected = p
    else:
        var a := selected
        selected = Vector2i(-1,-1)
        swap(a,p)
        if find_matches().is_empty():
            swap(a,p)
            message_label.text = "Нужна комбинация из трёх!"
        else:
            moves -= 1
            resolve()
            if moves <= 0:
                message_label.text = "Игра окончена! Счёт: %d" % score
    refresh()

func swap(a:Vector2i,b:Vector2i) -> void:
    var v:int = board[a.y][a.x]
    board[a.y][a.x] = board[b.y][b.x]
    board[b.y][b.x] = v

func find_matches() -> Dictionary:
    var hits := {}
    for y in range(N):
        var x := 0
        while x < N:
            var e := x+1
            while e < N and board[y][e] == board[y][x]:
                e += 1
            if board[y][x] >= 0 and e-x >= 3:
                for i in range(x,e):
                    hits[Vector2i(i,y)] = true
            x = e
    for x in range(N):
        var y := 0
        while y < N:
            var e := y+1
            while e < N and board[e][x] == board[y][x]:
                e += 1
            if board[y][x] >= 0 and e-y >= 3:
                for i in range(y,e):
                    hits[Vector2i(x,i)] = true
            y = e
    return hits

func resolve() -> void:
    var combo := 0
    while true:
        var hits := find_matches()
        if hits.is_empty():
            break
        combo += 1
        score += hits.size()*10*combo
        for p in hits.keys():
            board[p.y][p.x] = -1
        for x in range(N):
            var keep := []
            for y in range(N-1,-1,-1):
                if board[y][x] >= 0:
                    keep.append(board[y][x])
            for y in range(N-1,-1,-1):
                var idx := N-1-y
                board[y][x] = keep[idx] if idx < keep.size() else randi_range(0,KINDS-1)
    message_label.text = "Комбо x%d!" % combo if combo > 1 else "Отлично! Собирай дальше"

func refresh() -> void:
    score_label.text = "Очки: %d" % score
    moves_label.text = "Ходы: %d" % moves
    for y in range(N):
        for x in range(N):
            var tile:Button = tiles[y][x]
            var kind:int = board[y][x]
            (tile.get_node("Art") as TextureRect).texture = icons[kind]
            var style := StyleBoxFlat.new()
            style.bg_color = COLORS[kind].darkened(0.35)
            style.set_corner_radius_all(10)
            style.set_border_width_all(3)
            style.border_color = Color.WHITE if selected == Vector2i(x,y) else COLORS[kind]
            tile.add_theme_stylebox_override("normal",style)
            tile.add_theme_stylebox_override("hover",style)
            tile.add_theme_stylebox_override("pressed",style)
