extends SceneTree
const B=preload("res://raid/condition.gd")
var fails=0
var lab
var hall
var city
var visual
func _initialize(): call_deferred("run")
func check(ok,msg):
    if not ok:
        push_error(msg)
        fails+=1
func key(k):
    var e=InputEventKey.new()
    e.pressed=true
    e.keycode=k
    root.push_input(e,true)
    e.pressed=false
    root.push_input(e,true)
func frame(name=""):
    lab.ui.queue_redraw()
    if visual:
        await RenderingServer.frame_post_draw
        if name!="": root.get_texture().get_image().save_png("res://preview/raid/"+name+".png")
    else: await process_frame
func click(id):
    await frame()
    if not visual:
        if lab.diagnosis.showing: lab.diagnosis.act(lab,id)
        elif hall.visible: hall.run(id)
        else: lab.city_command(id)
        return
    if not lab.buttons.has(id):
        check(false,"missing "+id)
        return
    var e=InputEventMouseButton.new()
    e.button_index=MOUSE_BUTTON_LEFT
    e.position=lab.buttons[id].get_center()
    e.pressed=true
    root.push_input(e,true)
    e.pressed=false
    root.push_input(e,true)
func enter():
    key(KEY_M)
    var b=city.district.buildings[1]
    city.feet=b.door+Vector2(0,32)
    lab.place_doll(Vector2(0,-65),.1)
    city.feet=b.room.target.p+Vector2(0,118)
    lab.place_doll(Vector2.ZERO,1.)
    lab.doll.pose()
func tick(n):
    for j in n: lab._process(1./60.)
func run():
    if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/bodytest/"):
        quit(2)
        return
    visual=DisplayServer.get_name()!="headless"
    var legacy={"lost":[false,true,false,false]}
    check(B.init(legacy)[1].gone and not B.fatal(legacy.health),"old limb flags")
    var a=B.init({})
    for i in 6:
        for k in 4:
            var example=B.init({})
            B.hit(example,i,k)
            check(example[i].cap<100 and example[i].hp<=example[i].cap,"damage")
    B.hit(a,0,0)
    B.hit(a,1,1)
    check(a[0].hp>a[1].hp and a[0].cap<a[1].cap,"weapon profiles")
    B.hit(a,0,1)
    check(a[0].hp==0 and not a[0].gone and not B.fatal(a),"disabled")
    B.hit(a,0,1,2.)
    check(a[0].gone and a[0].hp<0 and not B.repair(a[0],1),"detached")
    lab=preload("res://lab.tscn").instantiate()
    root.add_child(lab)
    lab.set_process(false)
    city=lab.city
    hall=lab.hall
    var state=hall.State.new()
    state.add(lab.record(),false)
    hall.state=state
    hall.refresh()
    await frame("health_hall")
    key(KEY_P)
    await click("trial")
    await click("damage0")
    await click("damage1")
    check(lab.diagnosis.sample[0].hp==0 and state.current().health[0].hp==100,"simulation isolated")
    key(KEY_P)
    enter()
    tick(99)
    var parts=city.guard.parts
    check(parts[0].hp==32 and state.pending,"first hit")
    var recovery=hall.State.new()
    recovery.start({})
    check(recovery.day==2 and recovery.current().health[0].hp==32 and recovery.stock==43,"interrupted recovery")
    var second=hall.State.new()
    second.start({})
    check(second.day==2 and not second.pending,"no duplicate settlement")
    state.save()
    tick(62)
    await frame("health_fight")
    key(KEY_P)
    var wind=city.guard.wind
    tick(120)
    check(wind>0 and wind==city.guard.wind,"frozen")
    key(KEY_P)
    await click("aim0")
    key(KEY_U)
    tick(62)
    check(city.guard.site.room.guard_parts[0].hp<100 and city.guard.guarding(),"target")
    tick(144)
    check(parts[0].hp<=0 and lab.doll.lost[0] and not B.fatal(parts),"real arm loss")
    key(KEY_P)
    await frame("health_field")
    await click("zone2")
    await click("release")
    check(not parts[2].gone,"confirmation")
    await click("release")
    check(parts[2].gone and lab.doll.leg_one(),"release")
    key(KEY_P)
    var b=city.district.active
    city.feet=b.door-Vector2(0,13)
    lab.place_doll(Vector2(0,75),.1)
    city.feet=city.Model.EXITS[2][0]+Vector2(0,112)
    lab.place_doll(Vector2.ZERO,1.)
    key(KEY_E)
    check(state.day==2 and state.returned.size()==1 and not state.pending,"extract")
    key(KEY_ESCAPE)
    key(KEY_P)
    await frame("health_workshop")
    await click("zone5")
    var cap=parts[5].cap
    await click("repair0")
    check(parts[5].hp==cap and cap<100 and parts[5].cap==cap,"wear retained")
    key(KEY_P)
    state.install(15,0)
    check(not parts[2].gone and state.returned.size()==0,"reattach")
    var was_gone=parts[0].gone
    state.install(10)
    check(parts[0].hp==100,"replace")
    if was_gone: check(state.returned.is_empty(),"no detached duplicate")
    else: check(state.returned.size()==1 and state.returned[0].health.hp<=0,"disabled part returned")
    for i in [4,5]:
        var day=state.day
        var serial=state.serial
        var count=state.losses.size()
        enter()
        parts=state.current().health
        parts[i].hp=1
        city.guard.wind=.001
        city.guard.move=[i,0,1.]
        tick(2)
        check(hall.visible and state.day==day+1 and parts[i].hp<=0 and not state.pending,"vital failure "+str(i))
        await frame("health_reissue")
        check(state.losses.size()==count+1 and state.serial==serial+1 and state.roster.size()==1,"one replacement")
        check(state.losses[0].record.health[i].hp<=0 and state.current().parts==state.losses[0].record.parts and state.current().health[i].hp==100,"archived and restored")
        var reload=hall.State.new()
        reload.start({})
        check(reload.serial==state.serial and reload.day==state.day and reload.losses==state.losses,"no duplicate on reload")
    var before=state.serial
    var day=state.day
    var old=state.current().parts.duplicate(true)
    enter()
    city.guard.parts[4].hp=0
    city.guard.checkpoint(lab)
    var recovered=hall.State.new()
    recovered.start({})
    check(recovered.serial==before+1 and recovered.day==day+1 and recovered.current().parts==old,"fatal interrupt")
    var again=hall.State.new()
    again.start({})
    check(again.serial==before+1 and again.day==day+1 and again.losses==recovered.losses,"one recovery only")
    print("Condition checks: ",fails," failures")
    quit(int(fails>0))
