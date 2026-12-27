extends Node2D
const Body=preload("res://raid/condition.gd")
var diagnosis=preload("res://raid/condition_view.gd").new()
const Motion = preload("res://motion.gd")
const Doll = preload("res://doll.gd")
const Forms = preload("res://forms.gd")
const Backdrop = preload("res://backdrop.gd")
const SLOTS = ["头部","躯体","核心","右臂","左臂","右腿","左腿"]
const CLASSIC_NAMES = [["月白双子","赤铜绯羽","夜紫星纱"],["白瓷礼装","赤金重甲","幽晶法衣"],["潮汐之心","炉火之心","星辰之心"]]
const CLASSIC_SERIES = ["月白瓷","古黄铜","紫晶石"]
const CLASSIC_MATERIAL = ["白瓷","黄铜","魔导"]
const CLASSIC_JOINTS = ["自动","瓷球","金环","魔力","无"]
const WEAPONS = ["空手","长剑","法杖"]
const SPEEDS = [.25,.5,1.0,1.5,2.0]
const BASE = Vector2(720,454)
const LEGACY_FILE = "user://atelier.json"
const SAVE_FILE = "user://origins.json"
const GOLD = Color("e5c587")
const WHITE = Color("f3ecdc")
const MUTED = Color("94a3b6")
const MINT = Color("87e1d8")
const EDGE = Color("455063")
const PANEL = Color("111927f7")
const DARK = Color("0e1522")
const CLASSIC_COLORS = [Color("e3d8bf"),Color("eea374"),Color("b49bed")]
const NAMES = [["棘冠蔷薇","炉心工匠","青花鸢尾"],["共生甲壳","蒸汽装甲","金缮瓷衣"],["共生心脏","涡轮炉心","琉璃花心"]]
const SERIES = ["棘骨共生","黄铜驱动","金缮青瓷"]
const MATERIAL = ["血肉","机械","塑造"]
const COLORS = [Color("ffa0ad"),Color("ffbf72"),Color("a3d9ff")]
const JOINTS = ["自动","骨球","轴承","瓷球","无"]
const PART_NAMES = {
    "head":"面部","torso":"躯干","hip":"裙甲","neck":"颈部","core":"核心","tool":"武器",
    "hair-1":"发左","hair1":"发右",
    "ra0":"上臂","ra1":"前臂","ra2":"手掌","la0":"上臂","la1":"前臂","la2":"手掌",
    "rl0":"大腿","rl1":"小腿","rl2":"足部","ll0":"大腿","ll1":"小腿","ll2":"足部"
}
const BONE_NAMES = {
    "pelvis":"骨盆","body":"躯干","neck":"颈部","head":"头部","core":"核心",
    "hair-1":"发左","hair1":"发右",
    "ra0":"右肩","ra1":"右肘","ra2":"右腕","grip":"握点",
    "la0":"左肩","la1":"左肘","la2":"左腕",
    "rl0":"右髋","rl1":"右膝","rl2":"右踝",
    "ll0":"左髋","ll1":"左膝","ll2":"左踝"
}
const FINE_LIMIT = {
    "offx":[-80.0,80.0],"offy":[-80.0,80.0],"rot":[-180.0,180.0],
    "sx":[0.2,3.0],"sy":[0.2,3.0],"z":[-20.0,20.0],"scale":[0.4,2.5],"len":[0.5,1.6]
}
const FINE_STEP = {
    "offx":0.5,"offy":0.5,"rot":1.0,"sx":0.01,"sy":0.01,"z":1.0,"scale":0.01,"len":0.01
}
var doll = Doll.new()
var backdrop = Backdrop.new()
var ui = Node2D.new()
var sans = SystemFont.new()
var serif = SystemFont.new()
var latin = SystemFont.new()
var slot := 3
var section := 0
var fine := false
var maim := false
var fine_target := 0
var part_sel := 0
var bone_sel := 0
var sliders := {}
var slider := ""
var play := true
var blend_time := 0.0
var blend_duration := 0.0
var rate := 2
var explode := false
var buttons := {}
var hover = ""
var drag := -1
var notice := ""
var timer := 0.0
var city=preload("res://city.gd").new()
@export var start_in_hall=false
var hall=preload("res://workshop.gd").new()
var extracted=false
var exploring=false
var field := false
var avatar = Vector2(720,450)
var dash_dir = Vector2.DOWN
var zoom := 1.0
var original = []
var initial := {}
var shadow := Node2D.new()

func _ready():
    city.pack.Loot.load_catalog()
    sans.font_names = PackedStringArray(["Microsoft YaHei UI","Noto Sans SC","Microsoft YaHei"])
    serif.font_names = PackedStringArray(["Source Han Serif SC Heavy","STKaiti","SimSun"])
    latin.font_names = PackedStringArray(["Georgia","Times New Roman"])
    backdrop.z_index = -100
    shadow.z_index = -90
    add_child(backdrop)
    add_child(city)
    city.visible=false
    shadow.draw.connect(func():
        shadow.draw_set_transform(Vector2(0,47),0,Vector2(1,.24))
        shadow.draw_circle(Vector2.ZERO,34,Color("050915b0")))
    add_child(shadow)
    shadow.visible = false
    add_child(doll)
    doll.position = BASE
    add_child(ui)
    ui.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    ui.draw.connect(draw_ui)
    original = doll.modules.duplicate(true)
    hall.z_index=-80
    hall.visible=false
    add_child(hall)
    if start_in_hall:
        doll.skin.plain=true
        hall.enter()

func record():
    return {"format":1 if doll.skin.classic else 2,"plain":doll.skin.plain,"armor":doll.skin.armor,"head":doll.head_percent,"parts":doll.modules.duplicate(true),"joint":doll.connector,"weapon":doll.weapon,"pt":doll.part_tune.duplicate(true),"bt":doll.bone_tune.duplicate(true),"lost":doll.lost.duplicate()}

func text(s,x,y,size=17,c=WHITE,width=0,font=null):
    var f = sans if font==null else font
    var align = HORIZONTAL_ALIGNMENT_CENTER if width else HORIZONTAL_ALIGNMENT_LEFT
    ui.draw_string(f,Vector2(x,y),str(s),align,width if width else -1,size,c)

func line(a,b,c=EDGE,w=1.0):
    ui.draw_line(a,b,c,w,true)

func box(r,c,border=Color.TRANSPARENT,w=1):
    ui.draw_rect(r,c)
    if border.a>0:
        ui.draw_rect(r,border,false,w)

func diamond(p,r,c=GOLD):
    var pts = PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)])
    ui.draw_colored_polygon(pts,c)

func panel(x,y,w,h):
    box(Rect2(x,y,w,h),PANEL,Color("73644f"))
    box(Rect2(x+5,y+5,w-10,h-10),Color.TRANSPARENT,Color("303342"))
    for dx in [0,w]:
        for dy in [0,h]:
            var p = Vector2(x+dx,y+dy)
            diamond(p,3)
            line(p,p+Vector2(26 if dx==0 else -26,0),GOLD)
            line(p,p+Vector2(0,26 if dy==0 else -26),GOLD)

func button(id,label,x,y,w,h,on=false,size=16,strong=false):
    var r = Rect2(x,y,w,h)
    buttons[id] = r
    var active = hover==id
    var fill = Color("293848") if active else Color("1c2636")
    var edge = Color("819295") if active else Color("364354")
    if on:
        fill = Color("433831") if active else Color("322d2b")
        edge = GOLD
    if strong:
        fill = Color("ffe5a6") if active else GOLD
        edge = Color("ffeab6")
    box(r,fill,edge)
    if label!="":
        text(label,x,y+h*.5+size*.36,size,DARK if strong else GOLD if on else WHITE,w)

func thumb(art,m,p,sc,flip=1):
    var texture = doll.skin.texture(art,m)
    var rect = doll.skin.frame(art,m)
    ui.draw_set_transform(p,0,Vector2(sc*flip,sc))
    ui.draw_texture_rect(texture,rect,false)
    ui.draw_set_transform(Vector2.ZERO)

func illustration(j,values,p,scale_factor=1.,piece=0):
    var m = values if j<3 else values[0]
    if j==0:
        for art in (["cap","face0","fringe"] if doll.skin.classic else ["head"]):
            thumb(art,m,p+Vector2(0,16)*scale_factor,.27*scale_factor)
    elif j==1:
        thumb("hip",m,p+Vector2(0,18)*scale_factor,.28*scale_factor)
        thumb("chest",m,p+Vector2(0,6)*scale_factor,.28*scale_factor)
    elif j==2:
        thumb("core",m,p,.95*scale_factor)
    else:
        var chain = doll.chain_data(j-3)
        var total = chain.lengths[0]+chain.lengths[1]+chain.lengths[2]
        if piece!=0:
            var part = piece-1
            var sc = 38.*scale_factor/chain.lengths[part]
            thumb(doll.limb_art(j-3,part),values[part],p-Vector2(0,19*scale_factor),sc,doll.limb_flip(j-3,part))
            return
        var sc = 46.*scale_factor/total
        var q = p-Vector2(0,22*scale_factor)
        for n in 3:
            thumb(doll.limb_art(j-3,n),values[n],q,sc,doll.limb_flip(j-3,n))
            thumb("joint"+str(values[n]) if doll.skin.classic else "joint",values[n],q,sc*chain.radii[n]/14)
            q.y+=chain.lengths[n]*sc

func current(j):
    if j<3: return doll.modules[j]
    var mats = doll.modules[j]
    if j==slot and section: return mats[section-1]
    return mats[0] if mats[0]==mats[1] and mats[1]==mats[2] else -1

func slot_parts(j:int) -> Array:
    if j==0 and doll.skin.basic(): return ["head"]
    match j:
        0: return ["head","hair-1","hair1"]
        1: return ["torso","hip","neck"]
        2: return ["core"]
        3: return ["ra0","ra1","ra2","tool"]
        4: return ["la0","la1","la2"]
        5: return ["rl0","rl1","rl2"]
        _: return ["ll0","ll1","ll2"]

func slot_bones(j:int) -> Array:
    if j==0 and doll.skin.basic(): return ["neck","head"]
    match j:
        0: return ["neck","head","hair-1","hair1"]
        1: return ["pelvis","body","neck","core"]
        2: return ["core"]
        3: return ["ra0","ra1","ra2","grip"]
        4: return ["la0","la1","la2"]
        5: return ["rl0","rl1","rl2"]
        _: return ["ll0","ll1","ll2"]

func fine_keys() -> Array:
    return slot_parts(slot) if fine_target==0 else slot_bones(slot)

func fine_key() -> String:
    var keys = fine_keys()
    var idx = clampi(part_sel if fine_target==0 else bone_sel, 0, keys.size()-1)
    return keys[idx]

func fine_fields() -> Array:
    if fine_target==0:
        return [["offx","偏移X"],["offy","偏移Y"],["rot","旋转"],["sx","缩放X"],["sy","缩放Y"],["z","层级"]]
    var result = [["rot","旋转"],["offx","偏移X"],["offy","偏移Y"],["scale","缩放"]]
    if fine_key() in Doll.LIMB_BONES: result.append(["len","长度"])
    return result

func fine_get(field:String):
    if fine_target==0: return doll.part_get(fine_key(), field)
    return doll.bone_get(fine_key(), field)

func fine_set(field:String, value):
    if fine_target==0: doll.part_set(fine_key(), field, value)
    else: doll.bone_set(fine_key(), field, value)

func fine_text(field:String, value) -> String:
    match field:
        "rot": return "%+d°" % roundi(value)
        "z": return "%+d" % roundi(value)
        "sx", "sy", "scale", "len": return "%d%%" % roundi(value*100.)
    return "%+.1f" % value

func fine_nudge(field:String, dir:int):
    var lim = FINE_LIMIT[field]
    var step = FINE_STEP[field]
    var value = fine_get(field)+dir*step
    if field=="z": value = round(value)
    fine_set(field, clampf(value, lim[0], lim[1]))

func fine_drag(field:String, x:float):
    var lim = FINE_LIMIT[field]
    var step = FINE_STEP[field]
    var u = clampf((x-1116.)/266., 0., 1.)
    var value = lerpf(lim[0], lim[1], u)
    value = round(value/step)*step
    if field=="z": value = round(value)
    fine_set(field, clampf(value, lim[0], lim[1]))

func bone_slot(bid:String) -> Array:
    for j in 7:
        var idx = slot_bones(j).find(bid)
        if idx>=0: return [j,idx]
    return []

func select_bone(bid:String):
    var where = bone_slot(bid)
    if where.is_empty(): return
    slot = where[0]
    bone_sel = where[1]
    fine_target = 1
    if slot>=3: section = mini(bone_sel+1,3)

func bone_pick(pos:Vector2) -> String:
    var best = ""
    var best_d = 16.
    for id in Doll.BONE_IDS:
        if doll.bone_lost(id): continue
        if id=="grip" and not (doll.weapon or doll.action in [3,7,8,9,10]): continue
        var p = doll.point(id)
        var reach = doll.bones[id].get_length()*(doll.bone_len(id) if id in Doll.LIMB_BONES else 1.0)
        var q = p+Vector2.from_angle(doll.absolute_angle(id)+PI/2)*reach
        var d = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,p,q))
        if d<best_d:
            best_d = d
            best = id
    return best

func draw_ui():
    buttons.clear()
    sliders.clear()
    if field or not fine:
        doll.highlight_bone = ""
        doll.highlight_part = ""
    if diagnosis.showing:
        diagnosis.draw(self)
        return
    if hall.visible:
        hall.hud()
        return
    if exploring:
        city.hud(self)
        return
    box(Rect2(0,0,1440,91),Color("0d1421f5"))
    line(Vector2(0,90),Vector2(1440,90),Color("6f614d"))
    thumb("core",doll.modules[2],Vector2(67,45),1.3)
    text("星律人偶工坊",116,47,31,WHITE,0,serif)
    text("A S T R A L    •    A T E L I E R",118,71,12,GOLD,0,latin)
    if field:
        text("试动场    /    "+doll.action_label(doll.action),391,52,18,GOLD)
        button("field","返回工坊   Esc",1225,24,171,44,false,17,true)
        box(Rect2(0,815,1440,85),PANEL)
        text("W A S D  移动    Shift  奔跑    J  挥击(连按连斩)    K  闪避    L  格挡    U  重击    I  施法    O  拾取    H  受击    B  骨骼",0,866,17,WHITE,1440)
        return
    var names = CLASSIC_NAMES if doll.skin.classic else Forms.NAMES if doll.skin.basic() else NAMES
    var series = CLASSIC_SERIES if doll.skin.classic else Forms.SERIES if doll.skin.basic() else SERIES
    var materials = CLASSIC_MATERIAL if doll.skin.classic else MATERIAL
    var colors = CLASSIC_COLORS if doll.skin.classic else COLORS
    var joints = CLASSIC_JOINTS if doll.skin.classic else JOINTS
    for i in 3:
        button("set"+str(i),MATERIAL[i],352+i*88,25,80,42,not doll.skin.classic and full_set(i))
    button("classic","旧版" if not doll.skin.classic else "新版",616,25,82,42,doll.skin.classic)
    button("mix","随机",709,25,68,42)
    button("hall","工坊 H",784,25,71,42,false,15,true)
    button("reset","复原",862,25,90,42)
    button("load","读取",964,25,90,42)
    button("save","保存装配",1066,25,126,42)
    button("field","试动场",1203,25,84,42,false,16)
    button("city","城区  M",1297,25,99,42,false,17,true)
    text("防具",466,132,16,GOLD)
    for i in 3:
        button("suit"+str(i),Forms.SETS[i],516+i*118,108,109,36,doll.skin.basic() and doll.skin.armor==i,16)
    button("ornate","礼装",870,108,109,36,not doll.skin.classic and not doll.skin.plain,16)
    panel(44,123,304,593)
    text("素体装配",69,166,24,WHITE,0,serif)
    var intact = 7
    for i in 4:
        if doll.lost[i]: intact -= 1
    text("%d   /   7" % intact,245,164,17,GOLD,78,latin)
    line(Vector2(68,186),Vector2(324,186))
    for j in 7:
        var y = 201+j*69
        var active = j==slot
        var id = "slot"+str(j)
        button(id,"",62,y,268,61,active)
        var limb_lost = j>=3 and doll.lost[j-3]
        var mat = current(j) if j!=slot or not section else (doll.modules[j][0] if doll.modules[j].count(doll.modules[j][0])==3 else -1)
        var title = "已断肢" if limb_lost else (names[j][mat] if j<3 else (series[mat] if mat>=0 else "混合装配"))
        if active:
            box(Rect2(62,y,4,61),GOLD)
        illustration(j,doll.modules[j],Vector2(99,y+30))
        text(SLOTS[j],137,y+37,18,GOLD if active else WHITE)
        text(title,197,y+36,15,Color("d98a86") if limb_lost else (colors[mat] if mat>=0 else MINT))
        text("›",301,y+38,24,GOLD if active else MUTED,0,latin)
    panel(1092,123,304,593)
    if maim:
        text("断肢设定",1117,166,24,WHITE,0,serif)
        text("残躯",1314,164,16,GOLD,74)
        line(Vector2(1116,186),Vector2(1372,186))
        draw_maim()
    elif fine:
        text(SLOTS[slot]+"微调",1117,166,24,WHITE,0,serif)
        text("精调",1314,164,16,GOLD,74)
        line(Vector2(1116,186),Vector2(1372,186))
        draw_fine()
    else:
        text(SLOTS[slot]+"调校",1117,166,24,WHITE,0,serif)
        text("0"+str(slot+1),1314,164,18,GOLD,74,latin)
        line(Vector2(1116,186),Vector2(1372,186))
        var tabs = ["整臂","上臂","前臂","手掌"] if slot<5 else ["整腿","大腿","小腿","足部"]
        if slot>=3:
            for n in 4:
                button("part"+str(n),tabs[n],1114+n*66,205,62,36,section==n,15)
        else:
            text(["发型与面容","胸甲与裙甲","动力核心"][slot],1116,229,17,GOLD)
        for m in 3:
            var x = 1114+m*89
            button("mat"+str(m),"",x,255,82,119,current(slot)==m)
            illustration(slot,m if slot<3 else [m,m,m],Vector2(x+41,298),1.55,section)
            text(materials[m],x,358,16,colors[m],82)
            if current(slot)==m: diamond(Vector2(x+72,265),4)
        text("关节遮盖",1116,414,17,WHITE)
        text("全身",1338,414,14,MUTED)
        for n in 5:
            button("join"+str(n),joints[n],1114+n*53,430,49,37,doll.connector==n,14)
        text("武器",1116,509,17,WHITE)
        if doll.weapon:
            var grip="单手 · 右手" if not doll.two_handed() else "双手 · 共同持握"
            if not doll.has_weapon(): grip="已收起 · 需要双手" if doll.two_handed() else "已收起 · 需要右手"
            text(grip,1190,509,14,MUTED,183)
        for n in 3:
            var title=Forms.item(Forms.WEAPONS[n]).name if doll.skin.basic() and n else WEAPONS[n]
            button("item"+str(n),title,1114+n*89,525,82,37,doll.weapon==n,15)
        line(Vector2(1116,587),Vector2(1372,587))
        button("rig","骨骼 B",1114,607,64,41,doll.show_rig,13)
        button("spread","拆解 X",1183,607,64,41,explode,13)
        button("fine","微调 F",1252,607,64,41,fine,13)
        button("maim","断肢 G",1321,607,64,41,maim,13)
        text("拖动手脚摆姿势  ·  右键反折",1092,687,15,MUTED,304)
    button("prev","‹",585,695,44,35,false,24)
    text(Doll.DIRECTIONS[doll.facing],631,719,17,GOLD,178)
    button("next","›",811,695,44,35,false,24)
    text("头部",372,710,15,MUTED)
    button("smaller","−",416,687,34,34)
    text(str(doll.head_percent)+"%",451,710,15,WHITE,52)
    button("larger","+",505,687,34,34)
    text("缩放",896,710,15,MUTED)
    button("minus","−",941,687,34,34)
    text(str(roundi(zoom*100))+"%",972,710,14,MUTED,64)
    button("plus","+",1034,687,34,34)
    if timer>0:
        box(Rect2(540,149,360,39),Color("142433f5"),Color("566866"))
        text(notice,540,175,16,MINT,360)
    box(Rect2(0,753,1440,147),PANEL)
    line(Vector2(0,753),Vector2(1440,753),Color("70604b"))
    text("动作预览",53,803,22,WHITE,0,serif)
    for n in Doll.ACTIONS.size():
        button("act"+str(n),doll.action_label(n),217+n*81,772,77,44,doll.action==n,15)
    button("speed",str(SPEEDS[rate])+" ×",1215,772,171,44)
    button("play","暂 停" if play else "播 放",54,836,122,42,false,16,true)
    buttons["seek"]=Rect2(208,835,968,43)
    line(Vector2(217,857),Vector2(1178,857),EDGE,3)
    for n in 41:
        var x = 217+961*n/40.
        line(Vector2(x,850 if n%5==0 else 854),Vector2(x,863 if n%5==0 else 860),MUTED)
    var cursor = Vector2(217+961*doll.phase,857)
    line(Vector2(217,857),cursor,GOLD,3)
    diamond(cursor,9)
    diamond(cursor,4,DARK)
    var length_sec = Doll.DURATIONS[doll.action]
    text("%04.2f  /  %04.2f s" % [length_sec*doll.phase,length_sec],1215,864,18,GOLD,171,latin)

func draw_maim():
    text("缺失肢体",1116,216,15,MUTED)
    var limb_names = ["右臂","左臂","右腿","左腿"]
    for i in 4:
        var x = 1114+(i%2)*140
        var y = 226+(i/2)*48
        var on = doll.lost[i]
        button("lose"+str(i),limb_names[i]+("  已断" if on else "  完整"),x,y,132,40,on,14)
    line(Vector2(1116,326),Vector2(1382,326))
    text("快速预设",1116,350,15,MUTED)
    button("pre_nolegs","双腿全断",1114,360,132,34,false,14)
    button("pre_oneleg","单腿缺失",1254,360,132,34,false,14)
    button("pre_noarms","双臂全断",1114,400,132,34,false,14)
    button("pre_arm","仅右臂缺失",1254,400,132,34,false,14)
    button("clearlost","恢复完整躯体",1114,440,272,34,false,14)
    line(Vector2(1116,492),Vector2(1382,492))
    text("当前动作差分",1116,516,15,WHITE)
    var rows = [["待机",doll.action_label(0)],["移动",doll.action_label(1)+" / "+doll.action_label(2)],["攻击",doll.action_label(3)+" / "+doll.action_label(7)+" / "+doll.action_label(8)],["防御",doll.action_label(9)+" / "+doll.action_label(10)+" / "+doll.action_label(11)],["倒地",doll.action_label(5)+" / "+doll.action_label(6)]]
    for n in rows.size():
        var y2 = 544+n*24
        text(rows[n][0],1116,y2,13,MUTED)
        text(rows[n][1],1168,y2,13,GOLD,214)
    button("maim","返回装配  G",1114,658,272,30,false,14)
    text("右臂缺失时收起武器，恢复后重新持握",1092,702,13,MUTED,304)

func draw_fine():
    doll.highlight_bone = fine_key() if fine_target==1 else ""
    doll.highlight_part = fine_key() if fine_target==0 else ""
    button("ft0","部件",1114,198,132,36,fine_target==0,15)
    button("ft1","骨骼",1254,198,132,36,fine_target==1,15)
    var keys = fine_keys()
    var names = PART_NAMES if fine_target==0 else BONE_NAMES
    var chosen = clampi(part_sel if fine_target==0 else bone_sel, 0, keys.size()-1)
    var gap = 4.0
    var cw = (272.-gap*(keys.size()-1))/keys.size()
    for i in keys.size():
        var x = 1114+i*(cw+gap)
        button("sel"+str(i),names[keys[i]],x,244,cw,32,i==chosen,13)
    line(Vector2(1116,288),Vector2(1382,288))
    var fields = fine_fields()
    for n in fields.size():
        var field = fields[n][0]
        var label = fields[n][1]
        var y = 294+n*46
        var value = fine_get(field)
        var lim = FINE_LIMIT[field]
        text(label,1116,y+15,15,WHITE)
        text(fine_text(field,value),1160,y+15,15,GOLD,116)
        button("fdn_"+field,"−",1286,y-4,24,24,false,16)
        button("fup_"+field,"+",1356,y-4,24,24,false,16)
        var x0 = 1116.
        var x1 = 1382.
        var cy = y+31
        line(Vector2(x0,cy),Vector2(x1,cy),EDGE,3)
        var u = clampf((float(value)-lim[0])/(lim[1]-lim[0]),0.,1.)
        var kx = lerpf(x0,x1,u)
        line(Vector2(x0,cy),Vector2(kx,cy),GOLD,3)
        diamond(Vector2(kx,cy),6,GOLD)
        diamond(Vector2(kx,cy),3,DARK)
        sliders[field] = Rect2(x0-8,cy-10,x1-x0+16,20)
    line(Vector2(1116,584),Vector2(1382,584))
    button("sreset","重置当前",1114,594,132,36,false,15)
    button("sresetall","全部复原",1254,594,132,36,false,15)
    button("fine","返回装配  F",1114,638,272,36,false,15)
    text("拖动滑块或点按 ± 精调当前"+(("部位" if fine_target==0 else "骨骼")),1092,696,14,MUTED,304)

func message(s):
    notice = s
    timer = 1.8

func unpin():
    doll.targets.clear()
    doll.bend_flip.clear()
    drag = -1

func transition(seconds:float):
    doll.capture_pose()
    blend_duration=seconds
    blend_time=seconds

func animate(which):
    unpin()
    var keep_stride = doll.action in [1,2] and which in [1,2] and doll.action!=which
    if doll.action!=6 and which!=doll.action:
        transition(.105 if which in [3,4,5,7,8,9,10,11] else .14)
    else:
        blend_time=0.
    if not keep_stride:
        doll.phase = .25 if which in [1,2] else 0.
    doll.action = which
    play = true

func open_district():
    toggle_field()
    exploring=true
    city.visible=true
    ui.z_index=170
    city.live=hall.away
    if city.live: city.guard.parts=hall.state.current().health
    city.begin(randi_range(100000,999999))
    if city.live:
        Body.apply(doll,city.guard.parts)
    place_doll(Vector2.ZERO,0.)

func place_doll(travel,dt):
    city.update_view(travel,dt)
    doll.visible=not city.overview
    shadow.visible=doll.visible
    if not doll.visible: return
    var foot=city.screen(city.feet)
    avatar=foot-Vector2(0,46)*city.scale.x
    doll.position=avatar
    doll.scale=Vector2.ONE*Motion.FIELD_SCALE*city.scale.x
    doll.spread=0.
    shadow.position=avatar
    shadow.scale=city.scale

func city_command(id):
    if id=="health": diagnosis.toggle(self)
    elif id.begins_with("aim") and city.guard.guarding():
        city.guard.target=int(id.right(1))
    elif id=="pack" and not city.overview:
        city.pack.open()
    elif id=="overview" and not city.district.indoor:
        city.overview=not city.overview
    elif id=="reroll" and city.overview and not city.live:
        city.begin((city.district.round_seed%900000)+100000)
        city.overview=true
        animate(0)
    elif (id.begins_with("pin") or id.begins_with("loc")) and city.overview:
        var n=int(id.substr(3))
        var site=city.district.places[n]
        city.pin=null if city.pin==site else site
    elif id=="inspect" and not city.overview:
        if city.use():
            extracted=true
            toggle_field()
            message("已撤离  ·  本次搜查 "+str(city.found)+" 处")
            return
    if city.pack.showing:
        buttons.clear()
        hover=""
    place_doll(Vector2.ZERO,0.)
    ui.queue_redraw()

func abandon():
    if not city.live and city.pack.bag.items.is_empty():
        toggle_field()
    else:
        city.pack.open()
        city.pack.quitting=true
        buttons.clear()
        ui.queue_redraw()

func toggle_field():
    var from_hall=exploring and hall.away
    if exploring:
        city.visible=false
        exploring=false
        ui.z_index=0
        doll.visible=true
        shadow.scale=Vector2.ONE
    field = not field
    backdrop.field = field
    backdrop.queue_redraw()
    shadow.visible = field
    if field:
        initial = {"pose":doll.action,"t":doll.phase,"play":play,"facing":doll.facing,"targets":doll.targets.duplicate(),"bends":doll.bend_flip.duplicate()}
        avatar = Vector2(720,450)
        dash_dir=Vector2.RIGHT if doll.facing==0 else Vector2.LEFT
        animate(0)
    else:
        doll.action = initial.pose
        doll.phase = initial.t
        doll.facing = initial.facing
        doll.targets = initial.targets
        doll.bend_flip = initial.bends
        play = initial.play
    drag = -1
    blend_time=0.
    hover = ""
    if from_hall: hall.return_trip(extracted)
    if not exploring:
        city.pack.reset()
        city.guard.watch(null)
        buttons.clear()
    extracted=false

func valid_index(v,n):
    return (v is int or v is float) and v==int(v) and v>=0 and v<n

func apply_record(data):
    if not data is Dictionary or (data.get("format")!=1 and data.get("format")!=2): return false
    var size_pct = data.get("head",100 if data.format==1 else Doll.DEFAULT_HEAD)
    if not valid_index(size_pct,106) or size_pct<65: return false
    var parts = data.get("parts")
    if not parts is Array or parts.size()!=7: return false
    if not valid_index(data.get("joint"),5) or not valid_index(data.get("weapon"),3): return false
    var result = []
    for j in 7:
        if j<3:
            if not valid_index(parts[j],3): return false
            result.append(int(parts[j]))
        else:
            if not parts[j] is Array or parts[j].size()!=3: return false
            for m in parts[j]:
                if not valid_index(m,3): return false
            result.append(parts[j].map(func(v):return int(v)))
    doll.head_percent=int(size_pct)
    doll.skin.restore(data)
    doll.modules=result
    doll.connector=int(data.joint)
    doll.weapon=int(data.weapon)
    doll.part_tune = clean_tune(data.get("pt"), Doll.PART_SCHEMA, Doll.PART_KEYS)
    doll.bone_tune = clean_tune(data.get("bt"), Doll.BONE_SCHEMA, Doll.BONE_IDS)
    var lost_result = [false,false,false,false]
    var lost_data = data.get("lost")
    if lost_data is Array and lost_data.size()==4:
        for i in 4:
            lost_result[i] = bool(lost_data[i])
    doll.limp.fill(false)
    doll.lost = lost_result
    return true

func clean_tune(raw, schema:Dictionary, allowed:Array) -> Dictionary:
    var out = {}
    if not raw is Dictionary: return out
    for k in raw:
        if not (k is String) or not k in allowed: continue
        if not raw[k] is Dictionary: continue
        var row = {}
        for field in schema:
            var v = raw[k].get(field, schema[field])
            if not (v is int or v is float): v = schema[field]
            var lim = FINE_LIMIT[field]
            v = clampf(float(v), lim[0], lim[1])
            if field=="z": v = int(round(v))
            row[field] = v
        out[k] = row
    return out

func full_set(m):
    for j in 7:
        if j<3 and doll.modules[j]!=m: return false
        if j>=3 and doll.modules[j].count(m)!=3: return false
    return true

func bone_from_part() -> int:
    var parts = slot_parts(slot)
    var key = parts[clampi(part_sel, 0, parts.size()-1)]
    var bones = slot_bones(slot)
    var alias = key
    match key:
        "torso": alias = "body"
        "hip": alias = "pelvis"
        "tool": alias = "grip"
    return maxi(0, bones.find(alias))

func part_from_bone() -> int:
    var bones = slot_bones(slot)
    var key = bones[clampi(bone_sel, 0, bones.size()-1)]
    var parts = slot_parts(slot)
    var alias = key
    match key:
        "pelvis": alias = "hip"
        "body": alias = "torso"
        "grip": alias = "tool"
        "neck": return maxi(0, parts.find("neck"))
    if slot==0 and key in ["neck","head"]: return 0
    return maxi(0, parts.find(alias))

func command(id:String):
    if exploring and id=="field":
        abandon()
        return
    if id=="hall" and not field:
        hall.enter()
        return
    if exploring and id!="field" and id!="rig":
        city_command(id)
        return
    if id.begins_with("suit"):
        doll.skin.classic=false
        doll.skin.plain=true
        doll.skin.armor=int(id.right(1))
    elif id=="ornate":
        doll.skin.classic=false
        doll.skin.plain=false
    elif id.begins_with("set"):
        var m = id.right(1).to_int()
        doll.skin.classic=false
        doll.connector=0
        for j in 7:
            doll.modules[j]=m if j<3 else [m,m,m]
        section=0
    elif id.begins_with("slot"):
        slot = id.right(1).to_int()
        section = 0
        part_sel = 0
        bone_sel = 0
    elif id.begins_with("act"):
        animate(id.right(1).to_int())
    elif id.begins_with("part"):
        section = id.right(1).to_int()
    elif id.begins_with("fdn_"):
        fine_nudge(id.substr(4), -1)
    elif id.begins_with("fup_"):
        fine_nudge(id.substr(4), 1)
    elif id.begins_with("sel"):
        var idx = id.substr(3).to_int()
        if fine_target==0: part_sel = idx
        else: bone_sel = idx
    elif id.begins_with("ft"):
        var target = id.right(1).to_int()
        if target!=fine_target:
            if target==1:
                bone_sel = bone_from_part()
            else:
                part_sel = part_from_bone()
            fine_target = target
    elif id.begins_with("mat"):
        var m = id.right(1).to_int()
        if slot<3:
            doll.modules[slot]=m
        elif section==0:
            doll.modules[slot]=[m,m,m]
        else:
            doll.modules[slot][section-1]=m
    elif id.begins_with("join"):
        doll.connector = id.right(1).to_int()
    elif id.begins_with("item"):
        doll.weapon = id.right(1).to_int()
    elif id.begins_with("lose"):
        var limb = id.right(1).to_int()
        doll.lost[limb] = not doll.lost[limb]
        doll.targets.erase(limb)
        doll.bend_flip.erase(limb)
        unpin()
    else:
        match id:
            "classic":
                doll.skin.classic=not doll.skin.classic
            "mix":
                for j in 7:
                    doll.modules[j]=randi()%3 if j<3 else [randi()%3,randi()%3,randi()%3]
                doll.connector=0
                section=0
            "reset":
                doll.skin.classic=false
                doll.skin.plain=start_in_hall
                doll.skin.armor=0
                doll.head_percent=Doll.DEFAULT_HEAD
                doll.modules=original.duplicate(true)
                doll.connector=0
                doll.weapon=0
                doll.facing=0
                section=0
                doll.show_rig=false
                explode=false
                zoom=1.0
                rate=2
                fine=false
                maim=false
                fine_target=0
                part_sel=0
                bone_sel=0
                slider=""
                doll.lost=[false,false,false,false]
                doll.reset_tunes()
                animate(0)
                blend_time=0.
            "save":
                var f=FileAccess.open(SAVE_FILE,FileAccess.WRITE)
                if f:
                    f.store_string(JSON.stringify(record()))
                    f.flush()
                    message("装配已保存至本机" if f.get_error()==OK else "写入失败")
                else: message("无法写入存档")
            "load":
                var path = SAVE_FILE if FileAccess.file_exists(SAVE_FILE) else LEGACY_FILE
                if not FileAccess.file_exists(path): message("尚未保存装配")
                elif apply_record(JSON.parse_string(FileAccess.get_file_as_string(path))): message("已读取装配")
                else: message("装配数据无效，已保留当前组合")
            "fine":
                fine = not fine
                maim = false
                slider = ""
                if fine: doll.show_rig = true
            "maim":
                maim = not maim
                fine = false
                slider = ""
            "pre_nolegs":
                doll.lost=[false,false,true,true]
                unpin()
            "pre_oneleg":
                doll.lost=[false,false,true,false]
                unpin()
            "pre_noarms":
                doll.lost=[true,true,false,false]
                unpin()
            "pre_arm":
                doll.lost=[true,false,false,false]
                unpin()
            "clearlost":
                doll.lost=[false,false,false,false]
                unpin()
            "sreset":
                if fine_target==0: doll.part_reset(fine_key())
                else: doll.bone_reset(fine_key())
            "sresetall":
                slider = ""
                doll.reset_tunes()
            "field": toggle_field()
            "city":
                if hall.editor:
                    hall.enter()
                    hall.leave(true)
                else: open_district()
            "prev","next","left","right":
                unpin()
                doll.facing = 1 if id=="left" else 0 if id=="right" else 1-doll.facing
            "rig": doll.show_rig = not doll.show_rig
            "spread":
                explode=not explode
                unpin()
            "play":
                unpin()
                play=not play
            "speed": rate=(rate+1)%SPEEDS.size()
            "smaller": doll.head_percent=maxi(65,doll.head_percent-5)
            "larger": doll.head_percent=mini(105,doll.head_percent+5)
            "minus": zoom=maxf(.6,zoom-.1)
            "plus": zoom=minf(1.3,zoom+.1)
    ui.queue_redraw()

func at(p):
    for key in buttons:
        if buttons[key].has_point(p): return key
    return ""

func extremity(p):
    for k in 4:
        if doll.lost[k]: continue
        var id = Doll.KEYS[k]+"2"
        if p.distance_to(doll.point(id))<29 or p.distance_to(doll.point(id)+Vector2(0,17).rotated(doll.absolute_angle(id)))<25:
            return k
    return -1

func scrub(p):
    play=false
    blend_time=0.
    doll.phase=clampf((p.x-217)/961,0,1)

func _input(event):
    if exploring and city.live and city.guard.failed_save:
        if event is InputEventKey and event.pressed and event.keycode==KEY_P: city.guard.checkpoint(self)
        return
    if diagnosis.showing:
        diagnosis.handle(self,event)
        return
    if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_P:
        if (hall.visible and hall.page<0 and hall.state.active>=0) or (exploring and city.live and not city.overview and not city.pack.showing):
            diagnosis.toggle(self)
            return
    if hall.visible:
        hall.handle(event)
        return
    if exploring and city.pack.showing:
        var had_items=not city.pack.bag.items.is_empty()
        city.pack.handle(self,event)
        if not had_items and not city.pack.bag.items.is_empty() and city.pin==null:
            city.pin=city.district.places[7]
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if exploring:
            if event.keycode==KEY_M or (event.keycode==KEY_ESCAPE and city.overview):
                city_command("overview")
                return
            if city.overview:
                if event.keycode==KEY_R: city_command("reroll")
                return
            if event.keycode==KEY_E:
                city_command("inspect")
                return
            if event.keycode==KEY_TAB:
                city_command("pack")
                return
            if event.keycode==KEY_ESCAPE:
                abandon()
                return
            if event.keycode in [KEY_J,KEY_U,KEY_I]:
                city.guard.attack(self,{KEY_J:3,KEY_U:8,KEY_I:10}[event.keycode])
                return
            if event.keycode==KEY_SPACE:
                if doll.action in [0,1,2,3,7,8,9,10,11]: animate(4)
                return
        if event.keycode==KEY_B: command("rig")
        elif field:
            if event.keycode==KEY_ESCAPE: toggle_field()
            else:
                match event.keycode:
                    KEY_J:
                        if doll.action==3 and doll.phase>=.42: animate(7)
                        elif doll.action==7 and doll.phase>=.42: animate(8)
                        elif doll.action<3: animate(3)
                    KEY_K:
                        if doll.action in [0,1,2,3,7,8,9,10,11]: animate(4)
                    KEY_H:
                        if doll.action in [0,1,2,3,7,8,9,10,11]: animate(5)
                    KEY_U:
                        if doll.action in [0,1,2,3,7,8,9,10,11]: animate(8)
                    KEY_L:
                        if doll.action in [0,1,2]: animate(9)
                    KEY_I:
                        if doll.action in [0,1,2,3,7,8]: animate(10)
                    KEY_O:
                        if doll.action in [0,1,2]: animate(11)
        else:
            match event.keycode:
                KEY_H: command("hall")
                KEY_M: command("city")
                KEY_SPACE: command("play")
                KEY_X: command("spread")
                KEY_F: command("fine")
                KEY_G: command("maim")
                KEY_LEFT,KEY_A: command("left")
                KEY_RIGHT,KEY_D: command("right")
                KEY_R: command("mix")
                KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9: animate(event.keycode-KEY_1)
                KEY_0: animate(9)
                KEY_MINUS: animate(10)
                KEY_EQUAL: animate(11)
    if event is InputEventMouseMotion:
        if slider!="":
            fine_drag(slider, event.position.x)
        hover=at(event.position)
        var pos=doll.to_local(event.position)
        if drag==-2: scrub(event.position)
        elif drag>=0: doll.targets[drag]=pos
        var hand = hover!="" or (not field and extremity(pos)>=0)
        Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hand else Input.CURSOR_ARROW)
    if event is InputEventMouseButton:
        if not event.pressed:
            if event.button_index==MOUSE_BUTTON_LEFT:
                drag=-1
                slider=""
            return
        var id=at(event.position)
        if event.button_index==MOUSE_BUTTON_LEFT and id!="":
            if id=="seek":
                unpin()
                drag=-2
                scrub(event.position)
            else: command(id)
            return
        if exploring and not city.housing and not city.overview:
            if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
                city.street_zoom=clampf(city.street_zoom+(.065 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.065),.47,1.04)
        if exploring and not city.overview and id=="" and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
            city.guard.attack(self,3 if event.button_index==MOUSE_BUTTON_LEFT else 8,event.position-doll.position)
        if field: return
        if event.button_index==MOUSE_BUTTON_LEFT and fine:
            for field in sliders:
                if sliders[field].has_point(event.position):
                    slider=field
                    fine_drag(field, event.position.x)
                    return
        if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            command("plus" if event.button_index==MOUSE_BUTTON_WHEEL_UP else "minus")
            return
        var pos=doll.to_local(event.position)
        if event.button_index==MOUSE_BUTTON_LEFT and fine and fine_target==1 and doll.show_rig:
            var pick = bone_pick(pos)
            if pick!="":
                select_bone(pick)
                return
        var k=extremity(pos)
        if k>=0 and not explode:
            play=false
            blend_time=0.
            doll.show_rig=true
            slot=k+3
            section=0
            part_sel=0
            bone_sel=0
            if event.button_index==MOUSE_BUTTON_RIGHT:
                doll.bend_flip[k]=not doll.bend_flip.get(k,false)
            else:
                drag=k
                doll.targets[k]=pos
        elif event.button_index==MOUSE_BUTTON_LEFT:
            for j in [2,0,3,4,5,6,1]:
                if pos.distance_to(doll.hit_points[j])<[103,57,27,38,38,48,48][j]:
                    command("slot"+str(j))
                    break

func move_avatar(dt):
    var old_pos=avatar
    var move = Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))).normalized()
    if doll.action<3:
        var run = Input.is_key_pressed(KEY_SHIFT)
        if move.x!=0 and doll.facing!=int(move.x<0):
            if not doll.skin.classic:
                transition(.095)
                if doll.action in [1,2] and not doll.leg_one() and not doll.legs_gone():
                    doll.phase=fmod(doll.phase+.5,1.)
            doll.facing=int(move.x<0)
        if move!=Vector2.ZERO: dash_dir=move
        var state=0 if move==Vector2.ZERO else (2 if run else 1)
        if state!=doll.action: animate(state)
        avatar+=move*dt*Motion.TRAVEL_SPEED[state]*doll.move_speed_factor(state)
    elif doll.action==4:
        var dash_scale = .55 if doll.legs_gone() else (.78 if doll.leg_one() else 1.)
        if doll.legs_gone() and doll.arms_gone(): dash_scale = .21
        avatar+=dash_dir*dt*430*sin(PI*doll.phase)*dash_scale
    if exploring:
        var mult=Body.speed(city.guard.parts) if city.live else 1.
        place_doll((avatar-old_pos)*mult,dt)
        return
    avatar=avatar.clamp(Vector2(76,197),Vector2(1364,749))
    doll.position=avatar
    doll.scale=Vector2.ONE*Motion.FIELD_SCALE
    doll.spread=0
    shadow.position=avatar

func _process(dt):
    if exploring and city.live and city.guard.failed_save:
        if diagnosis.showing: diagnosis.toggle(self)
        ui.queue_redraw()
        return
    if diagnosis.showing: return
    if hall.visible:
        hall.tick(dt)
        return
    timer-=dt
    if exploring and (city.overview or city.pack.showing):
        ui.queue_redraw()
        return
    if field:
        move_avatar(dt)
        if exploring and city.live:
            city.guard.tick(self,dt)
            if Body.fatal(city.guard.parts):
                toggle_field()
                return
    else:
        doll.spread=move_toward(doll.spread,1.0 if explode else 0.0,dt*4)
        layout()
    if play:
        var speed = Motion.FIELD_RATE[doll.action] if field else SPEEDS[rate]
        if exploring and city.live and doll.action in [3,7,8,9,10]:
            for i in [0,1]:
                if not doll.lost[i]: speed*=Body.factor(city.guard.parts[i])
        doll.phase+=dt*speed/Doll.DURATIONS[doll.action]
        if doll.phase>=1:
            if field and doll.action>=3: animate(0)
            else: doll.phase=fmod(doll.phase,1.)
        blend_time=maxf(0.,blend_time-dt)
    var blend = smoothstep(0.,1.,1.-blend_time/blend_duration) if blend_time>0. else 1.
    if not field:
        doll.highlight_bone = fine_key() if fine and fine_target==1 else ""
        doll.highlight_part = fine_key() if fine and fine_target==0 else ""
    else:
        doll.highlight_bone = ""
        doll.highlight_part = ""
    doll.pose(blend)
    ui.queue_redraw()

func layout():
    var sc = zoom*(.94-.15*doll.spread)
    doll.position = BASE+Vector2(0,12+(sc-.94)*60)
    doll.scale = Vector2.ONE*sc
