extends CharacterBody2D
# Pemain: lari, lompat (coyote time + jump buffer + tinggi variabel), kamera mengikuti.

const SPEED := 110.0
const JUMP := -340.0
const GRAVITY := 1000.0
const MAX_FALL := 420.0
const T := 18

var main
var coyote := 0.0
var buffer := 0.0
var inv := 0.0
var face := 1.0
var jumping := false
var anim_t := 0.0
var spr: Sprite2D
var tex_idle: Texture2D
var tex_walk: Texture2D


func _ready() -> void:
    collision_layer = 2
    collision_mask = 1
    var cs := CollisionShape2D.new()
    var rs := RectangleShape2D.new()
    rs.size = Vector2(12, 18)
    cs.shape = rs
    add_child(cs)
    tex_idle = main.char_tex(0)
    tex_walk = main.char_tex(1)
    spr = Sprite2D.new()
    spr.texture = tex_idle
    spr.position = Vector2(0, -3)
    add_child(spr)
    var cam := Camera2D.new()
    cam.limit_left = 0
    cam.limit_top = 0
    cam.limit_right = 112 * T
    cam.limit_bottom = 216
    add_child(cam)
    cam.make_current()


func respawn(pos: Vector2) -> void:
    global_position = pos
    velocity = Vector2.ZERO
    inv = 1.2


func hurt() -> void:
    if inv > 0.0:
        return
    main.hp -= 1
    inv = 1.4
    velocity = Vector2(-face * 80.0, -200.0)
    if main.hp <= 0:
        main.end_game("lose")


func _physics_process(delta: float) -> void:
    if main.state != "play":
        return
    anim_t += delta
    var dir := Input.get_axis("left", "right")
    var on_floor := is_on_floor()
    var accel := 16.0 if on_floor else 9.0
    velocity.x = lerpf(velocity.x, dir * SPEED, minf(1.0, accel * delta))
    if dir == 0.0 and absf(velocity.x) < 4.0:
        velocity.x = 0.0
    if dir != 0.0:
        face = dir

    if on_floor:
        coyote = 0.1
    else:
        coyote -= delta
    buffer -= delta
    if Input.is_action_just_pressed("jump"):
        buffer = 0.12
    if buffer > 0.0 and coyote > 0.0:
        velocity.y = JUMP
        buffer = 0.0
        coyote = 0.0
        jumping = true
    if jumping and not Input.is_action_pressed("jump") and velocity.y < -110.0:
        velocity.y = -110.0
    if velocity.y >= 0.0:
        jumping = false
    velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
    move_and_slide()

    # simpan titik respawn hanya di pijakan yang benar-benar aman (bukan di tepi jurang)
    if is_on_floor():
        var c0 := int(floor((global_position.x - 5.5) / T))
        var c1 := int(floor((global_position.x + 5.5) / T))
        var rr := int(floor((global_position.y + 10.0) / T))
        var safe := true
        for c in [c0 - 1, c0, c1, c1 + 1]:
            if main.get_cell(c, rr) != "#":
                safe = false
        if safe:
            main.checkpoint = global_position

    # animasi
    if inv > 0.0:
        inv -= delta
    spr.visible = not (inv > 0.0 and int(anim_t * 14.0) % 2 == 1)
    spr.flip_h = face < 0.0
    var walking := is_on_floor() and absf(velocity.x) > 10.0 and int(anim_t * 8.0) % 2 == 1
    spr.texture = tex_walk if (walking or not is_on_floor()) else tex_idle
