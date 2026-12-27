extends Node2D
## A single world transform is shared by street, interior and the workshop doll.
const Model=preload("res://district.gd")
const ART=[preload("res://art/world/roof.png"),preload("res://art/world/lots.png"),preload("res://art/world/utility.png"),preload("res://art/world/canopy.png"),preload("res://art/world/decor.png"),preload("res://art/world/architecture.png")]
const RECTS=[
    [[29,21,568,566],[663,7,560,575],[24,633,583,601],[657,635,568,588]],
    [[45,22,356,376],[457,39,346,356],[858,38,354,354],[38,432,369,370],[444,439,372,357],[844,439,383,364],[34,845,377,371],[437,827,374,388],[854,879,370,336]],
    [[75,17,275,410],[495,31,282,360],[915,5,336,417],[20,467,353,340],[443,430,380,393],[897,482,358,338],[23,880,377,310],[471,861,345,342],[874,889,390,313]],
    [[6,5,411,396],[428,6,395,395],[832,3,417,399],[6,429,397,391],[434,428,385,375],[853,422,373,379],[13,828,362,414],[398,877,425,314],[840,848,413,366]],
    [[99,14,211,402],[433,62,364,333],[830,36,389,368],[22,465,382,319],[437,459,349,324],[800,474,444,319],[12,868,413,341],[448,850,328,336],[815,816,423,363]],
    [[35,34,352,361],[452,35,350,360],[865,35,348,360],[161,433,102,390],[428,439,396,383],[860,443,359,366],[20,945,384,235],[432,974,389,124],[987,837,113,396]]
]
const GOLD=Color("edd19a")
const IVORY=Color("fff4d9")
const JADE=Color("87efda")
const INK=Color("0c151df2")
const FLOOR=preload("res://art/world/floors.png")
const MAP_SCALE=.082
const MAP_CORNER=Vector2(39,100)
var district=Model.new()
var feet=Model.START
var overview=false
var pin=null
var clock=0.
var scenery=Node2D.new()
var rear=Node2D.new()
var front=Node2D.new()
var ground=Sprite2D.new()
var lens=.54
var street_zoom=.54
var veil=0.
var light=GradientTexture2D.new()
var focus=Vector2.ZERO
var visible_set=[]
var toast=""
var toast_time=0.
var found=0
var housing=false
var pack=preload("res://raid/pack_view.gd").new()
var guard=preload("res://raid/guardian.gd").new()
var live=false

func _ready():
    add_child(guard)
    var stops=Gradient.new()
    stops.offsets=PackedFloat32Array([0.,.25,.6,1.])
    stops.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.84),Color(1,1,1,.27),Color(1,1,1,0.)])
    light.gradient=stops
    light.fill=GradientTexture2D.FILL_RADIAL
    light.fill_from=Vector2(.5,.5)
    light.fill_to=Vector2(1.,.5)
    light.width=256
    light.height=256
    ground.texture=preload("res://art/world/paving.png")
    ground.centered=false
    ground.position=Vector2(-200,-200)
    ground.scale=(Model.SIZE+Vector2(400,400))/ground.texture.get_size()
    ground.material=ShaderMaterial.new()
    ground.material.shader=preload("res://art/world/paving.gdshader")
    ground.z_index=-99
    add_child(ground)
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    var matte=ShaderMaterial.new()
    matte.shader=preload("res://origins.gdshader")
    for layer in [scenery,rear,front]:
        add_child(layer)
    scenery.z_index=-95
    rear.z_index=-60
    front.z_index=65
    rear.material=matte
    front.material=matte
    scenery.draw.connect(draw_base)
    rear.draw.connect(draw_items.bind(rear,false))
    front.draw.connect(draw_items.bind(front,true))

func begin(value):
    guard.reset()
    pack.reset()
    district.generate(value)
    feet=Model.START
    overview=false
    pin=null
    found=0
    toast_time=0.
    lens=street_zoom
    veil=0.
    focus=feet-Vector2(0,170./street_zoom)
    update_view(Vector2.ZERO,0.)

func announce(s):
    toast=s
    toast_time=3.3

func use():
    var near=district.nearby(feet)
    if district.indoor:
        var room=near.room
        if room.in_reach(feet):
            if guard.guarding():
                announce("守卫仍在运转  ·  靠近后按 J 攻击或 U 重击")
                return false
            if not room.scanned:
                room.scanned=true
                found+=1
                room.loot=pack.Grid.new()
                pack.Loot.fill(room.loot,near,district.round_seed)
            toast_time=0.
            pack.open(room.loot,near.name+"   ·   "+room.label)
        else: announce("靠近金色标记搜查")
    elif near!=null:
        if near.kind==2: return true
        if not near.has("door"): announce(near.note)
        else: announce("对准门槛向上走入")
    return false

func update_view(travel,dt):
    clock+=dt
    toast_time-=dt
    var event=district.door_event
    if not overview: feet=district.slide(feet,travel)
    housing=district.indoor
    if event!=district.door_event:
        guard.watch(district.active if live else null)
        toast_time=0.
        veil=.15
    veil=maxf(0.,veil-dt)
    var goal=street_zoom
    var look=feet-Vector2(0,170./street_zoom)
    if housing:
        var r=district.active.bounds
        goal=.79 if district.active.kind==0 else 1.12
        look=r.get_center()-Vector2(0,21)+(feet-r.get_center())*.16
    else:
        var edge=Vector2(720,450)/street_zoom-Vector2(178,165)
        look=look.clamp(edge,Model.SIZE-edge)
    if not overview:
        var f=1.-exp(-dt*10.)
        focus=focus.lerp(look,f)
        lens=lerpf(lens,goal,f)
    var zoom=MAP_SCALE if overview else lens
    scale=Vector2.ONE*zoom
    position=MAP_CORNER if overview else Vector2(720,465)-focus*zoom
    ground.visible=not housing
    visible_set.clear()
    var window=Rect2(-position/zoom,Vector2(1440,900)/zoom)
    # Only one information domain participates in each draw pass.
    window=window.grow(96)
    var items=district.active.room.fittings if housing else district.objects
    for o in items:
        if overview or window.intersects(dest(o)): visible_set.append(o)
    for layer in [scenery,rear,front]: layer.queue_redraw()

func screen(p):
    return position+p*scale.x

static func source(sheet,idx):
    var b=RECTS[sheet][idx]
    return Rect2(b[0],b[1],b[2],b[3])

static func dest(o):
    # Whole roof sprites sit on the same south threshold as the cutaway room.
    if o.r==Vector2.ZERO:
        var height=862. if o.sheet==0 else 504.
        return Rect2(o.p-Vector2(o.w*.5,height),Vector2(o.w,height))
    var src=source(o.sheet,o.idx)
    var size=Vector2(o.w,o.w*src.size.y/src.size.x)
    if o.sheet==5: size.y=48.
    return Rect2(o.p-size*.5,size)

func fade_spot(layer,p,r,c):
    layer.draw_texture_rect(light,Rect2(p-r,2.*r),false,Color(c,minf(.87,c.a*6.8)))

func wall(id,rect):
    scenery.draw_texture_rect_region(ART[5],rect,source(5,id))

func rim(box):
    # The cap overhangs a beveled inner face. Keep the cut edges parallel.
    scenery.draw_rect(Rect2(box.position+Vector2(3,7),box.size),Color("110f10"))
    scenery.draw_rect(box,Color("211a17"))
    scenery.draw_rect(box.grow(-2),Color("967951"))
    scenery.draw_rect(box.grow(-4),Color("33454a"))
    scenery.draw_rect(box.grow(-7),Color("172a30"))
    scenery.draw_rect(box.grow(-10),Color("425253"))
    scenery.draw_line(box.position+Vector2(2,2),box.position+Vector2(box.size.x-2,2),Color("dfbe82"),1.6)

func post(p):
    rim(Rect2(p-Vector2(19,19),Vector2(38,38)))
    scenery.draw_circle(p,8,Color("19181b"))
    scenery.draw_circle(p,5,Color("bc9156"))
    scenery.draw_circle(p-Vector2(1,1),3,Color("ffdf98"))

func draw_room(site):
    var r=site.bounds
    var room=site.room
    var top=r.position
    var end=r.end
    var mid=r.get_center()
    var door=site.door
    scenery.draw_rect(r.grow(2600),Color("0b1119"))
    fade_spot(scenery,mid,r.size*.94,Color("35506312"))
    scenery.draw_rect(r.grow(17),Color("241f1f"))
    var tile=Vector2(room.floor_id%2,room.floor_id/2)
    var patch=Rect2(tile*627+Vector2(6,6),Vector2(615,615))
    if room.floor_id==1:
        # Flip adjoining parquet panels so the grain meets on the seam.
        for i in 2:
            for j in 2:
                var size=r.size*.5
                var dst=Rect2(top+size*Vector2(i,j),size*Vector2(1-i*2,1-j*2))
                scenery.draw_texture_rect_region(FLOOR,dst,patch,Color("afa59d"))
    else:
        scenery.draw_texture_rect_region(FLOOR,r,patch,Color("c6bfbb"))
    if site.style==1:
        scenery.draw_set_transform(door-Vector2(0,287),PI/2.)
        wall(7,Rect2(-253,-85,506,170))
        scenery.draw_set_transform(Vector2.ZERO)
    scenery.draw_rect(r.grow(-17),Color("382e2aae"),false,9)
    scenery.draw_rect(r.grow(-24),Color("c9b67c"),false,2)
    for i in 18:
        scenery.draw_rect(r.grow(-i*3.),Color(.02,.035,.047,.12*(1.-i/18.)),false,4.)
    var count=9 if site.kind==0 else 7
    var pitch=r.size.x/count
    for j in count:
        var idx=1 if j%2 else 0
        if j==count/2: idx=5 if site.style==2 else 2
        var q=top+Vector2(j*pitch,0)
        wall(idx,Rect2(q-Vector2(0,61),Vector2(pitch+1,65)))
        if idx==1: fade_spot(scenery,q+Vector2(pitch*.5,39),Vector2(99,166),Color("ffbc4d0c"))
    rim(Rect2(top-Vector2(12,78),Vector2(r.size.x+24,26)))
    wall(7,Rect2(door-Vector2(72,43),Vector2(144,57)))
    for i in 3:
        var stair=Rect2(door+Vector2(-61-i*4,13+i*10),Vector2(122+i*8,10))
        scenery.draw_rect(stair,Color("645543"))
        scenery.draw_line(stair.position,stair.position+Vector2(stair.size.x,0),Color("c9b98c"),2)
    for side in [-1,1]:
        var x=mid.x+side*r.size.x*.5
        rim(Rect2(x-14,top.y-64,28,r.size.y+64))
        var l=top.x if side<0 else door.x+Model.OPENING
        var h=door.x-Model.OPENING if side<0 else end.x
        rim(Rect2(l,end.y-13,h-l,26))
        for j in 5:
            post(Vector2(x,lerpf(top.y-64,end.y,j*.25)))
        post(Vector2((l+h)*.5,end.y))
        var lamp=door+Vector2(72*side,0)
        post(lamp)
        fade_spot(scenery,lamp,Vector2(112,115),Color("ffb04a12"))
        scenery.draw_circle(lamp,7,Color("ffebb6"))

func draw_base():
    if housing:
        draw_room(district.active)
    for o in visible_set:
        var d=dest(o)
        var p=d.get_center()
        var tree=o.sheet==3 and o.idx<4
        var offset=46. if o.sheet==0 else 29. if o.sheet==1 or tree else 9. if housing else 17.
        var delta=Vector2(.71,1)*offset
        if not overview:
            fade_spot(scenery,p+delta*.55,d.size*.74,Color("07111b21"))
        if o.flip: d.size.x=-d.size.x
        for k in [.35,.73,1.]:
            scenery.draw_texture_rect_region(ART[o.sheet],Rect2(d.position+delta*k,d.size),source(o.sheet,o.idx),Color(.016,.036,.06,.25))
        if o.sheet==4 and o.idx in [3,5,8]:
            fade_spot(scenery,o.p-Vector2(0,14),Vector2(144,125),Color("ffb3560b"))
        if o.sheet==4 and o.idx==2: fade_spot(scenery,o.p,Vector2(139,123),Color("55eee913"))
    if not housing and not overview:
        for site in district.buildings:
            fade_spot(scenery,site.door+Vector2(0,10),Vector2(152,91),Color("ffc96011"))

func draw_items(layer,in_front):
    for o in visible_set:
        var d=dest(o)
        var tree=o.sheet==3 and o.idx<4
        var above=not overview and o.r!=Vector2.ZERO and (tree or o.p.y>feet.y)
        if above!=in_front: continue
        var tint=Color.WHITE
        if above:
            var distance=(feet-Vector2(0,41)-o.p).length()
            tint.a=lerpf(.32,1.,smoothstep(o.w*.38,o.w*.63+28.,distance))
        if o.flip: d.size.x=-d.size.x
        layer.draw_texture_rect_region(ART[o.sheet],d,source(o.sheet,o.idx),tint)

func nameplate(lab,p,title,color):
    var w=title.length()*17+30
    lab.box(Rect2(p-Vector2(w*.5,16),Vector2(w,32)),INK,Color(color,.63))
    lab.text(title,p.x-w*.5,p.y+6,16,color,w)
    lab.diamond(p+Vector2(0,16),3,color)

func target_icon(lab,p,c):
    lab.ui.draw_arc(p,13+2*sin(clock*3.5),0,TAU,40,Color(c,.76),1.5,true)
    lab.diamond(p,10,INK)
    lab.diamond(p,6,c)

func nav(lab):
    var at=Vector2(1193,94)
    var k=.0145
    var extent=Model.SIZE*k
    lab.box(Rect2(at,extent).grow(8),INK,Color(GOLD,.5))
    for i in 6:
        var x=at.x+(264+2112*i)*k
        lab.line(Vector2(x,at.y),Vector2(x,at.y+extent.y),Color("42515a"))
    for j in 5:
        var y=at.y+(1487+1606*j)*k
        lab.line(Vector2(at.x,y),Vector2(at.x+extent.x,y),Color("42515a"))
    for site in district.places:
        var pt=at+site.p*k
        lab.diamond(pt,2.5 if site.kind==1 else 5,site.color if site.kind!=1 else Color("8d806c"))
    if pin!=null: lab.ui.draw_arc(at+pin.p*k,8,0,TAU,24,GOLD,1.8,true)
    lab.ui.draw_circle(at+feet*k,6,INK)
    lab.ui.draw_circle(at+feet*k,4,Color.WHITE)
    lab.ui.draw_arc(at+feet*k,8.,0,TAU,24,JADE,1,true)
    if pin!=null:
        var off=pin.p-feet
        if off.length()>420:
            var q=screen(feet)+off.normalized()*107.
            var t=off.normalized()
            lab.ui.draw_colored_polygon(PackedVector2Array([q+t*10,q-t*7+t.orthogonal()*7,q-t*7-t.orthogonal()*7]),GOLD)
        nameplate(lab,Vector2(1289,254),pin.name+"  "+str(roundi(off.length()/100.))+" m",GOLD)

func atlas(lab):
    var area=Rect2(MAP_CORNER,Model.SIZE*MAP_SCALE)
    for r in [Rect2(0,0,1440,area.position.y),Rect2(0,area.end.y,1440,900-area.end.y),Rect2(0,0,area.position.x,900),Rect2(area.end.x,0,1440-area.end.x,900)]:
        lab.box(r,Color("0d1520"))
    lab.box(area,Color.TRANSPARENT,GOLD,2)
    for i in district.places.size():
        var site=district.places[i]
        var p=screen(site.p)
        var main=site.kind==0
        var c=site.color if site.kind!=1 else IVORY
        var w=site.name.length()*16+19
        var q=(p+Vector2(0,33 if not site.has("door") else 15)).clamp(area.position+Vector2(w*.5,15),area.end-Vector2(w*.5,15))
        var r=Rect2(q-Vector2(w*.5,13),Vector2(w,26))
        var id="loc"+str(i)
        lab.buttons[id]=r.grow_individual(0,47,0,0)
        var selected=pin==site or lab.hover==id
        lab.box(r,GOLD if selected else INK,c if main or site.kind==2 else Color.TRANSPARENT)
        lab.text(site.name,r.position.x,q.y+5,15,INK if selected else c,w)
    var marker=screen(feet)
    for site in district.places:
        if (screen(site.p)+Vector2(0,15)).distance_to(marker)<44.:
            lab.line(marker,marker+Vector2(0,25),JADE,1.)
            marker.y+=25.
            break
    target_icon(lab,marker,JADE)
    lab.text("失落城区",42,58,34,IVORY,0,lab.serif)
    lab.text("全域图    /    布局  %06d"%district.round_seed,238,54,18,GOLD)
    lab.text("选择地名追踪方向，重复选择取消",710,54,16,lab.MUTED,404)
    lab.button("overview","收起地图   M",1150,25,244,46,false,18,true)
    lab.panel(1147,100,253,706)
    lab.text("固定地标",1170,146,22,GOLD,0,lab.serif)
    for i in 8:
        var site=district.places[i]
        var y=169+i*50+(65 if i>=5 else 0)
        if i==5: lab.text("撤离站",1170,y-25,22,JADE,0,lab.serif)
        lab.button("pin"+str(i),site.name,1166,y,215,39,site==pin,16)
        lab.diamond(Vector2(1185,y+20),4,site.color)
    lab.line(Vector2(1168,655),Vector2(1380,655))
    lab.text("街区建筑   × 20",1170,692,17,IVORY)
    lab.text("下一次出发时重新组合",1170,724,15,lab.MUTED)
    lab.text("本次搜查   %02d / 24"%found,1170,766,16,GOLD)
    lab.text("◆  当前位置       金框  固定地标       白字  随机建筑       绿框  撤离站",41,857,17,IVORY)
    if not live: lab.button("reroll","重新出发   R",1149,828,249,47,false,17)

func hud(lab):
    if pack.showing:
        pack.draw(lab)
        return
    if overview:
        atlas(lab)
        return
    if veil>0.:
        lab.box(Rect2(0,0,1440,900),Color(.03,.05,.085,.55*veil/.15))
    var s=district.nearby(feet)
    var title="失落城区"
    var line2="街区    /    %06d"%district.round_seed
    var hint=""
    if housing:
        title=s.name
        line2="室内    /    "+s.room.label
        var q=screen(s.room.target.p-Vector2(0,39))
        if guard.guarding():
            hint="守卫看管中  ·  靠近按 J / U 攻击，红圈蓄满前按 K 闪避或 L 格挡"
        elif not s.room.scanned:
            target_icon(lab,q,GOLD)
            if s.room.in_reach(feet): hint="E    搜查"
        else:
            var left=s.room.loot.items.size()
            line2=s.room.label+("    ·    剩 %d 组"%left if left else "    ·    已取空")
            if left: target_icon(lab,q,JADE)
            if s.room.in_reach(feet): hint="E    再次查看"
        var exit_pos=screen(s.door+Vector2(0,27))
        if exit_pos.y<814: nameplate(lab,exit_pos,"↓  返回街道",JADE)
    else:
        nav(lab)
        for site in district.places:
            var pos=screen(site.get("door",site.p))
            if not Rect2(0,50,1440,750).has_point(pos) or (pos.x>1140 and pos.y<260): continue
            if site.has("door"):
                var dx=Model.OPENING*scale.x
                lab.line(pos+Vector2(-dx,1),pos+Vector2(dx,1),Color(GOLD,.79),2)
                if feet.distance_to(site.door)>159.:
                    nameplate(lab,pos+Vector2(0,26),site.name,site.color)
            else: nameplate(lab,pos+Vector2(0,43),site.name,site.color)
        if s!=null:
            if s.kind==2: hint="E    "+s.name+"  ·  撤离"
            elif s.has("door"):
                hint="↑    走入"+s.name
                if live and s.style in [1,2,3] and (s.room==null or not s.room.defeated): hint+="    ·    有守卫"
            else: hint="E    查看"+s.name
    lab.box(Rect2(32,25,241 if housing else 281,82),INK,Color(GOLD,.5))
    lab.diamond(Vector2(55,52),7,GOLD)
    lab.text(title,75,61,26,IVORY,0,lab.serif)
    lab.text(line2,77,90,15,GOLD)
    if live:
        guard.hud(lab,self)
        lab.buttons["health"]=Rect2(32,120,239,282)
    lab.button("pack","背包   %d / 24    Tab"%pack.bag.used(),876,24,204,44,false,16)
    if not housing: lab.button("overview","全域图   M",1093,24,132,44,false,16)
    lab.button("field","暂停   Esc",1237,24,164,44,false,16)
    if toast_time>0.: hint=toast
    if live and guard.failed_save: hint="战损未保存，请按 P 重试"
    if hint!="": nameplate(lab,Vector2(720,781),hint,GOLD)
    lab.box(Rect2(0,834,1440,66),INK)
    lab.line(Vector2(0,834),Vector2(1440,834),Color(GOLD,.46))
    lab.text("WASD  移动     Shift  奔跑     J  攻击     K  闪避     E  "+("搜查      沿门口向下走出" if housing else "交互      对准门口向上走入"),45,875,17,IVORY)
    if not housing: lab.text("滚轮  缩放",1027,875,16,lab.MUTED)
    lab.text("已搜查   %02d / 24"%found,1190,875,17,GOLD,200)
