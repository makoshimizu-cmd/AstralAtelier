extends RefCounted
## Uses the atelier's existing canvas, fonts, ornaments and button registry.
const Loot=preload("res://raid/loot.gd")
const Grid=preload("res://raid/inventory.gd")
const LEFT=Vector2(257,307)
const RIGHT=Vector2(799,307)
const CELL=64
const GOLD=Color("e9c682")
const DIM=Color("a5b6c9")
const MINT=Color("8de9d9")
const INK=Color("101c29")
var bag=Grid.new()
var source=null
var showing=false
var dragging=null
var pointer=Vector2.ZERO
var status=""
var title=""
var quitting=false

func reset():
    bag.clear()
    close()

func close():
    source=null
    dragging=null
    showing=false
    quitting=false
    status=""

func open(box=null,name=""):
    close()
    source=box
    title=name
    showing=true

func cell_at(p,origin):
    return Vector2i(((p-origin)/CELL).floor())

func under(p):
    for model in [bag,source]:
        if model==null: continue
        var pos=cell_at(p,LEFT if model==bag else RIGHT)
        var i=model.index_at(pos)
        if i>=0: return [model,i]
    return []

func rotate_item():
    if dragging!=null:
        var id=dragging.model.items[dragging.index].id
        var height=dragging.model.mask_of(id,dragging.rot).size()
        dragging.anchor=Vector2i(height-1-dragging.anchor.y,dragging.anchor.x)
        dragging.rot=(dragging.rot+1)%4
        return
    var hit=under(pointer)
    if hit.is_empty(): return
    var it=hit[0].items[hit[1]]
    if not hit[0].move(hit[1],it.x,it.y,(it.rot+1)%4):
        status="旋转空间不足，可拖至空位再按 R"

func act(lab,id):
    dragging=null
    match id:
        "back":
            close()
        "abandon":
            close()
            lab.toggle_field()
        "take":
            if source==null: return
            var n=bag.take_all(source)
            status="已收取 %d 件"%n+("，剩余物资留在原处" if not source.items.is_empty() else "")
        "sort":
            status="已整理背包" if bag.auto_sort() else "原布局更紧凑，已保留"

func drop_at(p):
    var d=dragging
    dragging=null
    var model=d.model
    var it=model.items[d.index]
    if p.distance_to(d.start)<6 and d.rot==it.rot:
        if source!=null:
            var dest=source if model==bag else bag
            var n=model.transfer(d.index,dest)
            status=("放回" if model==bag else "装入")+"  "+Loot.item(it.id).name+" × %d"%n if n else "空间不足，物品留在原位"
        return
    for target in [bag,source]:
        if target==null: continue
        var origin=LEFT if target==bag else RIGHT
        if not Rect2(origin,Vector2(target.cols,target.rows)*CELL).has_point(p): continue
        var pos=cell_at(p,origin)-d.anchor
        var size=target.size_of({"id":it.id,"rot":d.rot})
        pos=pos.clamp(Vector2i.ZERO,Vector2i(target.cols,target.rows)-size)
        if target==model:
            if model.move(d.index,pos.x,pos.y,d.rot): return
        elif target.place(it.id,pos.x,pos.y,d.rot,it.count):
            model.remove_at(d.index)
            return
        status="此处放不下，已保留原位"
        return

func handle(lab,e):
    if e is InputEventKey and e.pressed and not e.echo:
        match e.keycode:
            KEY_ESCAPE,KEY_TAB: act(lab,"back")
            KEY_E:
                if not quitting: act(lab,"take")
            KEY_R:
                if not quitting: rotate_item()
            KEY_F:
                if not quitting: act(lab,"sort")
    if e is InputEventMouse:
        pointer=e.position
        lab.hover=lab.at(pointer)
    if e is InputEventMouseButton:
        if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
            if dragging!=null: dragging=null
            else: act(lab,"back")
        elif e.button_index==MOUSE_BUTTON_LEFT:
            if e.pressed:
                var hit=under(pointer)
                if lab.hover!="": act(lab,lab.hover)
                elif not quitting and not hit.is_empty():
                    var it=hit[0].items[hit[1]]
                    var cell=cell_at(pointer,LEFT if hit[0]==bag else RIGHT)
                    dragging={"model":hit[0],"index":hit[1],"rot":it.rot,"start":pointer,"anchor":cell-Vector2i(it.x,it.y)}
                    status=""
            elif dragging!=null: drop_at(pointer)
    if not showing:
        lab.buttons.clear()
        lab.hover=""
    lab.ui.queue_redraw()

static func icon(lab,id,rect,rot=0,tint=Color.WHITE):
    var d=Loot.item(id)
    var size=d.icon.get_size()
    var ext=Vector2(size.y,size.x) if rot%2 else size
    size*=minf(rect.size.x/ext.x,rect.size.y/ext.y)
    lab.ui.draw_set_transform(rect.get_center(),rot*PI*.5)
    lab.ui.draw_texture_rect(d.icon,Rect2(-size*.5,size),false,tint)
    lab.ui.draw_set_transform(Vector2.ZERO)

static func hue(id):
    if id in Loot.CLUES or id in Loot.BOOKS: return MINT
    if id in Loot.RARE: return Color("ddb0ff")
    if Loot.item(id).type=="common": return Color("849bad")
    return GOLD

func draw_grid(lab,model,pos):
    lab.box(Rect2(pos-Vector2(5,5),Vector2(model.cols,model.rows)*CELL+Vector2(10,10)),INK,Color("746146"))
    for y in model.rows:
        for x in model.cols:
            var r=Rect2(pos+Vector2(x,y)*CELL,Vector2.ONE*CELL)
            lab.box(r.grow(-2),Color("192634"),Color("344455"))
            lab.diamond(r.get_center(),2,Color("384554"))
    var hovered=model.index_at(cell_at(pointer,pos))
    for index in model.items.size():
        var it=model.items[index]
        var size=Vector2(model.size_of(it))*CELL
        var r=Rect2(pos+Vector2(it.x,it.y)*CELL,size).grow(-2)
        var color=hue(it.id)
        var hot=hovered==index
        var areas=[r]
        if Loot.item(it.id).has("mask"):
            areas.clear()
            var mask=model.mask_of(it.id,it.rot)
            for y in mask.size():
                for x in mask[y].length():
                    if mask[y][x]=="#":
                        areas.append(Rect2(pos+Vector2(it.x+x,it.y+y)*CELL,Vector2.ONE*CELL).grow(-2))
        for area in areas:
            lab.box(area,Color("3b4b57") if hot else Color("23303e"),color if hot else Color(color,.52),2 if hot else 1)
        lab.line(areas[0].position+Vector2(6,1),areas[0].position+Vector2(22,1),color,2)
        icon(lab,it.id,r,it.rot)
        if it.count>1:
            lab.box(Rect2(r.end-Vector2(24,21),Vector2(24,21)),INK)
            lab.text(str(it.count),r.end.x-24,r.end.y-5,15,MINT,24)

func draw(lab):
    lab.buttons.clear()
    lab.box(Rect2(0,0,1440,900),Color("030912bb"))
    if quitting:
        lab.panel(453,326,534,248)
        lab.text("探索暂停",453,392,29,GOLD,534,lab.serif)
        lab.text("放弃或关闭游戏将丢失背包，保留战损并结算一天。",453,443,17,DIM,534)
        lab.button("back","继续探索    Esc",498,487,214,46,false,17,true)
        lab.button("abandon","确认放弃",730,487,212,46)
        return
    lab.panel(190,151,1060,598)
    lab.thumb("core",1,Vector2(244,199),.83)
    lab.text("随行背包",282,210,30,lab.WHITE,0,lab.serif)
    lab.text("失 落 城 区    /    "+("随身物资" if source==null else title),473,207,16,GOLD)
    lab.button("back","收起    Tab",1052,178,146,42)
    lab.line(Vector2(238,236),Vector2(1202,236),Color("735f45"))
    lab.text("携行格",255,279,20,GOLD)
    lab.text("%02d  /  %d 格"%[bag.used(),bag.cols*bag.rows],516,279,17,MINT,124)
    draw_grid(lab,bag,LEFT)
    if source!=null:
        lab.text("搜查所得",797,279,20,GOLD)
        lab.text("已取空" if source.items.is_empty() else "留在此处  %d  组"%source.items.size(),997,279,16,DIM,203)
        draw_grid(lab,source,RIGHT)
        lab.diamond(Vector2(720,431),24,Color("425263"))
        lab.text("⇆",687,439,26,GOLD,66)
    else:
        lab.line(Vector2(713,273),Vector2(713,572),Color("475361"))
        lab.text("返程须知",805,292,24,GOLD,0,lab.serif)
        for i in 3:
            lab.diamond(Vector2(805,343+i*71),4,MINT)
            lab.text(["从绿色撤离站带出背包内的物资。","在搜查点点击背包里的物品可放回。","撤离后在工坊物资库中回收或制造。"][i],825,350+i*71,17,DIM)
        lab.text("M   室外全域图可追踪撤离站",798,550,16,MINT)
    var hit=under(pointer)
    lab.box(Rect2(247,591,948,53),Color("1c2938"))
    if not hit.is_empty():
        var id=hit[0].items[hit[1]].id
        var d=Loot.item(id)
        lab.text(d.name,264,624,19,hue(id))
        lab.text(purpose_text(id),490,624,16,lab.WHITE)
    else:
        lab.text(status if status!="" else "点击物品快速转移    ·    拖动调整位置    ·    悬停或拖动时按 R 旋转",263,624,17,DIM)
    lab.button("sort","整理背包    F",253,666,183,46)
    lab.text("出门后按 M 追踪撤离站，仅带走背包内的物资",462,695,16,MINT)
    if source!=null: lab.button("take","全部装入    E",963,666,222,46,false,17,true)
    if dragging!=null and pointer.distance_to(dragging.start)>=6:
        var id=dragging.model.items[dragging.index].id
        var size=Vector2(bag.size_of({"id":id,"rot":dragging.rot}))*CELL
        icon(lab,id,Rect2(pointer-(Vector2(dragging.anchor)+Vector2.ONE*.5)*CELL,size),dragging.rot,Color(1,1,1,.84))

static func purpose_text(id):
    var d=Loot.item(id)
    return Loot.purpose(id)+("   回收 +%d"%d.value if d.value else "")

