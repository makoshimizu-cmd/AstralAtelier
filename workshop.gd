extends Node2D
const State=preload("res://workshop_state.gd")
const Pack=preload("res://raid/pack_view.gd")
const Loot=preload("res://raid/loot.gd")
var selected=""
var receipt={}
const Motion=preload("res://motion.gd")
const Doll=preload("res://doll.gd")
const Forms=preload("res://forms.gd")
var wardrobe=false
const ROOM=preload("res://art/hall/room.png")
const SET=preload("res://art/hall/stations.png")
const EXTRA=preload("res://art/hall/upgrades.png")
const CUT=[
    [58,7,301,403],[423,41,409,349],[859,34,381,371],
    [10,432,397,374],[423,428,394,381],[849,424,395,381],
    [47,828,323,405],[515,838,224,394],[879,864,330,361],
    [129,10,195,366],[532,10,194,366],[935,9,194,367],
    [67,402,267,369],[391,425,413,337],[844,481,389,274],
    [19,806,372,401],[420,847,407,346],[913,778,236,433],[432,94,144,292]]
const TITLES=["生命维持舱","人偶陈列架","组装台","研究台","回收设备","派遣终端","档案柜","制造台"]
const CENTERS=[Vector2(720,218),Vector2(314,234),Vector2(285,462),Vector2(1150,459),Vector2(383,676),Vector2(1058,676),Vector2(1122,233),Vector2(483,456)]
const SIZES=[Vector2(191,247),Vector2(258,195),Vector2(196,164),Vector2(192,164),Vector2(180,156),Vector2(182,163),Vector2(159,189),Vector2(124,132)]
const JADE=Color("8de9d9")
const GOLD=Color("f1ce8e")
const DIM=Color("b5c0c9")
const PAPER=Color("fff5db")
const INK=Color("0b1420f5")
var state=State.new()
var initialized=false
var editor=false
var away=false
var page=-1
var feet=Vector2(720,544)
var figures=[]
var clock=0.
var tip=""
var duration=0.
var mat=1
var slot=3
var job=0
var tab=0
var offset=0
var confirm=false
var used=-1
var model=Doll.new()
var near=-1
var move_blend=0.
var glow=GradientTexture2D.new()
@onready var lab=get_parent()

func _ready():
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    var gradient=Gradient.new()
    gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.31),Color(1,1,1,0)])
    gradient.offsets=PackedFloat32Array([0.,.48,1.])
    glow.gradient=gradient
    glow.fill=GradientTexture2D.FILL_RADIAL
    glow.fill_from=Vector2(.5,.5)
    glow.fill_to=Vector2(1,.5)
    glow.width=192
    glow.height=192
    model.visible=false
    model.z_index=330
    add_child(model)
    for i in 5:
        var actor=Doll.new()
        # Rear limb layers have negative relative Z. Keep the whole rig above the floor.
        actor.z_index=65
        add_child(actor)
        actor.visible=false
        figures.append(actor)

func enter():
    if not initialized:
        state.start(lab.record())
        initialized=true
    editor=false
    away=false
    lab.hover=""
    lab.drag=-1
    lab.slider=""
    lab.doll.visible=false
    lab.backdrop.visible=false
    lab.ui.z_index=170
    visible=true
    open(-1)
    refresh()
    if state.recovery!="":
        tell(state.recovery)
        duration=7.
        state.recovery=""

func leave(for_city):
    if state.active<0:
        open(1)
        tell("暂无出击人偶，可免费制造粗制人偶")
        return
    if not lab.apply_record(state.roster[state.active].record):
        tell("无法加载这具人偶的装配")
        return
    if for_city:
        if State.Body.fatal(state.current().health):
            tell("要害毁坏，请按 P 维修头部或躯干，或更换部件")
            return
        state.pending=true
        if not state.save():
            state.pending=false
            tell("存档无法写入，未出击")
            return
    visible=false
    lab.ui.z_index=0
    lab.backdrop.visible=true
    lab.doll.visible=true
    lab.hover=""
    lab.animate(0)
    lab.layout()
    editor=not for_city
    away=for_city
    if for_city: lab.open_district()

func return_trip(extracted):
    if not state.pending: return
    var report=""
    var brought=lab.city.pack.bag.contents()
    var parts=state.current().health
    if extracted and not State.Body.fatal(parts):
        state.pending=false
        state.returned.append_array(lab.city.guard.freed)
        report=state.settle(brought)
    else:
        extracted=false
        report=state.fail_trip("头部毁坏" if parts[4].hp<=0 else "躯干毁坏" if parts[5].hp<=0 else "放弃探索")
    state.save()
    enter()
    if extracted:
        receipt=brought
        open(7)
    tell(report)
    if not extracted: duration=7.

func refresh():
    for f in figures: f.visible=false
    for i in state.roster.size():
        var d=state.roster[i]
        var p=Vector2(314+(i-1)*77,246) if i<3 else Vector2(477,260)
        configure(figures[i],d.record,p,.19)
        figures[i].visible=d.job<0
        if i==state.active:
            configure(figures[4],d.record,feet-Vector2(0,54),.27)
    place_display()
    near=nearest()
    queue_redraw()
    lab.ui.queue_redraw()

func place_display():
    for i in mini(4,state.roster.size()):
        var f=figures[i]
        var modal_rack=page==1 and i<3
        f.z_index=335 if modal_rack else 65
        f.scale=Vector2.ONE*(.179 if modal_rack else .19)
        if modal_rack:
            f.position=Vector2(396+(i-1)*74,410)
        else:
            f.position=Vector2(314+(i-1)*77,246) if i<3 else Vector2(477,245)

func configure(actor,r,p,k):
    actor.modules=r.parts.duplicate(true)
    actor.skin.restore(r)
    actor.head_percent=r.get("head",80)
    actor.weapon=r.weapon if k>.2 else 0
    actor.connector=r.joint
    actor.lost=r.get("lost",[false,false,false,false]).duplicate()
    State.Body.apply(actor,r.health)
    actor.part_tune=r.get("pt",{}).duplicate(true)
    actor.bone_tune=r.get("bt",{}).duplicate(true)
    actor.scale=Vector2.ONE*k
    actor.position=p
    actor.visible=true
    actor.pose()

func open(i):
    wardrobe=false
    if i!=7: receipt.clear()
    selected=""
    page=i
    used=-1
    model.visible=false
    place_display()
    tab=0
    offset=0
    confirm=false
    duration=0.
    lab.hover=""
    lab.buttons.clear()
    lab.ui.queue_redraw()

func tell(s):
    tip=s
    duration=3.2

func run(id):
    if id=="": return
    if id=="health":
        lab.diagnosis.toggle(lab)
        return
    if id=="store":
        open(7)
        return
    if id.begins_with("goods/"):
        selected=id.substr(6)
        confirm=false
        duration=0.
        return
    if id=="assembly":
        slot=3
        mat=1
        if selected!="":
            for i in 3:
                if selected in Loot.TOOLS[i] or Loot.item(selected).group in Loot.PART_GROUPS[i]: mat=i
        open(8)
        return
    if id=="bench":
        open(2)
        return
    if id.begins_with("station"):
        open(8 if id=="station7" else int(id.right(1)))
        return
    if id=="close":
        open(-1)
        return
    if id in ["detail","city"]:
        leave(id=="city")
        return
    var index=int(id.right(1))
    var result=""
    var id_part=slot*3+mat
    match id:
        "wardrobe":
            wardrobe=not wardrobe
        "rest": result=state.settle()
        "expand": result=state.expand()
        "new": result=state.make(mat)
        "make": result=state.manufacture(id_part)
        "special": result=state.manufacture(id_part,true)
        "salvage":
            if not state.stash.has(selected): return
            if not confirm and Loot.item(selected).type!="common":
                confirm=true
                tell("再次点击确认回收  ·  "+Loot.item(selected).name)
                return
            confirm=false
            result=state.salvage(selected)
            if not state.stash.has(selected): selected=""
        "install":
            result=state.install(id_part,used)
            used=-1
        "cycle":
            var choices=[-1]
            for j in state.returned.size():
                if state.returned[j].id==id_part: choices.append(j)
            used=choices[(choices.find(used)+1)%choices.size()]
        "flip": model.facing=1-model.facing
        "weapon":
            if state.active>=0:
                state.current().weapon=(state.current().weapon+1)%3
                result=weapon_label(state.current())
        "advance": result=state.advance()
        "prev": offset=maxi(0,offset-1); selected=""; confirm=false
        "next": offset+=1; selected=""; confirm=false
        "lost":
            if not confirm:
                confirm=true
                tell("确认后这具人偶只保留在遗失记录里")
                return
            result=state.lose()
            confirm=false
            tab=2
            offset=0
        _:
            if id.begins_with("equip"):
                if state.active<0: return
                state.current().weapon=index
                result=weapon_label(state.current())
            elif id.begins_with("suit") or id=="ornate":
                if state.active<0: return
                var r=state.current()
                r.armor=index if id!="ornate" else 0
                r.plain=id!="ornate"
                result="已更新出击外观  ·  "+state.roster[state.active].name
            elif id.begins_with("pick"):
                if index<state.roster.size() and state.roster[index].job<0:
                    state.active=index
                    result="已选定出击人偶"
            elif id.begins_with("mat"): mat=index; used=-1
            elif id.begins_with("slot"): slot=index; used=-1
            elif id.begins_with("job"): job=index
            elif id.begins_with("send"): result=state.hire(index,job)
            elif id.begins_with("tech"): result=state.study(index)
            elif id.begins_with("tab"):
                tab=index
                confirm=false
                offset=0
            elif id.begins_with("scrap"):
                result=state.recycle(int(id.substr(5)))
    if result!="":
        tell(result)
        state.save()
        refresh()
    else: duration=0.
    lab.ui.queue_redraw()

func bounds(i):
    return Rect2(CENTERS[i]-SIZES[i]*.5,SIZES[i])

func nearest():
    var best=118.
    var found=-1
    for i in 8:
        var r=bounds(i)
        var d=feet.distance_to(feet.clamp(r.position,r.end))
        if d<best:
            found=i
            best=d
    return found

func walkable(p):
    if p.x<96 or p.x>1344 or p.y<256 or p.y>788: return false
    for i in 8:
        if bounds(i).grow_individual(15,12,15,36).has_point(p): return false
    if p.y<340 and (p.x<150 or p.x>1290 or absf(p.x-720)<186): return false
    if p.y>665 and (p.x<251 or p.x>1189): return false
    if state.capacity==4 and p.y<355 and absf(p.x-477)<43: return false
    if state.recycled>=3 and 478<p.x and p.x<583 and 662<p.y and p.y<758: return false
    return true

func handle(event):
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_TAB:
            open(-1 if page==7 else 7)
        elif page==2 and event.keycode==KEY_H:
            leave(false)
        elif event.keycode in [KEY_ESCAPE,KEY_H]:
            if page!=-1: open(-1)
            elif event.keycode==KEY_H: leave(false)
        elif page==-1:
            match event.keycode:
                KEY_M: leave(true)
                KEY_E:
                    if near>=0: open(8 if near==7 else near)
                    else: tell("靠近设施按 E，或直接点击设施")
                KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7: open(event.keycode-KEY_1)
                KEY_8: open(8)
    elif event is InputEventMouseMotion:
        lab.hover=lab.at(event.position)
        Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if lab.hover!="" else Input.CURSOR_ARROW)
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index==MOUSE_BUTTON_LEFT: run(lab.at(event.position))
        elif event.button_index==MOUSE_BUTTON_RIGHT: open(-1)

func tick(dt):
    clock+=dt
    duration-=dt
    var actor=figures[4]
    var move=Vector2.ZERO
    var pace=2 if Input.is_key_pressed(KEY_SHIFT) else 1
    var prev=feet
    if page<0 and actor.visible:
        move=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))).normalized()
        if move.x!=0: actor.facing=int(move.x<0)
        var v=move*minf(.07,dt)*Motion.TRAVEL_SPEED[pace]*actor.scale.x/Motion.FIELD_SCALE*actor.move_speed_factor(pace)
        if walkable(feet+Vector2(v.x,0)): feet.x+=v.x
        if walkable(feet+Vector2(0,v.y)): feet.y+=v.y
        actor.position=feet-Vector2(0,54)
        near=nearest()
    var action=0 if prev==feet else pace
    if action!=actor.action:
        actor.capture_pose()
        move_blend=.12
        actor.action=action
    move_blend=maxf(0.,move_blend-dt)
    for f in figures:
        if f.visible:
            f.phase=fmod(f.phase+dt*Motion.FIELD_RATE[f.action]/Doll.DURATIONS[f.action],1.)
            f.pose(1.-move_blend/.12 if f==actor else 1.)
    queue_redraw()
    lab.ui.queue_redraw()

func art(node,i,r,tint=Color.WHITE):
    var b=CUT[i]
    node.draw_texture_rect_region(SET if i<9 or i==18 else EXTRA,r,Rect2(b[0],b[1],b[2],b[3]),tint)

func light(p,size,c):
    draw_texture_rect(glow,Rect2(p-size*.5,size),false,c)

func decor(i,x,y,h):
    var w=h*CUT[i][2]/CUT[i][3]
    light(Vector2(x,y),Vector2(w*1.65,h*.55),Color("030711c0"))
    art(self,i,Rect2(x-w*.5,y-h,w,h))

func _draw():
    if not initialized: return
    draw_texture_rect(ROOM,Rect2(0,74,1440,760),false)
    for x in [123,1317]:
        decor(15,x,323,110)
        decor(17,x,698,125)
        light(Vector2(x,602),Vector2(160,203),Color(1,.60,.21,.21+.04*sin(clock*4)))
    decor(16,202,739,96)
    decor(16,1217,745,86)
    for side in [-1,1]:
        decor(17,720+side*158,310,136)
        light(Vector2(720+side*158,213),Vector2(145,196),Color("ffa53030"))
    var pulse=.5+.5*sin(clock*2.1)
    light(CENTERS[0]+Vector2(0,82),Vector2(524,365),Color(.13,.97,1,.24+pulse*.11))
    if state.phase>=1: decor(7,604,349,104)
    if state.phase>=2: decor(7,836,349,104)
    if state.phase>=3:
        for side in [-1,1]: decor(15,720+side*183,342,61)
    if state.recycled>=3: decor(13,513,737,112)
    if state.archive.size()>2: decor(14,993,319,74)
    if state.roster.any(func(d):return d.job>=0): decor(12,939,731,121)
    if state.capacity==4: art(self,18,Rect2(438,174,82,155))
    for i in 8:
        var d=bounds(i)
        var hot=page<0 and (lab.hover=="station"+str(i) or near==i)
        light(CENTERS[i]+Vector2(0,d.size.y*.42),d.size*Vector2(1.68,.64),Color("03060af0"))
        art(self,8 if i==7 else i,Rect2(d.position+Vector2(6,11),d.size),Color("03081582"))
        if hot: light(CENTERS[i],d.size*1.7,Color("ffbf4566"))
        art(self,8 if i==7 else i,d,Color(1.24,1.18,1.08) if hot else Color.WHITE)
    for i in 3:
        if state.research[i]: decor(9+i,989+i*33,544,65)
    for i in 32:
        var age=fmod(clock*.095+i*.371,1.)
        var x=211+fmod(i*411.1,1018.)+sin(clock*.56+i)*16.
        draw_circle(Vector2(x,714-age*481),.7+i%3*.37,Color(1.,.85,.57,.63*sin(age*PI)))
    for i in 10:
        var t=fmod(clock*.23+i*.379,1.)
        draw_circle(Vector2(720+sin(i*42.+t*3.)*38.,292-138*t),1.+i%3,Color(.7,1.,1.,sin(t*PI)*.68))
    if state.active>=0: light(feet,Vector2(115,33),Color("030916e8"))

func label(s,x,y,size=17,c=PAPER,w=0):
    lab.text(s,x,y,size,c,w)

func btn(id,s,x,y,w,strong=false,on=false):
    lab.button(id,s,x,y,w,41,on,16,strong)

func hud():
    lab.box(Rect2(0,0,1440,74),INK)
    lab.line(Vector2(0,73),Vector2(1440,73),GOLD)
    lab.thumb("core",1,Vector2(54,35),1.1)
    lab.text("星律人偶工坊",95,48,29,PAPER,0,lab.serif)
    label("第  %02d  日"%state.day,343,44,18,GOLD)
    label("通用废料   %d"%state.stock,480,44,18)
    label("人偶   %d / %d"%[state.roster.size(),state.capacity],642,44,18)
    label("应急储备   %d 日"%state.reserve,807,44,18,JADE if state.reserve else Color("ffa497"))
    if page<0:
        if state.active>=0: btn("health","结构诊断   P",44,101,162,false,State.Body.fatal(state.current().health))
        btn("store","物资库  Tab",960,16,137)
        btn("rest","结束今日",1109,16,117)
        btn("city","前往城区   M",1238,16,168,true)
        for i in 8:
            var key="station"+str(i)
            var hot=lab.hover==key or near==i
            var r=bounds(i)
            var p=Vector2(CENTERS[i].x,r.end.y+15)
            var w=64+TITLES[i].length()*18
            var color=JADE if i==0 else GOLD
            lab.buttons[key]=r.grow_individual(6,5,6,38)
            if state.active>=0 and absf(p.x-feet.x)<w*.5+41 and p.y>feet.y-154 and p.y<feet.y+18:
                p.y=r.position.y+16
                if i==0: p.y=r.position.y+21
            lab.box(Rect2(p-Vector2(w*.5,18),Vector2(w,36)),color if hot else INK,color if hot or i==0 else Color("b59562"))
            label("E" if near==i else str(i+1),p.x-w*.5+5,p.y+6,15,INK if hot else color,26)
            lab.diamond(p-Vector2(w*.5-36,0),3,INK if hot else color)
            label(TITLES[i],p.x-w*.5+44,p.y+6,17,INK if hot else PAPER,w-51)
        for i in 3:
            var pos=Vector2(314+(i-1)*77,247)
            if i>=state.capacity: label("未扩建",pos.x-35,pos.y+5,14,DIM,70)
            elif i>=state.roster.size(): label("空位",pos.x-35,pos.y+5,14,DIM,70)
            elif state.roster[i].job>=0: label("出勤",pos.x-35,pos.y+5,15,JADE,70)
        if state.worker(0)>=0 or state.worker(1)>=0 or state.worker(2)>=0:
            lab.box(Rect2(1142,755,96,37),INK,JADE)
            label("%d 具出勤"%state.roster.filter(func(d):return d.job>=0).size(),1142,779,15,JADE,96)
        if state.capacity==4 and (state.roster.size()<4 or state.roster[3].job>=0):
            label("出勤" if state.roster.size()==4 else "空位",443,254,16,JADE,69)
        lab.box(Rect2(0,833,1440,67),INK)
        lab.line(Vector2(0,833),Vector2(1440,833),GOLD)
        var title=state.roster[state.active].name if state.active>=0 else "前往陈列架制造人偶"
        label("出击   "+title,39,874,17,GOLD)
        label("点击设施   /   1 – 8 快捷进入        WASD 移动    Shift 奔跑    E 互动    H 精细装配",343,874,17,DIM)
        label("每日维持   −%d 通用废料"%state.upkeep(),1216,874,17,JADE)
    elif page==7: warehouse()
    else: modal()
    if duration>0. or not state.writable or state.dirty:
        var s="工坊进度未能保存，请检查本地存档" if not state.writable or state.dirty else tip
        var top=627 if page<0 else 775
        lab.box(Rect2(395,top,650,44),INK,GOLD)
        label(s,395,top+29,17,GOLD,650)

func modal():
    lab.box(Rect2(0,0,1440,900),Color("030911a6"))
    lab.panel(228,151,984,596)
    lab.box(Rect2(241,164,310,570),Color("131e2afc"))
    var station=7 if page==8 else page
    lab.text(TITLES[station],241,231,32,GOLD,310,lab.serif)
    var size=SIZES[station]*minf(247./SIZES[station].x,248./SIZES[station].y)
    lab.ui.draw_texture_rect(glow,Rect2(251,257,290,300),false,Color("57727577"))
    if page!=2: art(lab.ui,page,Rect2(Vector2(396,400)-size*.5,size))
    var info=[State.STAGES[state.phase],"已持有 %d / %d 具"%[state.roster.size(),state.capacity],state.roster[state.active].name if state.active>=0 else "暂无出击人偶","永久技术 %d / 3"%state.research.count(true),"累计拆解 %d 件"%state.recycled,"搬运收入 +%d / 日"%state.income(),"部件图鉴 %d / 21"%state.known.size(),"累计制造 %d 件"%state.crafted]
    label(info[station],241,588,21,JADE,310)
    label("通用废料   %d"%state.stock,241,633,17,DIM,310)
    btn("close","返回工坊    Esc",282,666,226)
    var title=["复苏研究","选择出击人偶","试装与替换","永久技术","库存拆解","人偶出勤","工坊记录","部件制造"]
    lab.text(title[station],593,220,26,PAPER,0,lab.serif)
    lab.line(Vector2(594,245),Vector2(1171,245),Color("726249"))
    match page:
        0:
            label("每天消耗 %d 份通用废料，不足时启用应急储备。"%state.upkeep(),592,285,17,DIM)
            for i in 3:
                var y=325+i*91
                label("%02d    "%(i+1)+State.STAGES[i+1],595,y,20,GOLD)
                label("已完成" if i<state.phase else "待研究",1092,y,16,JADE if i<state.phase else DIM)
                var need=["","    ＋    中央医院交接单","    ＋    研究院神经档案"][i]
                if i>0: need+=("  ✓" if state.clues[i-1] else "  未带回")
                label("掌握 %d 项永久技术"%(i+1)+need,595,y+32,16,DIM)
            label("在城区搜查后，从撤离站带回关键档案。",595,614,16,JADE)
            if state.phase<3: btn("advance","推进研究    −5 通用废料",595,656,566,true)
            else: label("复苏条件已备齐，等待后续剧情。",595,685,19,GOLD)
        1:
            for j in mini(3,state.roster.size()):
                if state.roster[j].job>=0: label("出勤",361+(j-1)*74,418,15,JADE,70)
            for i in 4:
                var y=278+i*69
                if i>=state.roster.size():
                    label("未扩建" if i>=state.capacity else "空置槽位",595,y+22,17,DIM)
                    continue
                var d=state.roster[i]
                label(d.name,595,y+24,19,GOLD)
                label("出击" if i==state.active else "待命" if d.job<0 else State.JOBS[d.job],789,y+24,17,JADE)
                if d.job<0 and i!=state.active: btn("pick"+str(i),"设为出击",991,y-5,170)
            if state.active>=0: materials(562)
            else: label("缺少出击人偶时，可免费制造一具粗制人偶。",595,590,17,JADE)
            btn("new","免费制造粗制人偶" if state.active<0 else "制造人偶   −10 通用废料",595,649,277,true)
            if state.capacity<4: btn("expand","扩建槽位   −8 通用废料",885,649,276)
        2,8:
            if page==2 and state.active>=0 and state.current().format==2:
                btn("wardrobe","部件装配" if wardrobe else "素体与装备",985,185,176,false,wardrobe)
                if wardrobe:
                    draw_wardrobe()
                    return
            materials(275)
            for i in 7:
                lab.button("slot"+str(i),lab.SLOTS[i],595+i*82,342,74,40,i==slot,16)
            var id=slot*3+mat
            label(lab.MATERIAL[mat]+" · "+lab.SLOTS[slot],598,449,21,GOLD)
            if not lab.doll.skin.classic:
                lab.illustration(slot,mat if slot<3 else [mat,mat,mat],Vector2(913,435),1.28)
            label("库存  × %d"%state.spare.count(id),1043,449,17,JADE)
            if page==2:
                draw_install(id)
                return
            btn("make","制造    −%d 通用废料"%state.price(),595,479,279,true)
            btn("bench","前往组装台   3",886,479,275)
            label("制造只将新件放入库存。安装请前往组装台。",595,557,16,DIM)
            var need=state.recipe(mat)
            var tool=Loot.item(need[0]).name if need[0]!="" else "缺"+Loot.item(Loot.TOOLS[mat][0]).name+"等工具"
            var raw=Loot.item(need[1]).name+" ×1" if need[1]!="" else "缺"+"或".join(Loot.PART_GROUPS[mat])+"原料"
            label(tool+"（保留） ＋ "+raw,595,605,16,JADE)
            if "" not in need: btn("special","用原料制造",1007,578,154,false,true)
            else: btn("store","物资库",1007,578,154)
            label("独立编辑器 H 仅供试验，不修改出击人偶。",595,688,16,DIM)
        3:
            for i in 3:
                var y=286+i*123
                art(lab.ui,9+i,Rect2(597,y-12,53,100))
                label(State.TECH[i],676,y+19,21,GOLD)
                label(["每日维持消耗减少 1 份","物资搬运每天多获得 1 份","制造部件少用 1 份通用废料"][i],676,y+55,16,DIM)
                if state.research[i]: label("已掌握",996,y+34,18,JADE,166)
                else: btn("tech"+str(i),"使用研究书" if state.stash.has(Loot.BOOKS[i]) else "研究  −6 废料",996,y+4,166)
            label("三项研究共同推进生命维持舱的复苏进度。",595,693,16,JADE)
        4:
            label("累计拆解 3 件后，每件返还 2 份通用废料。",595,284,17,DIM)
            btn("store","回收物资",991,256,170)
            var ids=[]
            for id in 21:
                if state.spare.has(id): ids.append(id)
            if ids.is_empty(): label("暂无闲置部件",595,359,19,GOLD)
            paginate(ids.size(),5)
            for j in 5:
                var i=offset*5+j
                if i>=ids.size(): break
                var id=ids[i]
                var y=318+j*62
                label(lab.MATERIAL[id%3]+" · "+lab.SLOTS[id/3],595,y+27,18,GOLD)
                label("× %d"%state.spare.count(id),833,y+27)
                btn("scrap"+str(id),"拆解   +%d 通用废料"%(1 if state.recycled<2 else 2),958,y,203)
        5:
            for i in 3: btn("job"+str(i),State.JOBS[i],595+i*192,269,181,false,job==i)
            label(["每日 +3 通用废料，机械臂适性额外 +1。","每天带回一件基础部件。","每日减少 2 份生命维持消耗。"][job],595,353,17,JADE)
            for i in state.roster.size():
                var d=state.roster[i]
                var y=382+i*55
                label(d.name,595,y+25,18,GOLD)
                label("出击" if i==state.active else "待命" if d.job<0 else State.JOBS[d.job],785,y+25,17,DIM)
                if i!=state.active:
                    if d.job>=0 or (not d.rough and state.worker(job)<0):
                        btn("send"+str(i),"召回" if d.job>=0 else "派遣",1028,y,132)
            label(state.last_report,595,635,16,DIM)
            label("出击人偶无法派遣。" if state.roster.size()>1 else "在陈列架制造备用人偶。",595,694,16,JADE)
            btn("rest","结束今日并结算",940,665,220,true)
        6:
            for i in 3: btn("tab"+str(i),["工坊日志","部件图鉴","遗失记录"][i],595+i*192,270,181,false,tab==i)
            if tab==1:
                for i in 7:
                    label(lab.SLOTS[i],598,361+i*47,17,GOLD)
                    for j in 3:
                        var ok=state.known.has(i*3+j)
                        label(lab.MATERIAL[j] if ok else "未收录",705+j*155,361+i*47,17,lab.COLORS[j] if ok else DIM)
            else:
                var entries=state.archive if tab==0 else state.losses
                paginate(entries.size(),6)
                if entries.is_empty(): label("暂无遗失记录",595,377,18,DIM)
                for j in 6:
                    var i=offset*6+j
                    if i>=entries.size(): break
                    var e=entries[i]
                    label(e if tab==0 else "第 %02d 日    %s    "%[e.day,e.name]+e.get("cause","遗失"),595,355+j*47,16,DIM)
                if tab==2 and state.active>=0:
                    btn("lost",("确认遗失  " if confirm else "模拟遗失  ")+state.roster[state.active].name,595,657,256,false,confirm)

func weapon_label(r):
    var name=Forms.item(Forms.WEAPONS[r.weapon]).name if r.weapon and r.get("plain",false) else lab.WEAPONS[r.weapon]
    return ["空手","单手","双手"][Forms.hands(r.weapon)]+("  ·  "+name if r.weapon else "")

func draw_wardrobe():
    var r=state.current()
    configure(model,r,Vector2(395,412),.48)
    btn("flip","转身",337,517,118)
    var plain=r.get("plain",false)
    var armor=Forms.read_armor(r)
    label("武器",595,285,20,GOLD)
    label("防具",595,486,20,GOLD)
    btn("ornate","礼装",1044,454,116,false,not plain)
    for i in 3:
        var x=595+i*192
        var id=Forms.WEAPONS[i]
        gear_card("equip"+str(i),x,302,id,r.weapon==i,"空手" if not i else Forms.item(id).name if plain else lab.WEAPONS[i],"卸下武器" if not i else "单手" if i==1 else "双手")
        id="" if not i else Forms.PREFIX[i-1]+"_armor"
        gear_card("suit"+str(i),x,506,id,plain and armor==i,Forms.SETS[i],"卸下防具" if not i else "整套")
    var tip_text="武器与防具分别保存。切换防具时整套替换，不改变部件耐久。"
    if r.weapon and not model.has_weapon():
        tip_text="当前武器已收起。"+("双手武器需要两条可用手臂。" if model.two_handed() else "单手武器需要右臂可用。")
    label(tip_text,595,686,16,JADE)

func gear_card(key,x,y,id,on,title,detail):
    lab.button(key,"",x,y,181,128,on)
    if id=="":
        label(title,x,y+57,19,GOLD if on else PAPER,181)
        label(detail,x,y+85,15,DIM,181)
        return
    var data=Forms.item(id)
    var w=int(data.grid[0])
    var h=int(data.grid[1])
    var size=Vector2(w,h)*22
    var pos=Vector2(x+54,y+64)-size*.5
    for row in h:
        for col in w:
            if data.has("mask") and data.mask[row][col]==".": continue
            lab.box(Rect2(pos+Vector2(col,row)*22,Vector2.ONE*22).grow(-1),Color("354357"),Color("556477"))
    Pack.icon(lab,id,Rect2(pos,size))
    label(title,x+108,y+45,17,GOLD if on else PAPER)
    label(detail,x+108,y+69,15,JADE)
    label("%d × %d"%[w,h],x+108,y+94,14,DIM)

func draw_install(id):
    if state.active<0:
        label("请先在陈列架选择人偶",595,505,17,DIM)
        return
    var r=state.current().duplicate(true)
    var idx=State.Body.SLOTS.find(slot)
    var cond=State.Body.fresh() if used<0 else state.returned[used].health
    var name="新品" if used<0 else "旧件 #%d"%(used+1)
    var n=state.returned.filter(func(it): return it.id==id).size()
    if used<0:
        r.parts[slot]=mat if slot<3 else [mat,mat,mat]
    else: r.parts[slot]=state.returned[used].parts
    if idx>=0: r.health[idx]=cond
    r.format=2
    configure(model,r,Vector2(395,414),.46)
    btn("flip","转身",337,517,118)
    if n: btn("cycle",name+"   ·   切换旧件 (%d)"%n,595,479,273)
    else: label("新品   ·   暂无同类旧件",595,506,16,DIM,273)
    if used>=0 or state.spare.has(id): btn("install","确认装配",884,479,277,true)
    else: label("仅预览  ·  无新品库存",884,506,16,DIM,277)
    if idx>=0:
        var old=state.current().health[idx]
        var desc="已脱落" if old.gone else "%d / %d"%[old.hp,old.cap]
        label("部位耐久    "+desc+"    →    %d / %d    ·    "%[cond.hp,cond.cap]+State.Body.status(cond),595,564,17,JADE)
    else: label("核心防护与躯干共用耐久。",595,564,17,JADE)
    var tip_text="拆下的部件按原状态返库。可在大厅按 P 维修。"
    if slot==3 and mat==1 and cond.hp>0: tip_text="机械右上臂可用时，近战冲击强度 +1。旧件按原状态返库。"
    label(tip_text,595,609,16,DIM)
    btn("weapon","切换武器   ·   "+weapon_label(r),595,651,280)
    btn("detail","独立试装   H",888,651,273)

func paginate(n,count):
    var pages=maxi(1,ceili(float(n)/count))
    offset=mini(pages-1,offset)
    if offset>0: btn("prev","上一页",892,657,96)
    label("%d / %d"%[offset+1,pages],989,685,15,DIM,75)
    if offset+1<pages: btn("next","下一页",1065,657,96)

func materials(y):
    for i in 3: btn("mat"+str(i),lab.MATERIAL[i],595+i*192,y,182,false,mat==i)

func warehouse():
    lab.box(Rect2(0,0,1440,900),Color("030911ae"))
    lab.panel(179,132,1082,623)
    lab.text("物资库",232,198,32,GOLD,0,lab.serif)
    var ids=state.stash.keys()
    for i in 2:
        if state.clues[i]: ids.append(Loot.CLUES[i])
    if not receipt.is_empty():
        ids=ids.filter(func(id):return receipt.has(id))+ids.filter(func(id):return not receipt.has(id))
    var total=ids.size()
    var pages=maxi(1,ceili(total/24.0))
    offset=clampi(offset,0,pages-1)
    var first=offset*24
    if not ids.is_empty() and not ids.has(selected): selected=ids[first]
    label("本次带回的物资已入库，青色标出新增数量。" if receipt.size() else "已收存 %d 种物资   ·   工具在制造时不会消耗"%total,380,195,17,JADE)
    btn("close","返回工坊    Esc",1022,161,185)
    lab.line(Vector2(226,228),Vector2(1212,228),Color("766146"))
    if ids.is_empty():
        art(lab.ui,16,Rect2(371,336,200,170))
        label("还没有带回物资",230,553,19,GOLD,480)
        label("前往商业中心搜查，再从绿色撤离站返回。",218,607,16,DIM,511)
    for j in mini(total-first,24):
        var id=ids[first+j]
        var rect=Rect2(225+(j%6)*91,263+(j/6)*90,84,83)
        var token="goods/"+id
        lab.buttons[token]=rect
        var hot=selected==id
        lab.box(rect,Color("3c4144") if hot or lab.hover==token else Color("202e3f"),GOLD if hot else Color("445267"),2 if hot else 1)
        Pack.icon(lab,id,rect.grow(-6))
        var p=rect.position
        if receipt.has(id):
            lab.box(Rect2(p,Vector2(31,21)),INK)
            label("+%d"%receipt[id],p.x,p.y+16,14,JADE,31)
        if state.stash.get(id,1)>1:
            lab.box(Rect2(rect.end-Vector2(34,22),Vector2(34,22)),INK)
            label(str(state.stash[id]),rect.end.x-34,rect.end.y-5,14,PAPER,34)
    if offset>0: btn("prev","上一页",226,656,108)
    if offset+1<pages: btn("next","下一页",657,656,108)
    label("第 %d / %d 页"%[offset+1,pages],410,684,16,DIM,153)
    lab.line(Vector2(805,264),Vector2(805,701),Color("425061"))
    if selected=="":
        label("从失落城区带回物资后",825,347,20,GOLD,399)
        label("可回收通用废料，或送往组装台。",825,391,17,DIM,399)
    else:
        var d=Loot.item(selected)
        lab.ui.draw_texture_rect(glow,Rect2(878,245,282,174),false,Color("47747962"))
        Pack.icon(lab,selected,Rect2(946,260,144,137).grow(-17 if d.grid==[1,1] else 0))
        lab.text(d.name,823,443,26,Pack.hue(selected),395,lab.serif)
        label("%s    /    %d × %d 格    /    库存 %d"%[d.group,d.grid[0],d.grid[1],state.stash.get(selected,1)],819,485,16,DIM,400)
        label(Loot.purpose(selected),817,533,16,PAPER,410)
        if d.value:
            btn("salvage",("确认回收" if confirm else "回收一件")+"    +%d 通用废料"%d.value,852,586,333,false,confirm)
        else: label("已登记  ·  永久保留",817,612,17,JADE,410)
    if selected in Loot.BOOKS: btn("station3","前往研究台",852,650,333,true)
    elif selected in Loot.CLUES: btn("station0","前往生命维持舱",852,650,333,true)
    else: btn("assembly","前往制造台",852,650,333,true)
