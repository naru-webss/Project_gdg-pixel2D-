extends Node2D
# Level, HUD, dan aturan game. Semua node dibangun lewat kode dari data map di bawah.

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")

const T := 18
const COLS := 112
const ROWS := 12
const TILE_DIR := "res://assets/Tiles/"
const CHAR_DIR := "res://assets/Tiles/Characters/"
const BG_DIR := "res://assets/Tiles/Backgrounds/"
# [jenis, kolom, baris tempat musuh berdiri]
const SPAWN := [["slime", 27, 8], ["slime", 52, 8], ["spiker", 58, 8], ["spiker", 70, 7],
    ["slime", 88, 7], ["spiker", 99, 7], ["bat", 40, 4], ["bat", 60, 5], ["bat", 90, 4]]

var map: Array = []
var tex_cache := {}
var world: Node2D
var player
var door_area: Area2D
var hazards: Array = []
var enemies: Array = []

var state := "title"  # title, play, win, lose
var coins := 0
var total_coins := 0
var has_key := false
var hp := 3
var time := 0.0
var lock := 0.0
var msg_t := 0.0
var checkpoint := Vector2(36, 135)

var hud: CanvasLayer
var hearts: Array = []
var coin_icon: Sprite2D
var key_icon: Sprite2D
var coin_label: Label
var time_label: Label
var msg_label: Label
var overlay_bg: ColorRect
var overlay_title: Label
var overlay_body: Label
var overlay_hint: Label


func _ready() -> void:
    setup_input()
    RenderingServer.set_default_clear_color(Color("dff6f4"))
    build_hud()
    new_game()
    show_overlay("PIXEL PLATFORMER",
        "Panah / A D : jalan     Spasi / W : lompat\nInjak musuh dari atas, hindari duri dan air\nKumpulkan koin, ambil kunci, masuk ke pintu")


func setup_input() -> void:
    var defs := {
        "left": [KEY_LEFT, KEY_A],
        "right": [KEY_RIGHT, KEY_D],
        "jump": [KEY_UP, KEY_W, KEY_SPACE],
    }
    for action in defs:
        if not InputMap.has_action(action):
            InputMap.add_action(action)
        for k in defs[action]:
            var ev := InputEventKey.new()
            ev.physical_keycode = k
            InputMap.action_add_event(action, ev)


# ---------- helper ----------
func tex(id: int, dir: String = TILE_DIR) -> Texture2D:
    var path := "%stile_%04d.png" % [dir, id]
    if not tex_cache.has(path):
        tex_cache[path] = load(path)
    return tex_cache[path]


func char_tex(id: int) -> Texture2D:
    return tex(id, CHAR_DIR)


func get_cell(c: int, r: int) -> String:
    if r < 0 or r >= ROWS or c < 0 or c >= COLS:
        return " "
    return map[r][c]


func is_solid(c: int, r: int) -> bool:
    if c < 0 or c >= COLS:
        return true
    var ch := get_cell(c, r)
    return ch == "#" or ch == "B" or ch == "Q"


func say(s: String) -> void:
    msg_label.text = s
    msg_t = 2.2


# ---------- game flow ----------
func new_game() -> void:
    if world != null:
        world.queue_free()
    world = Node2D.new()
    add_child(world)
    hazards.clear()
    enemies.clear()
    coins = 0
    has_key = false
    hp = 3
    time = 0.0
    msg_t = 0.0
    total_coins = 0
    build_map()
    build_background()
    build_visuals()
    build_pickups()
    build_collision()
    build_enemies()
    build_player()


func start_game() -> void:
    new_game()
    state = "play"
    overlay_bg.visible = false
    overlay_title.visible = false
    overlay_body.visible = false
    overlay_hint.visible = false


func end_game(result: String) -> void:
    state = result
    lock = 0.8
    if result == "win":
        show_overlay("MENANG!", "Koin: %d / %d\nWaktu: %d detik\nNyawa tersisa: %d" % [coins, total_coins, int(time), hp])
    else:
        show_overlay("GAME OVER", "Nyawa habis. Koin: %d / %d\nCoba lagi, injak musuh dari atas!" % [coins, total_coins])


func fall() -> void:
    hp -= 1
    if hp <= 0:
        end_game("lose")
        return
    player.respawn(checkpoint)
    say("Jatuh! Nyawa berkurang")


func _unhandled_input(event: InputEvent) -> void:
    if state == "play" or lock > 0.0:
        return
    if event is InputEventKey and event.pressed and not event.echo:
        start_game()
    elif event is InputEventMouseButton and event.pressed:
        start_game()
    elif event is InputEventScreenTouch and event.pressed:
        start_game()


func _process(delta: float) -> void:
    if lock > 0.0:
        lock -= delta
    if msg_t > 0.0:
        msg_t -= delta
    for i in 3:
        hearts[i].texture = tex(44 if i < hp else 46)
    coin_label.text = "x%d/%d" % [coins, total_coins]
    time_label.text = "%ds" % int(time)
    key_icon.visible = has_key
    msg_label.visible = msg_t > 0.0
    overlay_hint.visible = state != "play" and lock <= 0.0


func _physics_process(delta: float) -> void:
    if state != "play" or player == null:
        return
    time += delta
    if player.global_position.y > 250.0:
        fall()
        return
    for h in hazards:
        if is_instance_valid(h.area) and h.area.overlaps_body(player):
            if h.kind == "water":
                fall()
            else:
                player.hurt()
            if state != "play":
                return
    if door_area.overlaps_body(player):
        if has_key:
            end_game("win")
            return
        elif msg_t <= 0.0:
            say("Pintu terkunci, cari kuncinya!")
    for e in enemies:
        if not is_instance_valid(e) or e.dead > 0.0:
            continue
        if e.overlaps_body(player):
            var bottom: float = player.global_position.y + 9.0 - player.velocity.y * delta
            var top: float = e.global_position.y - e.size.y / 2.0
            if e.kind != "spiker" and player.velocity.y > 0.0 and bottom <= top + 6.0:
                e.die()
                player.velocity.y = -300.0 if Input.is_action_pressed("jump") else -200.0
                coins += 1
            else:
                player.hurt()
                if state != "play":
                    return


# ---------- level data ----------
func put(c: int, r: int, ch: String) -> void:
    map[r][c] = ch


func put_row(a: int, b: int, r: int, ch: String) -> void:
    for c in range(a, b + 1):
        map[r][c] = ch


func put_ground(a: int, b: int, top: int) -> void:
    for c in range(a, b + 1):
        for r in range(top, ROWS):
            map[r][c] = "#"


func put_water(a: int, b: int) -> void:
    for c in range(a, b + 1):
        map[10][c] = "w"
        map[11][c] = "v"


func build_map() -> void:
    map.clear()
    for r in ROWS:
        var line: Array = []
        for c in COLS:
            line.append(" ")
        map.append(line)
    # tanah (kolom awal, kolom akhir, baris permukaan)
    put_ground(0, 11, 8)
    put_ground(12, 17, 9)
    put_ground(21, 30, 9)
    put_ground(34, 44, 8)
    put_ground(48, 62, 9)
    put_ground(66, 73, 8)
    put_ground(74, 80, 7)
    put_ground(84, 111, 8)
    # jurang berair
    put_water(18, 20)
    put_water(31, 33)
    put_water(45, 47)
    put_water(63, 65)
    put_water(81, 83)
    # dekorasi, duri, peti, pintu: S=papan, p=tanaman, m=jamur kecil, D=pintu, ^=duri, B=peti
    for d in [[2, 7, "S"], [5, 7, "p"], [9, 7, "m"], [14, 8, "p"], [23, 8, "m"], [29, 8, "p"],
            [35, 7, "p"], [50, 8, "p"], [67, 7, "S"], [72, 7, "m"], [85, 7, "p"], [92, 7, "p"],
            [102, 7, "m"], [104, 7, "D"], [40, 7, "^"], [42, 7, "B"], [93, 7, "^"], [94, 7, "^"]]:
        put(d[0], d[1], d[2])
    # platform: M=jamur (tembus dari bawah), Q=blok perunggu
    put_row(24, 27, 7, "M")
    put_row(54, 57, 7, "M")
    put_row(88, 91, 6, "M")
    put_row(36, 38, 6, "Q")
    put_row(59, 61, 6, "Q")
    put_row(75, 77, 5, "Q")
    # koin (c), permata (g), kunci (k)
    for rr in [[6, 8, 6], [13, 15, 7], [24, 27, 6], [36, 38, 5], [54, 57, 6], [59, 61, 5], [70, 72, 6], [98, 101, 6]]:
        put_row(rr[0], rr[1], rr[2], "c")
    for d in [[18, 7], [19, 6], [20, 7], [31, 7], [32, 6], [33, 7], [45, 7], [46, 6], [47, 7],
            [63, 7], [64, 6], [65, 7], [81, 6], [82, 5], [83, 6], [42, 6]]:
        put(d[0], d[1], "c")
    put(76, 4, "k")
    put(80, 5, "g")
    put(89, 5, "g")


# ---------- membangun node ----------
func add_sprite(id: int, pos: Vector2) -> Sprite2D:
    var s := Sprite2D.new()
    s.texture = tex(id)
    s.centered = false
    s.position = pos
    world.add_child(s)
    return s


func add_outline(pos: Vector2, size: Vector2) -> void:
    var cr := ColorRect.new()
    cr.color = Color("414659")
    cr.position = pos
    cr.size = size
    world.add_child(cr)


func add_area(center: Vector2, size: Vector2) -> Area2D:
    var area := Area2D.new()
    area.collision_layer = 0
    area.collision_mask = 2
    area.position = center
    var cs := CollisionShape2D.new()
    var rs := RectangleShape2D.new()
    rs.size = size
    cs.shape = rs
    area.add_child(cs)
    world.add_child(area)
    return area


func add_box(x: float, y: float, w: float, h: float, one_way: bool = false) -> void:
    var body := StaticBody2D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    var cs := CollisionShape2D.new()
    var rs := RectangleShape2D.new()
    rs.size = Vector2(w, h)
    cs.shape = rs
    cs.position = Vector2(x + w / 2.0, y + h / 2.0)
    cs.one_way_collision = one_way
    body.add_child(cs)
    world.add_child(body)


func build_background() -> void:
    var pb := ParallaxBackground.new()
    world.add_child(pb)
    var clouds := ParallaxLayer.new()
    clouds.motion_scale = Vector2(0.5, 1.0)
    clouds.motion_mirroring = Vector2(840, 0)
    pb.add_child(clouds)
    for i in 8:
        var x := i * 105 + (i * 37) % 50
        var y := 8 + (i * 53) % 40
        for j in 3:
            var s := Sprite2D.new()
            s.texture = tex(153 + j)
            s.centered = false
            s.position = Vector2(x + j * T, y)
            clouds.add_child(s)
    var hills := ParallaxLayer.new()
    hills.motion_scale = Vector2(0.3, 1.0)
    hills.motion_mirroring = Vector2(96, 0)
    pb.add_child(hills)
    var band := ColorRect.new()
    band.color = Color("c4e3e9")
    band.position = Vector2(0, 146)
    band.size = Vector2(96, 90)
    hills.add_child(band)
    for i in 4:
        var s := Sprite2D.new()
        s.texture = tex(8 + i, BG_DIR)
        s.centered = false
        s.position = Vector2(i * 24, 122)
        hills.add_child(s)


func build_visuals() -> void:
    for r in ROWS:
        for c in COLS:
            var ch := get_cell(c, r)
            var pos := Vector2(c * T, r * T)
            match ch:
                "#":
                    var tid: int = 41 if c % 2 == 1 else 42
                    if get_cell(c, r - 1) == "#":
                        tid = [4, 5, 24, 25][(c * 7 + r * 3) % 4]
                    add_sprite(tid, pos)
                    if get_cell(c - 1, r) != "#":
                        add_outline(pos, Vector2(1, T))
                    if get_cell(c + 1, r) != "#":
                        add_outline(pos + Vector2(T - 1, 0), Vector2(1, T))
                "w":
                    add_sprite(33, pos)
                "v":
                    add_sprite(73, pos)
                "B":
                    add_sprite(6, pos)
                "Q":
                    var lq := get_cell(c - 1, r) == "Q"
                    var rq := get_cell(c + 1, r) == "Q"
                    var qid: int = 47
                    if lq and rq:
                        qid = 49
                    elif lq:
                        qid = 50
                    elif rq:
                        qid = 48
                    add_sprite(qid, pos)
                "M":
                    var lm := get_cell(c - 1, r) == "M"
                    var rm := get_cell(c + 1, r) == "M"
                    var mid: int = 12
                    if lm:
                        mid = 15 if not rm else (13 if c % 2 == 1 else 14)
                    add_sprite(mid, pos)
                    var a := c
                    while get_cell(a - 1, r) == "M":
                        a -= 1
                    var b := c
                    while get_cell(b + 1, r) == "M":
                        b += 1
                    if c == floori((a + b) / 2.0):
                        var rr := r + 1
                        while rr < ROWS and not is_solid(c, rr):
                            add_sprite(52, Vector2(c * T, rr * T))
                            rr += 1
                "^":
                    add_sprite(68, pos)
                    hazards.append({"area": add_area(pos + Vector2(9, 13.5), Vector2(12, 9)), "kind": "spike"})
                "D":
                    add_sprite(150, pos)
                    door_area = add_area(pos + Vector2(9, 9), Vector2(T, T))
                "S":
                    add_sprite(88, pos)
                "p":
                    add_sprite(124 if c % 2 == 1 else 125, pos)
                "m":
                    add_sprite(128, pos)
                _:
                    pass


func build_collision() -> void:
    for r in ROWS:
        var c := 0
        while c < COLS:
            var ch := get_cell(c, r)
            if ch == "#" or ch == "Q" or ch == "M" or ch == "w":
                var start := c
                while c < COLS and get_cell(c, r) == ch:
                    c += 1
                var w: float = (c - start) * T
                if ch == "M":
                    add_box(start * T, r * T, w, 6, true)
                elif ch == "w":
                    var center := Vector2(start * T + w / 2.0, r * T + 6 + 10)
                    hazards.append({"area": add_area(center, Vector2(w, 20)), "kind": "water"})
                else:
                    add_box(start * T, r * T, w, T)
            elif ch == "B":
                add_box(c * T, r * T, T, T)
                c += 1
            else:
                c += 1
    add_box(-20, -100, 20, 500)
    add_box(COLS * T, -100, 20, 500)


func build_pickups() -> void:
    for r in ROWS:
        for c in COLS:
            var ch := get_cell(c, r)
            if ch != "c" and ch != "g" and ch != "k":
                continue
            var id: int = {"c": 151, "g": 67, "k": 27}[ch]
            if ch == "c":
                total_coins += 1
            elif ch == "g":
                total_coins += 5
            var area := add_area(Vector2(c * T + 9, r * T + 9), Vector2(12, 12))
            var s := Sprite2D.new()
            s.texture = tex(id)
            area.add_child(s)
            var tw := s.create_tween().set_loops()
            tw.tween_property(s, "position:y", -2.5, 0.45).set_trans(Tween.TRANS_SINE)
            tw.tween_property(s, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
            area.body_entered.connect(_on_pickup.bind(area, ch))


func _on_pickup(body: Node, area: Area2D, kind: String) -> void:
    if body != player or state != "play":
        return
    if kind == "c":
        coins += 1
    elif kind == "g":
        coins += 5
    else:
        has_key = true
        say("Kunci didapat! Cari pintunya")
    area.queue_free()


func build_enemies() -> void:
    for s in SPAWN:
        var e = EnemyScript.new()
        e.main = self
        e.kind = s[0]
        if s[0] == "slime":
            e.size = Vector2(12, 10)
            e.vx = -26.0
        elif s[0] == "spiker":
            e.size = Vector2(14, 14)
            e.vx = -20.0
        else:
            e.size = Vector2(14, 10)
            e.vx = 0.0
        if s[0] == "bat":
            e.origin = Vector2(s[1] * T + 2 + e.size.x / 2.0, s[2] * T + e.size.y / 2.0)
        else:
            e.origin = Vector2(s[1] * T + 2 + e.size.x / 2.0, s[2] * T + T - e.size.y / 2.0)
        world.add_child(e)
        enemies.append(e)


func build_player() -> void:
    player = PlayerScript.new()
    player.main = self
    player.position = Vector2(36, 135)
    world.add_child(player)
    checkpoint = player.position


# ---------- HUD ----------
func make_label(pos: Vector2, font_size: int, color: Color = Color.WHITE, width: float = 0.0) -> Label:
    var l := Label.new()
    l.position = pos
    if width > 0.0:
        l.size = Vector2(width, 20)
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", color)
    l.add_theme_color_override("font_outline_color", Color("2a2f45"))
    l.add_theme_constant_override("outline_size", 3)
    hud.add_child(l)
    return l


func build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    for i in 3:
        var h := Sprite2D.new()
        h.centered = false
        h.scale = Vector2(0.75, 0.75)
        h.position = Vector2(4 + i * 14, 3)
        hud.add_child(h)
        hearts.append(h)
    coin_icon = Sprite2D.new()
    coin_icon.texture = tex(151)
    coin_icon.centered = false
    coin_icon.scale = Vector2(0.75, 0.75)
    coin_icon.position = Vector2(4, 19)
    hud.add_child(coin_icon)
    key_icon = Sprite2D.new()
    key_icon.texture = tex(27)
    key_icon.centered = false
    key_icon.scale = Vector2(0.75, 0.75)
    key_icon.position = Vector2(4, 34)
    hud.add_child(key_icon)
    coin_label = make_label(Vector2(20, 19), 8)
    time_label = make_label(Vector2(325, 3), 8)
    msg_label = make_label(Vector2(0, 34), 8, Color("ffe27a"), 360.0)
    overlay_bg = ColorRect.new()
    overlay_bg.color = Color(0.12, 0.14, 0.24, 0.75)
    overlay_bg.size = Vector2(360, 216)
    hud.add_child(overlay_bg)
    overlay_title = make_label(Vector2(0, 62), 20, Color("ffd84a"), 360.0)
    overlay_body = make_label(Vector2(0, 100), 8, Color.WHITE, 360.0)
    overlay_hint = make_label(Vector2(0, 186), 8, Color("9be7ff"), 360.0)
    overlay_hint.text = "Tekan tombol apa saja untuk mulai"


func show_overlay(title: String, body: String) -> void:
    overlay_bg.visible = true
    overlay_title.visible = true
    overlay_body.visible = true
    overlay_title.text = title
    overlay_body.text = body
