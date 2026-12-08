extends Control
# Faceted hand-drawn gemstones, rendered without emoji/font dependencies.
@export var jewel_color: Color = Color("#20d5ef")

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    pivot_offset = size * 0.5
    queue_redraw()

func _draw() -> void:
    var center := size * 0.5
    var radius := minf(size.x, size.y) * 0.43
    var points := PackedVector2Array()
    for i in range(8):
        var angle := TAU * float(i) / 8.0 - PI * 0.5
        points.append(center + Vector2(cos(angle), sin(angle)) * radius)
    draw_colored_polygon(points, Color("#341644"))
    var outer := PackedVector2Array()
    for p in points:
        outer.append(center + (p-center)*0.92)
    draw_colored_polygon(outer, jewel_color)
    var light := jewel_color.lightened(0.65)
    var shadow := jewel_color.darkened(0.48)
    for i in range(8):
        var facet := PackedVector2Array([center, outer[i], outer[(i+1)%8]])
        draw_colored_polygon(facet, light if i == 0 or i == 1 or i == 7 else (shadow if i >= 4 else jewel_color))
    var top := PackedVector2Array([
        center + Vector2(-radius*0.32,-radius*0.48),
        center + Vector2(radius*0.05,-radius*0.76),
        center + Vector2(radius*0.35,-radius*0.32),
        center + Vector2(radius*0.04,radius*0.08)
    ])
    draw_colored_polygon(top, Color(1.0,1.0,1.0,0.70))
    draw_circle(center + Vector2(-radius*0.28,-radius*0.32), radius*0.105, Color.WHITE)
    draw_line(center+Vector2(-radius*0.55,-radius*0.45), center+Vector2(-radius*0.14,-radius*0.86), Color.WHITE, 2.0, true)
