extends SceneTree
var lab
var city
func _initialize(): call_deferred("run")
func shot(file):
    lab.place_doll(Vector2.ZERO,1.)
    lab.doll.pose()
    lab.ui.queue_redraw()
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://preview/world/"+file+".png")

func run():
    lab=preload("res://lab.gd").new()
    root.add_child(lab)
    lab.set_process(false)
    lab.command("city")
    city=lab.city
    city.begin(530187)
    await shot("street")
    lab.command("overview")
    await shot("overview")
    lab.command("overview")
    var m=city.district
    var seen={}
    for b in m.buildings:
        if seen.has(b.style): continue
        seen[b.style]=true
        city.feet=b.door+Vector2(0,226)
        await shot("facade_%02d"%b.style)
        city.feet=m.slide(city.feet,Vector2(0,-328))
        if m.active!=b:
            push_error("door "+b.name)
            continue
        await shot("room_%02d"%b.style)
        city.feet=m.slide(city.feet,Vector2(0,230))
    quit()
