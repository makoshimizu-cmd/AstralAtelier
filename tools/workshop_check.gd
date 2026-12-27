extends SceneTree
var lab
var hall
var state
var failures=0
func _initialize(): call_deferred("run")

func check(ok,title):
    if not ok:
        failures+=1
        push_error(title)

func frame(file=""):
    await RenderingServer.frame_post_draw
    if file!="": root.get_texture().get_image().save_png("res://preview/hall/"+file+".png")

func click(id):
    if not lab.buttons.has(id):
        check(false,"button "+id)
        return
    var e=InputEventMouseButton.new()
    e.button_index=MOUSE_BUTTON_LEFT
    e.position=lab.buttons[id].get_center()
    e.pressed=true
    root.push_input(e,true)
    e.pressed=false
    root.push_input(e,true)
    await frame()

func key(code):
    var e=InputEventKey.new()
    e.keycode=code
    e.pressed=true
    root.push_input(e,true)
    e.pressed=false
    root.push_input(e,true)
    await frame()

func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/halltest/"):
        push_error("use isolated APPDATA under .godot/halltest")
        quit(1)
        return
    lab=preload("res://lab.tscn").instantiate()
    root.add_child(lab)
    hall=lab.hall
    state=hall.State.new()
    state.add(lab.record(),false)
    for n in state.spare: state.discover(n)
    state.log_event("工坊重启，接入低温舱。")
    hall.state=state
    hall.refresh()
    await frame("entry")
    check(hall.visible and state.roster.size()==1,"startup")
    var event=InputEventKey.new()
    event.keycode=KEY_W
    event.pressed=true
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    for i in 100: hall.tick(.02)
    event=event.duplicate()
    event.pressed=false
    Input.parse_input_event(event)
    Input.flush_buffered_events()
    check(hall.near==0 and hall.feet.y>hall.bounds(0).end.y,"approach pod")
    await frame("approach")
    await key(KEY_E)
    check(hall.page==0,"nearby interact")
    await key(KEY_ESCAPE)
    hall.feet=Vector2(720,544)
    await click("station1")
    await click("new")
    await click("expand")
    await click("mat2")
    await click("new")
    hall.duration=0
    await frame("rack")
    check(state.roster.size()==3 and state.capacity==3,"rack")
    await click("close")
    await frame("collection")
    await key(KEY_8)
    await click("make")
    await click("bench")
    await click("install")
    check(state.roster[0].record.parts[3][0]==2,"install")
    hall.duration=0
    await frame("bench")
    await click("detail")
    check(not hall.visible and lab.doll.modules[3][0]==2,"detail")
    await click("set1")
    await key(KEY_H)
    check(state.roster[0].record.parts[0]==0 and hall.visible,"independent editor")
    await click("station4")
    await frame("scrap")
    for id in [3,10,18]: await click("scrap"+str(id))
    check(state.recycled==3,"salvage")
    await click("close")
    await click("station5")
    await click("send1")
    await click("job1")
    await click("send2")
    var stock=state.stock
    var count=state.spare.size()
    await click("rest")
    check(state.day==2 and state.stock==stock-1 and state.spare.size()==count+1,"jobs")
    hall.duration=0
    await frame("jobs")
    await click("send2")
    await click("job2")
    await click("send2")
    check(state.upkeep()==3,"support")
    await click("close")
    await click("city")
    check(lab.exploring,"city")
    await key(KEY_ESCAPE)
    check(lab.city.pack.quitting,"escape pauses")
    await click("abandon")
    check(hall.visible and state.day==3,"abandon")
    await key(KEY_M)
    var c=lab.city
    for i in [0,3]:
        var b=c.district.buildings[i]
        c.feet=b.door+Vector2(0,30)
        c.update_view(Vector2(0,-78),.1)
        c.feet=b.room.target.p+Vector2(0,110)
        if c.guard.guarding():
            for hit in 4:
                await key(KEY_U)
                for frame_idx in 56: lab._process(.017)
        await key(KEY_E)
        check(c.pack.showing,"loot opened")
        await key(KEY_E)
        await key(KEY_TAB)
        c.feet=b.door-Vector2(0,20)
        c.update_view(Vector2(0,70),.1)
    c.feet=c.Model.EXITS[0][0]+Vector2(0,110)
    await key(KEY_E)
    check(hall.visible and state.clues==[true,true] and state.day==4,"extraction")
    await key(KEY_ESCAPE)
    state.stock+=40
    await click("station3")
    await frame("research")
    for i in 3: await click("tech"+str(i))
    await click("close")
    await click("station0")
    for i in 3: await click("advance")
    hall.duration=0
    await frame("pod")
    check(state.phase==3,"research")
    await click("close")
    await frame("upgraded")
    await click("station1")
    await click("expand")
    await click("new")
    await click("close")
    check(state.roster.size()==4,"max rack")
    await frame("full")
    await click("station5")
    await click("job1")
    await click("send3")
    await click("close")
    var reachable={}
    var pending=[Vector2(720,544)]
    var visited={}
    while pending.size()>0:
        var pos=pending.pop_back()
        if visited.has(pos) or not hall.walkable(pos): continue
        visited[pos]=true
        hall.feet=pos
        reachable[hall.nearest()]=true
        for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
            pending.append(pos+dir*12)
    for i in 8: check(reachable.has(i),"unreachable station "+str(i))
    hall.feet=Vector2(720,544)
    await click("station6")
    await frame("archive")
    await click("tab1")
    await frame("catalogue")
    await click("tab2")
    await click("lost")
    check(state.losses.is_empty(),"requires confirmation")
    await click("lost")
    check(state.active==-1 and state.losses.size()==1,"loss")
    await click("close")
    await click("station1")
    await click("new")
    check(state.roster[state.active].rough,"fallback")
    var saved=hall.State.new()
    saved.start({})
    check(saved.phase==3 and saved.day==4 and saved.roster==state.roster and saved.losses==state.losses,"persistence")
    saved.stock=0
    for d in saved.roster: d.job=-1
    saved.settle()
    check(saved.reserve==2,"reserve")
    print("Workshop failures = ",failures)
    quit(int(failures>0))
