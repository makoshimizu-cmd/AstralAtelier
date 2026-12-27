extends SceneTree
const Model=preload("res://district.gd")
var errors=0
var tested=0
var lab
var city
var m

func check(ok,why):
    if not ok:
        if errors<10: push_error(why)
        errors+=1

func _initialize():
    call_deferred("run")

func route(site,entry):
    var room=site.room
    var queue=[entry]
    var seen={entry:true}
    while not queue.is_empty():
        var p=queue.pop_front()
        if room.in_reach(p): return p
        for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
            var q=p+dir*20.
            if q.y>=site.door.y or seen.has(q): continue
            seen[q]=true
            if not room.blocked(q,site.door,Model.OPENING): queue.append(q)
    return null

func street_segment(a,b):
    var steps=maxi(1,ceili(a.distance_to(b)/16.))
    for i in steps+1:
        var p=a.lerp(b,float(i)/steps)
        if m.outside_blocked(p):
            check(false,"road blocked at "+str(p))
            return

func test_streets():
    # A north-south through street connects all five avenues. Walk the last
    # stretch to each door, and approach each stop from the nearest avenue.
    var cross_x=Model.START.x-Model.STEP.x*.5
    var start_y=Model.FIRST.y+387.
    street_segment(Vector2(cross_x,start_y),Vector2(cross_x,start_y+Model.STEP.y*4))
    street_segment(Model.START,Vector2(Model.START.x,start_y+Model.STEP.y*2))
    for row in 5:
        var y=start_y+Model.STEP.y*row
        street_segment(Vector2(565,y),Vector2(Model.SIZE.x-565,y))
    for site in m.places:
        var q=site.get("door",site.p)
        var avenue=start_y+roundf((q.y-start_y)/Model.STEP.y)*Model.STEP.y
        if site.kind==2:
            var x=clampf(q.x,565,Model.SIZE.x-565)
            var near=q+(Vector2(x,avenue-1)-q).normalized()*165.
            street_segment(Vector2(x,avenue),near)
            check(m.nearby(near)==site,"stop out of reach")
        else:
            var dest=q+Vector2(0,217 if not site.has("door") else 10)
            street_segment(Vector2(q.x,avenue),dest)

func test_doors(value):
    city.begin(value)
    test_streets()
    var types={}
    check(m.buildings.size()==24 and m.places.size()==28,"site count")
    check(not m.outside_blocked(Model.START),"blocked spawn")
    for b in m.buildings:
        types[b.style]=true
        var entry=b.door
        var street=entry+Vector2(0,120)
        check(b.room==null,"early room")
        check(not m.outside_blocked(street),"blocked approach "+b.name)
        var wall=m.slide(street+Vector2(126,0),Vector2.UP*240)
        check(not m.indoor and wall.y>=entry.y,"front wall "+b.name)
        var side=b.bounds.position+Vector2(-11,b.bounds.size.y*.5)
        check(m.slide(side,Vector2.RIGHT*400).x<b.bounds.position.x and not m.indoor,"side wall")
        city.feet=street
        city.update_view(Vector2(0,-173),1./60.)
        check(m.indoor and m.active==b and not city.ground.visible,"entry "+b.name)
        if not m.indoor: continue
        check(city.feet.distance_to(entry-Vector2(0,53))<.04,"warp on crossing")
        check(city.visible_set.all(func(o):return b.room.fittings.has(o)),"street shown indoors")
        lab.city_command("overview")
        check(not city.overview,"indoor atlas leak")
        var interact=route(b,city.feet)
        check(interact!=null,"unreachable target "+b.name)
        var initial=city.feet
        if interact!=null:
            city.feet=interact
            var n=city.found
            city.use()
            city.use()
            check(b.room.scanned and city.found==n+1,"duplicate search")
        city.feet=initial
        city.update_view(Vector2.DOWN*95,1./60.)
        check(not m.indoor and m.active==null and city.ground.visible,"exit "+b.name)
        check(city.visible_set.all(func(o):return not b.room.fittings.has(o)),"room shown outdoors")
        check(city.toast_time<=0.,"room text outdoors")
        city.update_view(Vector2.UP*80.,1./60.)
        check(m.indoor and m.active==b and b.room.scanned,"re-entry persistence")
        city.update_view(Vector2.DOWN*140.,1./60.)
        tested+=1
    check(types.size()==12,"missing types")
    check(city.found==24,"total")
    for exit in Model.EXITS:
        city.feet=exit[0]+Vector2(0,99)
        check(not m.outside_blocked(city.feet) and city.use(),"unreachable exit")

func run():
    lab=preload("res://lab.gd").new()
    root.add_child(lab)
    lab.set_process(false)
    lab.command("city")
    city=lab.city
    m=city.district
    for i in 12:
        test_doors(530187+i)
    city.begin(123456)
    var old=m.buildings[4].p
    var fixed=m.buildings[0].door
    lab.command("overview")
    lab.command("reroll")
    check(m.buildings[0].door==fixed and old!=m.buildings[4].p,"random/fixed")
    lab.command("overview")
    city.begin(123456)
    check(old==m.buildings[4].p,"seed replay")
    lab.place_doll(Vector2.UP*355.,.25)
    check(m.indoor and m.active.name=="商业中心","spawn route")
    lab.command("field")
    check(not lab.exploring and not lab.field and lab.doll.visible,"workshop return")
    print("Door round trips = ",tested,", failures = ",errors)
    quit(int(errors>0))
