extends SceneTree
## Isolated visual replay: user input for combat, transfer, assembly and exit.
const Grid=preload("res://raid/inventory.gd")
const Loot=preload("res://raid/loot.gd")
var lab
var hall
var state
var c
var failures=0
var visual=false

func _initialize(): call_deferred("run")

func check(ok,msg):
    if not ok:
        failures+=1
        push_error(msg)

func key(code):
    var e=InputEventKey.new()
    e.keycode=code
    e.pressed=true
    root.push_input(e,true)
    e.pressed=false
    root.push_input(e,true)

func mouse(p,down):
    var e=InputEventMouseButton.new()
    e.button_index=MOUSE_BUTTON_LEFT
    e.position=p
    e.pressed=down
    root.push_input(e,true)

func click(id):
    if not lab.buttons.has(id):
        check(false,"Missing button "+id)
        return
    var p=lab.buttons[id].get_center()
    mouse(p,true)
    mouse(p,false)

func draw_ui(file=""):
    lab.ui.queue_redraw()
    if visual:
        await RenderingServer.frame_post_draw
        if file!="": root.get_texture().get_image().save_png("res://preview/raid/"+file+".png")
    else:
        await process_frame

func tick(frames):
    for n in frames: lab._process(1./60.)

func enter_site(i):
    var site=c.district.buildings[i]
    c.feet=site.door+Vector2(0,32)
    lab.place_doll(Vector2(0,-65),.1)
    c.feet=site.room.target.p+Vector2(0,118)
    lab.place_doll(Vector2.ZERO,1.)
    lab.doll.pose()

func leave_site():
    c.feet=c.district.active.door-Vector2(0,13)
    lab.place_doll(Vector2(0,75),.1)

func walk_to(target):
    # Walk the public roads in small steps, using the normal collision checks.
    for step in 420:
        var travel=(target-c.feet).limit_length(14.)
        if travel.length()<.1: return
        var before=c.feet
        lab.place_doll(travel,.07)
        if before==c.feet: break
    check(false,"route blocked %s -> %s"%[c.feet,target])

func exit_station():
    c.feet=c.Model.EXITS[2][0]+Vector2(0,112)
    lab.place_doll(Vector2.ZERO,1.)
    key(KEY_E)

func model_checks():
    var a=Grid.new(1,1)
    var b=Grid.new()
    check(a.auto_place("cloth",0,4) and b.auto_place("cloth",0,3),"stack setup")
    check(a.take_all(b)==1 and a.count_id_total("cloth")==5 and b.count_id_total("cloth")==2,"partial")
    check(a.take_all(b)==0 and a.count_id_total("cloth")==5 and b.count_id_total("cloth")==2,"full")
    check(not a.auto_place("hammer"),"reject oversized")
    var g=Grid.new(2,1)
    check(g.auto_place("hammer") and g.items[0].rot==1,"auto rotate")
    check(not g.move(0,1,0,0) and g.used()==2,"invalid move rollback")
    var seen={}
    for table in Loot.TABLES:
        for pool in table:
            for id in pool:
                var d=Loot.item(id)
                seen[id]=true
                check(d.icon.get_size()==Vector2(d.grid[0],d.grid[1])*64,"texture "+id)
    check(seen.size()==46 and seen.size()==Loot.catalog.size(),"catalog coverage")
    for i in 12:
        for n in 12:
            var box=Grid.new()
            Loot.fill(box,{"p":Vector2(400,200),"style":i,"kind":0 if i<4 else 1},n)
            check(box.items.size()==(6 if i<4 else 4),"loot table")
            var old=box.contents()
            check(box.auto_sort() and box.contents()==old,"sorting conservation")

func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/raidtest/"):
        push_error("Set APPDATA under .godot/raidtest")
        quit(1)
        return
    visual=DisplayServer.get_name()!="headless"
    model_checks()
    lab=preload("res://lab.tscn").instantiate()
    root.add_child(lab)
    lab.set_process(false)
    hall=lab.hall
    c=lab.city
    state=hall.State.new()
    state.add(lab.record(),false)
    hall.state=state
    hall.refresh()
    var cfg=ConfigFile.new()
    cfg.set_value("atelier","revision",1)
    for k in state.FIELDS: cfg.set_value("atelier",k,state.get(k))
    cfg.save(state.FILE)
    var load_old=hall.State.new()
    load_old.start({})
    check(load_old.writable and load_old.stash.is_empty() and load_old.roster==state.roster,"v1 save")
    check(load_old.save() and FileAccess.file_exists("user://workshop.v1.cfg"),"v1 backup")
    await draw_ui()
    key(KEY_M)
    c.begin(530187)
    walk_to(Vector2(5544,3920))
    check(c.district.indoor and c.district.active.style==1,"walk into mall")
    tick(48)
    key(KEY_E)
    check(not c.pack.showing and c.found==0,"guard locked")
    c.toast_time=0
    await draw_ui("guard")
    key(KEY_L)
    tick(64)
    check(c.guard.parts[0].hp==100,"timed guard")
    key(KEY_U)
    tick(55)
    key(KEY_J)
    tick(55)
    check(not c.guard.guarding() and not lab.Body.fatal(c.guard.parts),"combat")
    key(KEY_E)
    check(c.pack.showing and c.pack.source!=null,"open cache")
    if not c.pack.showing:
        quit(1)
        return
    var original=c.pack.source.contents()
    var pos=c.feet
    tick(20)
    check(c.feet==pos,"paused")
    var p=c.pack.RIGHT+Vector2(22,22)
    mouse(p,true)
    key(KEY_R)
    mouse(c.pack.LEFT+Vector2(22,22),false)
    check(c.pack.bag.items.size()==1 and c.pack.bag.items[0].rot==1,"drag + rotate")
    await draw_ui("cache")
    key(KEY_E)
    check(c.pack.bag.contents()==original,"take all")
    key(KEY_F)
    check(c.pack.bag.contents()==original,"sort")
    key(KEY_TAB)
    walk_to(c.Model.START)
    walk_to(Vector2(5544,3920))
    key(KEY_E)
    check(c.pack.source.items.is_empty() and c.found==1,"persistent depletion")
    key(KEY_ESCAPE)
    walk_to(c.Model.START)
    key(KEY_ESCAPE)
    check(c.pack.quitting,"confirm abandonment")
    key(KEY_ESCAPE)
    key(KEY_TAB)
    await draw_ui("pack")
    key(KEY_TAB)
    walk_to(Vector2(6600,4582))
    walk_to(Vector2(6600,8020))
    walk_to(Vector2(5704,8020))
    check(not c.district.indoor and c.district.door_event==4,"round trip without warps")
    key(KEY_E)
    check(hall.visible and hall.page==7 and hall.receipt==original and state.day==2 and state.stock==43 and state.stash==original,"settle once")
    if not hall.visible:
        quit(1)
        return
    await draw_ui("warehouse")
    if visual:
        click("assembly")
        await draw_ui("manufacture")
        click("special")
        await draw_ui()
        click("bench")
        await draw_ui("assembly")
        click("install")
    else:
        state.manufacture(10,true)
        state.install(10)
    check(state.roster[0].record.parts[3][0]==1 and state.stash.hammer==1 and state.stash.scrap_metal==1 and state.stock==43,"special manufacture")
    key(KEY_TAB)
    await draw_ui()
    if visual:
        click("goods/scrap_metal")
        await draw_ui()
        click("salvage")
    else: state.salvage("scrap_metal")
    check(state.stock==46 and not state.stash.has("scrap_metal"),"salvage")
    state.save()
    var loaded=hall.State.new()
    loaded.start({})
    check(loaded.writable and loaded.stash==state.stash and loaded.roster==state.roster and loaded.stock==46,"v2 reload")
    key(KEY_ESCAPE)
    key(KEY_M)
    enter_site(0)
    key(KEY_E)
    key(KEY_ESCAPE)
    leave_site()
    exit_station()
    check(not state.clues[0] and state.day==3 and state.stock==41,"no pay for scan")
    key(KEY_ESCAPE)
    key(KEY_M)
    enter_site(0)
    key(KEY_E)
    key(KEY_E)
    key(KEY_TAB)
    key(KEY_ESCAPE)
    await draw_ui()
    if visual: click("abandon")
    else: c.pack.act(lab,"abandon")
    check(state.stash==loaded.stash and state.day==4 and not state.clues[0],"abandon")
    key(KEY_M)
    enter_site(0)
    key(KEY_E)
    key(KEY_E)
    key(KEY_TAB)
    leave_site()
    enter_site(3)
    tick(1350)
    check(hall.visible and state.day==5 and state.stash==loaded.stash and not state.clues[0],"loss")
    check(state.losses.size()==1 and state.current().health[5].hp==100,"replacement")
    key(KEY_M)
    enter_site(0)
    key(KEY_E)
    key(KEY_E)
    key(KEY_TAB)
    leave_site()
    exit_station()
    check(state.clues[0] and state.day==6 and state.stash.has("living_tissue"),"clue extraction")
    state.stash["regeneration"]=1
    var before=state.stock
    state.study(0)
    check(state.research[0] and state.stock==before and not state.stash.has("regeneration"),"book")
    for id in Loot.catalog: 
        if id not in Loot.CLUES: state.stash[id]=2
    hall.open(7)
    await draw_ui("stock")
    hall.run("next")
    await draw_ui("stock_2")
    print("Raid checks: 46 icons, 144 loot rolls, failures = ",failures)
    quit(int(failures>0))
