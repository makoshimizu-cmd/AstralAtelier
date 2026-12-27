extends Node2D
## Standalone test bench. Use the hall geometry without entering a saved workshop.
const Actor = preload("res://projection/actor.gd")
const Hall = preload("res://workshop.gd")
const Backdrop = preload("res://backdrop.gd")
const GOLD = Color("e8c388")
const WHITE = Color("f6eedc")
const DIM = Color("9fb5c5")
const MINT = Color("77ecdf")
const LINE = Color("405466")
const DARK = Color("0d1723")
const HEIGHT = 4.16
const CENTER = 1.46
const BENCH = Vector2(478,708)
const MINI = Vector2(1180,334)
const PANEL = Rect2(942,114,476,666)
var stage = SubViewport.new()
var actor = Actor.new()
var hall = Hall.new()
var backdrop = Backdrop.new()
var big = Sprite2D.new()
var small = Sprite2D.new()
var ui = Node2D.new()
var font = SystemFont.new()
var serif = SystemFont.new()
var field = false
var walking = false
var hover = ""
var dragging = false
var goal_yaw = .67
var goal_pitch = .08
var following = false
var cursor = Vector2.ZERO
var buttons = {}
var ground = Node2D.new()
var show_fps = true

func _ready():
    get_window().title = "星律人偶工坊   /   实时投影试验"
    font.font_names = ["Microsoft YaHei UI","Microsoft YaHei","Noto Sans SC"]
    serif.font_names = ["STKaiti","KaiTi","SimSun"]
    backdrop.position = Vector2(-242,0)
    backdrop.scale.y = BENCH.y/659.
    add_child(backdrop)
    hall.state.active = -1
    hall.state.writable = false
    hall.initialized = true
    hall.hide()
    add_child(hall)
    add_child(ground)
    ground.draw.connect(draw_ground)
    setup_projection()
    add_child(ui)
    ui.draw.connect(draw_overlay)
    layout()

func setup_projection():
    stage.size = Vector2i(1280,1024)
    stage.transparent_bg = true
    stage.own_world_3d = true
    stage.msaa_3d = Viewport.MSAA_4X
    stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(stage)
    var camera = Camera3D.new()
    camera.set_orthogonal(HEIGHT,.1,30.)
    camera.position = Vector3(0,CENTER+.7,10)
    camera.rotation.x = -atan(.07)
    var env = Environment.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("c9dbff")
    env.ambient_light_energy = .51
    camera.environment = env
    stage.add_child(camera)
    for light in [[Vector3(-36,-32,0),Color("ffe5c6"),.87],[Vector3(-25,143,0),Color("8dedff"),1.22]]:
        var sun = DirectionalLight3D.new()
        sun.rotation_degrees = light[0]
        sun.light_color = light[1]
        sun.light_energy = light[2]
        stage.add_child(sun)
    stage.add_child(actor)
    for sprite in [big,small]:
        sprite.texture = stage.get_texture()
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        add_child(sprite)
    small.material = ShaderMaterial.new()
    small.material.shader = preload("res://projection/reduce.gdshader")

func position_sprite(sprite, foot, pixels):
    sprite.scale = Vector2.ONE*pixels*HEIGHT/stage.size.y
    sprite.position = foot-Vector2(0,CENTER*pixels)

func layout():
    hall.visible = field
    backdrop.visible = not field
    big.visible = not field
    position_sprite(big,BENCH,180.)
    position_sprite(small,hall.feet if field else MINI,46.)
    buttons.clear()
    if not field:
        for i in 5: buttons[i] = Rect2(970,406+64*i,420,53)
    buttons[5] = Rect2(1194,22,210,51)
    ui.queue_redraw()

func command(id):
    match id:
        0: actor.mechanical = not actor.mechanical
        1: actor.missing = not actor.missing
        2: actor.staff = not actor.staff
        3: actor.impact = 0.
        4: walking = not walking
        5:
            field = not field
            following = false
            walking = false
            dragging = false
            layout()
        6:
            actor.mechanical = true
            actor.missing = false
            actor.staff = false
            actor.impact = 1.
            walking = false
            goal_yaw = .67
            goal_pitch = .08
            following = false
            hall.feet = Vector2(720,544)
    actor.equip()

func button_at(p):
    for id in buttons:
        if buttons[id].has_point(p): return id
    return -1

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        var keys = [KEY_1,KEY_2,KEY_3,KEY_4,KEY_SPACE,KEY_TAB,KEY_R]
        if event.keycode in keys: command(keys.find(event.keycode))
        if event.keycode == KEY_ESCAPE:
            if field: command(5)
            else: get_tree().quit()
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            var id = button_at(event.position)
            if id>=0: command(id)
            elif field or event.position.x<942: command(3)
        if event.button_index == MOUSE_BUTTON_RIGHT:
            dragging = event.pressed
            following = false
    if event is InputEventMouseMotion:
        cursor = event.position
        if dragging:
            goal_yaw += event.relative.x*.013
            goal_pitch = 0.
        else:
            following = button_at(cursor)<0 and cursor.y>85 and (field or cursor.x<942)

func _process(dt):
    var travel = Vector2(Input.get_axis("ui_left","ui_right"),Input.get_axis("ui_up","ui_down"))
    travel += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),
        int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
    travel = travel.normalized()
    var moving = travel != Vector2.ZERO
    var run = moving and Input.is_key_pressed(KEY_SHIFT)
    if field:
        var v = travel * minf(dt,.07) * (190. if run else 99.) * (1.-.54*actor.balance)
        var old = hall.feet
        if hall.walkable(old+Vector2(v.x,0)): hall.feet.x += v.x
        if hall.walkable(hall.feet+Vector2(0,v.y)): hall.feet.y += v.y
        moving = old != hall.feet
        hall.clock += dt
        hall.queue_redraw()
        position_sprite(small,hall.feet,46.)
    var auto_walk = walking or moving
    if following:
        var aim = cursor - (hall.feet-Vector2(0,71) if field else BENCH-Vector2(0,280))
        if field:
            goal_yaw = atan2(aim.x,aim.y)
            goal_pitch = 0.
        else:
            goal_yaw = clampf(aim.x*.005,-1.43,1.43)
            goal_pitch = clampf(-aim.y*.0028,-.71,.69)
    elif moving and not dragging:
        goal_yaw = atan2(travel.x,travel.y)
        goal_pitch = 0.
    var w = 1.-exp(-dt*13.)
    actor.yaw = lerp_angle(actor.yaw,goal_yaw,w)
    actor.pitch = lerpf(actor.pitch,goal_pitch,w)
    actor.step_rate = 1.92 if run else 1.
    var axis = Vector3(travel.x,0,travel.y).rotated(Vector3.UP,-actor.yaw)
    actor.travel_axis = actor.travel_axis.lerp(axis if moving else Vector3.BACK,w)
    actor.animate_pose(dt,auto_walk)
    ground.queue_redraw()
    ui.queue_redraw()

func label(s,x,y,size=18,color=WHITE,wide=-1,f=null):
    ui.draw_string(font if f==null else f,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT if wide<0 else HORIZONTAL_ALIGNMENT_CENTER,wide,size,color)

func rect(r,c,border=Color.TRANSPARENT):
    ui.draw_rect(r,c)
    if border.a>0.: ui.draw_rect(r,border,false,1.)

func draw_ground():
    if not field:
        ground.draw_rect(Rect2(930,0,510,900),DARK)
        ground.draw_rect(PANEL,Color("131f30"))
        ground.draw_rect(PANEL,LINE,false,1.)
        var region = Rect2(510,323,420,193)
        var factor = Vector2(Hall.ROOM.get_size())/Vector2(1440,760)
        ground.draw_texture_rect_region(Hall.ROOM,Rect2(970,177,420,193),
            Rect2(region.position*factor,region.size*factor))
    ground.draw_set_transform(hall.feet if field else MINI,0,Vector2(1,.23))
    for r in 12:
        ground.draw_circle(Vector2.ZERO,46-r*2.6,Color(.01,.02,.05,.13))

func draw_overlay():
    rect(Rect2(0,0,1440,93),DARK)
    rect(Rect2(0,92,1440,1),LINE)
    label("星律人偶工坊",36,59,33,GOLD,-1,serif)
    label("／   投影试验台",271,56,21,WHITE)
    label("●   实时渲染",840,54,17,MINT)
    if show_fps and actor.clock>1.2:
        label("%d FPS" % Engine.get_frames_per_second(),1012,54,17,DIM)
    var hot = button_at(cursor)
    rect(buttons[5],GOLD if hot==5 else Color("24354a"),GOLD)
    label("Tab    "+("返回试验台" if field else "进入大厅试走"),1194,55,18,DARK if hot==5 else GOLD,210)
    rect(Rect2(0,804,1440,96),DARK)
    rect(Rect2(0,804,1440,1),LINE)
    if field:
        label("WASD  移动     鼠标  转向     1  左臂     2  右腿     3  武器     4  受击     R  复位",36,859,19)
        label("模拟大厅   /   不存档",1178,859,17,GOLD)
        return
    label("01   /   月白",45,149,25,GOLD,-1,serif)
    label("机械人偶   ·   试制型",46,181,16,DIM)
    label("移动鼠标  瞄准      右键拖动  旋转模型      左键  受击      R  复位",40,861,19)
    label("透明视口   1280 × 1024",1138,861,17,DIM)
    label("大厅尺寸",970,153,23,GOLD)
    label("同一张实时贴图",1240,151,17,DIM)
    # Draw the preview behind the small sprite via the background layer.
    ui.draw_rect(Rect2(970,177,420,193),LINE,false,2.)
    var values = ["乌铜重臂" if actor.mechanical else "月白瓷臂",
        "已卸下" if actor.missing else "已装配","双手法杖" if actor.staff else "单手剑",
        "回弹中" if actor.impact<.45 else "模拟受击",
        ("单腿跳步" if actor.missing else "行走") if actor.stride>.1 else ("单腿支撑" if actor.missing else "待机")]
    for i in 5:
        var r = buttons[i]
        var active = hot==i or (i==3 and actor.impact<.45)
        rect(r,Color("2c4354") if active else Color("1b2b3d"),GOLD if active else LINE)
        var y = r.position.y+34
        label(["1","2","3","4","空格"][i],978,y,17,GOLD,59)
        label(["替换左臂","拆装右腿","切换武器","局部反馈","切换步态"][i],1054,y,19)
        label(values[i],1236,y,18,MINT,129)
    label("点击选项或按对应快捷键",970,755,16,DIM)
