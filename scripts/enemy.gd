extends Area2D
# Musuh: slime (jalan, bisa diinjak), spiker (jalan, berduri), bat (terbang sinus, bisa diinjak).

const T := 18

var main
var kind := "slime"
var origin := Vector2.ZERO
var size := Vector2(12, 10)
var vx := -26.0
var dead := 0.0
var t := 0.0
var spr: Sprite2D
var frames: Array = []


func _ready() -> void:
    collision_layer = 0
    collision_mask = 2
    var cs := CollisionShape2D.new()
    var rs := RectangleShape2D.new()
    rs.size = size
    cs.shape = rs
    add_child(cs)
    var ids: Array = {"slime": [18, 19], "spiker": [15, 16], "bat": [24, 25]}[kind]
    for i in ids:
        frames.append(main.char_tex(i))
    spr = Sprite2D.new()
    spr.texture = frames[0]
    spr.position = Vector2.ZERO if kind == "bat" else Vector2(0, size.y / 2.0 - 11.0)
    add_child(spr)
    position = origin


func die() -> void:
    dead = 0.25
    spr.scale.y = 0.4
    spr.position.y += 7.0


func _physics_process(delta: float) -> void:
    if main == null or main.state != "play":
        return
    t += delta
    if dead > 0.0:
        dead -= delta
        if dead <= 0.0:
            queue_free()
        return
    if kind == "bat":
        var ph: float = origin.x
        position = origin + Vector2(sin(t * 1.2 + ph) * 36.0, sin(t * 2.4 + ph) * 10.0)
        vx = cos(t * 1.2 + ph)
    else:
        var nx := position.x + vx * delta
        var edge := nx + (size.x / 2.0 if vx > 0.0 else -size.x / 2.0)
        var c := int(floor(edge / T))
        var rb := int(floor(position.y / T))
        var rg := int(floor((position.y + size.y / 2.0 + 1.0) / T))
        var ground_ahead: bool = main.is_solid(c, rg) or main.get_cell(c, rg) == "M"
        if main.is_solid(c, rb) or not ground_ahead:
            vx = -vx
        else:
            position.x = nx
    spr.texture = frames[int(t * (9.0 if kind == "bat" else 4.0)) % 2]
    spr.flip_h = vx > 0.0
