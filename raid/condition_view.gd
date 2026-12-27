extends RefCounted
const Body=preload("res://raid/condition.gd")
const INK=Color("0e1825f5")
const MID=Color("1a2839")
const DIM=Color("a0b2c7")
const RED=Color("ff917d")
const MINT=Color("83e1cf")
const GOLD=Color("eac888")
const WHITE=Color("f5f0e6")
const EFFECT=["武器与主手攻击","副手与替代攻击","移动与闪避","移动与闪避","辅助瞄准","结构防护"]
var showing=false
var selected=0
var confirm=false
var sample=[]
var note=""

func toggle(lab):
    showing=not showing
    sample=[]
    note=""
    confirm=false
    lab.buttons.clear()
    lab.hover=""
    lab.ui.queue_redraw()

func act(lab,id):
    var hall=lab.hall
    var guard=lab.city.guard
    var parts=hall.state.current().health
    if id=="close_health": toggle(lab)
    elif id.begins_with("zone"):
        selected=int(id.right(1))
        note=""
    elif id=="trial":
        sample=Body.init({}) if sample.is_empty() else []
        note=""
    elif not sample.is_empty():
        if id=="reset_sample":
            sample=Body.init({})
            note=""
        elif id.begins_with("damage"):
            note=Body.hit(sample,selected,int(id.right(1)))
            if Body.fatal(sample): note="要害毁坏  ·  模拟结束，可重置"
            elif note=="": note="已脱落，请重置样本"
    elif hall.visible and id.begins_with("repair"):
        note=hall.state.repair(selected,int(id.right(1)))
        if not hall.state.save(): note="保存失败，请检查存档"
        hall.refresh()
    elif not hall.visible and id=="release" and selected<4 and not parts[selected].gone:
        if not confirm:
            confirm=true
            return
        guard.release(lab,selected)
        note="已解放，成功撤离时按原状态入库"
    confirm=false

func handle(lab,event):
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode in [KEY_ESCAPE,KEY_P]: toggle(lab)
        elif event.keycode>=KEY_1 and event.keycode<=KEY_6:
            act(lab,"zone"+str(Body.ORDER[event.keycode-KEY_1]))
    if event is InputEventMouse:
        lab.hover=lab.at(event.position)
    if event is InputEventMouseButton and event.pressed:
        if event.button_index==MOUSE_BUTTON_RIGHT: toggle(lab)
        elif event.button_index==MOUSE_BUTTON_LEFT: act(lab,lab.at(event.position))
    lab.ui.queue_redraw()

static func hue(p):
    return RED if p.hp<40 else GOLD if p.hp<70 or p.cap<100 else MINT

static func bar(lab,x,y,w,h,p):
    lab.box(Rect2(x,y,w,h),Color("39495c"))
    if p.gone: return
    if p.hp>0: lab.box(Rect2(x,y,w*p.hp*.01,h),hue(p))
    if p.cap<100: lab.box(Rect2(x+w*p.cap*.01,y,w*(100-p.cap)*.01,h),Color("91534b"))

static func value(p):
    return "—" if p.gone else "%d / %d"%[p.hp,p.cap]

static func compact(lab,parts,x,y,title,focus=-1,foe=false):
    lab.box(Rect2(x,y,239,282),INK,Color("425265"))
    lab.text(title,x+13,y+25,16,RED if foe else GOLD)
    for n in 6:
        var i=Body.ORDER[n]
        var p=parts[i]
        var top=y+36+n*39
        if i==focus: lab.box(Rect2(x+4,top,231,37),Color("503236") if not foe else Color("4b402c"))
        var c=hue(p)
        lab.text(Body.NAMES[i],x+14,top+19,15,WHITE)
        lab.text(value(p),x+61,top+19,15,c,89)
        lab.text("毁坏" if i>=4 and p.hp<=0 else Body.status(p),x+166,top+19,14,c,66)
        bar(lab,x+14,top+26,211,5,p)
        if foe: lab.buttons["aim"+str(i)]=Rect2(x+4,top,231,37)

func draw(lab):
    lab.buttons.clear()
    var home=lab.hall.visible
    var state=lab.hall.state
    var sim=not sample.is_empty()
    var parts=sample if sim else state.current().health
    lab.box(Rect2(0,0,1440,900),Color("040912ca"))
    lab.panel(148,100,1144,700)
    lab.text("结构诊断",199,174,34,WHITE,0,lab.serif)
    lab.text("独立样本  /  不写入存档" if sim else state.roster[state.active].name+"    /    "+("工坊" if home else "探索已暂停"),399,171,19,GOLD)
    lab.button("close_health","返回   P / Esc",1070,131,170,45)
    lab.line(Vector2(199,201),Vector2(1240,201),Color("5f5444"))
    lab.text("部位",237,242,16,DIM)
    lab.text("当前 / 实际上限",380,242,16,DIM)
    lab.text("磨损",606,242,16,DIM)
    lab.text("状态",709,242,16,DIM)
    for n in 6:
        var i=Body.ORDER[n]
        var p=parts[i]
        var top=260+n*74
        var id="zone"+str(i)
        var r=Rect2(197,top,594,66)
        lab.buttons[id]=r
        lab.box(r,Color("313137") if selected==i else MID,GOLD if i==selected or lab.hover==id else Color.TRANSPARENT)
        lab.text(str(n+1),215,top+39,15,DIM)
        lab.text(Body.NAMES[i],247,top+39,20,WHITE)
        if i>=4: lab.text("要害",301,top+38,14,RED)
        lab.text(value(p),360,top+29,19,hue(p),159)
        bar(lab,366,top+42,164,8,p)
        lab.text("—" if p.gone else str(100-p.cap),584,top+39,18,GOLD,73)
        lab.text("毁坏" if i>=4 and p.hp<=0 else Body.status(p),676,top+39,18,hue(p),99)
    lab.text("基础上限 100    ·    灰色为可修复缺口    ·    砖红为结构磨损",199,748,16,DIM)
    var part=parts[selected]
    var x=835
    lab.text(Body.NAMES[selected]+"   /   "+EFFECT[selected],x,248,23,WHITE)
    lab.text("要害归零即遗失，原型补发同配置人偶" if selected>=4 else "归零失能，负耐久时可能脱落",x,290,17,RED if selected>=4 else DIM)
    lab.text("已脱落，需重新装配" if part.gone else "当前  %d      上限  %d      磨损  %d"%[part.hp,part.cap,100-part.cap],x,337,18,hue(part))
    lab.line(Vector2(x,367),Vector2(1239,367),Color("4a5564"))
    if sim:
        lab.text("选中部位，再模拟一次打击",x,414,18,DIM)
        for k in 4:
            lab.button("damage"+str(k),Body.TYPES[k],x+205*(k%2),439+66*(k/2),192,50)
        lab.button("reset_sample","重置样本",x,575,397,45)
    elif home:
        lab.text("维修所需    /    废料库存  %d"%state.stock,x,414,18,GOLD)
        for k in 3:
            var fix=part.duplicate()
            if Body.repair(fix,k):
                lab.button("repair"+str(k),["简修","标准","精修"][k]+"    →    "+value(fix)+"      −%d 废料"%Body.FEES[k],x,440+k*65,397,49)
            else: lab.text(["简修","标准","精修"][k]+"     ·     无可修复项",x,471+k*65,17,DIM,397)
    else:
        lab.text("撤离后可在工坊维修",x,417,19,GOLD)
        lab.text("解放部件不增加磨损，立即停用该肢体。",x,473,17,DIM)
        lab.text("撤离时返库，战败或退出会遗失。",x,509,17,DIM)
        if selected<4 and not part.gone:
            lab.button("release","再次点击确认解放" if confirm else "主动解放  ·  "+Body.NAMES[selected],x,565,397,50,confirm)
    lab.text(note,x,665,16,GOLD)
    if home: lab.button("trial","退出模拟" if sim else "损伤模拟   /   独立样本",x,706,397,51,sim)
    else: lab.text("选择部位   1 – 6       继续探索   P",x,742,16,DIM)
