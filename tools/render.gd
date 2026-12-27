extends SceneTree

const Lab = preload("res://lab.gd")
var lab
var actor
var frame = 0

func _initialize():
    call_deferred("run")

func capture(filename):
    actor.pose()
    lab.ui.queue_redraw()
    await RenderingServer.frame_post_draw
    var img = root.get_texture().get_image()
    img.save_png("res://.godot/"+filename+".png")

func clip(action,n,cycles=1,opening=false):
    actor.action = action
    for f in n:
        actor.phase = fmod(f*cycles/float(n),1)
        if opening:
            actor.spread=smoothstep(0,.4,f/float(n))*(1-smoothstep(.6,1,f/float(n)))
        lab.layout()
        await capture("frames/%03d"%frame)
        frame+=1

func run():
    DirAccess.make_dir_recursive_absolute("res://.godot/frames")
    lab = Lab.new()
    root.add_child(lab)
    lab.set_process(false)
    actor = lab.doll
    lab.layout()
    await capture("atelier")
    if "--movie" in OS.get_cmdline_user_args():
        await clip(0,30,1,true)
        actor.spread=0
        await clip(1,36,2)
    actor.modules=[1,1,2,[0,1,2],[1,1,1],[0,2,0],[2,1,1]]
    actor.facing=1
    actor.action=2
    actor.phase=.22
    actor.show_rig=true
    await capture("rig")
    if "--movie" in OS.get_cmdline_user_args():
        await clip(2,36,3)
    actor.modules=[2,2,1,[2,2,2],[0,0,0],[1,1,1],[0,0,0]]
    actor.weapon=1
    actor.action=3
    actor.phase=.41
    actor.show_rig=false
    await capture("strike")
    if "--movie" in OS.get_cmdline_user_args():
        await clip(3,25)
        actor.facing=0
        actor.weapon=2
        await clip(4,17)
    actor.action=0
    actor.weapon=0
    actor.spread=1
    lab.explode=true
    lab.layout()
    await capture("parts")
    lab.toggle_field()
    lab.move_avatar(0)
    await capture("field")
    print("Captured ",frame," animation frames")
    quit()
