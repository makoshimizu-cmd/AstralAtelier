extends SceneTree
const Lab = preload("res://lab.gd")
const Doll = preload("res://doll.gd")
const Names = ["flesh","machine","sculpted"]
var lab
var actor
var cast = []
var comparison = false

func _initialize():
    call_deferred("run")

func capture(id):
    actor.pose()
    lab.ui.queue_redraw()
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://preview/origins/"+id+".png")

func card():
    var layer = lab.ui
    lab.box(Rect2(0,0,1440,900),Color("111b2a"))
    for i in 3:
        var x=240+480*i
        var tint=Lab.COLORS[i] if not comparison else Lab.GOLD
        lab.panel(x-215,28,430,844)
        for n in 80:
            layer.draw_circle(Vector2(x,443),207-2*n,Color(tint,.0025))
        for r in [186,195]:
            layer.draw_arc(Vector2(x,443),r,0,TAU,160,Color(tint,.26),1,true)
        lab.text("0%d    /    "%(i+1)+(["F L E S H","M A C H I N E","S C U L P T E D"][i] if not comparison else "H A N D S"),x-170,84,15,tint,340,lab.latin)
        lab.text(Lab.MATERIAL[i]+"  ·  "+Lab.NAMES[0][i] if not comparison else ["空手  ·  朝右","持剑  ·  朝右","持剑  ·  朝左"][i],x-190,137,29,Lab.WHITE,380,lab.serif)
        lab.line(Vector2(x-79,163),Vector2(x+79,163),Color(tint,.45))
        lab.diamond(Vector2(x,163),5,tint)
        lab.text(["棘骨甲壳    /    肌腱骨球","蒸汽活塞    /    滚珠轴承","青花金缮    /    釉面瓷球"][i] if not comparison else ["右手背  /  左掌心","右手外握  /  左掌心","右手内握  /  左手背"][i],x-200,813,19,tint,400)
        lab.diamond(Vector2(x,769),4,tint)
        layer.draw_set_transform(Vector2(x,704),0,Vector2(1,.15))
        layer.draw_circle(Vector2.ZERO,120,Color("070a14bb"))
        layer.draw_arc(Vector2.ZERO,135,0,TAU,128,Color(tint,.55),2.5,true)
        layer.draw_set_transform(Vector2.ZERO)

func run():
    lab = Lab.new()
    root.add_child(lab)
    lab.set_process(false)
    actor = lab.doll
    lab.layout()
    for i in 3:
        lab.command("set"+str(i))
        await capture(Names[i])
    actor.modules=[2,2,0,[1,1,1],[0,0,0],[2,2,2],[2,2,2]]
    actor.connector=0
    await capture("mixed")
    actor.action=3
    actor.weapon=1
    actor.facing=1
    actor.phase=.41
    await capture("strike")
    actor.weapon=0
    actor.action=0
    actor.spread=1
    lab.explode=true
    lab.layout()
    await capture("parts")
    actor.spread=0
    actor.show_rig=true
    lab.explode=false
    actor.action=2
    lab.layout()
    await capture("rig")
    actor.show_rig=false
    lab.toggle_field()
    lab.move_avatar(0)
    await capture("field")
    actor.visible=false
    lab.shadow.visible=false
    lab.ui.draw.disconnect(lab.draw_ui)
    lab.ui.z_index=-60
    lab.ui.draw.connect(card)
    for i in 3:
        var d=Doll.new()
        d.modules=[i,i,i,[i,i,i],[i,i,i],[i,i,i],[i,i,i]]
        lab.add_child(d)
        d.position=Vector2(240+480*i,508)
        d.scale=Vector2.ONE*.95
        cast.append(d)
        d.pose()
    await capture("lineup")
    for d in cast:
        d.weapon = 2 if d.modules[0]==2 else 1
        d.pose()
    await capture("armed")
    for d in cast:
        d.facing=1
        d.pose()
    await capture("reverse")
    for d in cast:
        d.facing=0
        d.weapon=0
        d.pose()
    cast[0].modules = [2,2,0,[1,1,1],[0,0,0],[1,1,1],[2,2,2]]
    for i in 3:
        var d = cast[i]
        d.modules=cast[0].modules.duplicate(true)
        d.facing = 1 if i==2 else 0
        d.weapon = 0 if i==0 else 1
        d.pose()
    comparison=true
    await capture("sides")
    comparison=false
    for i in 3:
        var d=cast[i]
        d.modules=[i,i,i,[i,i,i],[i,i,i],[i,i,i],[i,i,i]]
        d.weapon=0
        d.facing=0
    lab.ui.queue_redraw()
    if "--movie" in OS.get_cmdline_user_args():
        DirAccess.make_dir_recursive_absolute("res://.godot/trio")
        # 30 fps, using the same pose sampling, stride phase and joint blending
        # as the workbench. Keep the end of each cycle when switching to a run.
        var index=0
        var previous=0
        for segment in [[0,36],[1,66],[2,41],[3,38],[4,29],[5,28],[0,14]]:
            var action=segment[0]
            for d in cast:
                d.capture_pose()
                if previous!=1 or action!=2:
                    d.phase=.25 if action in [1,2] else 0.
                d.action=action
            for f in segment[1]:
                var transition=.105 if action>=3 else .14
                var weight=smoothstep(0.,1.,(f+1)/(30.*transition))
                for d in cast:
                    d.phase=fmod(d.phase+1./(30.*Doll.DURATIONS[action]),1.)
                    d.pose(weight)
                await RenderingServer.frame_post_draw
                root.get_texture().get_image().save_png("res://.godot/trio/%03d.png"%index)
                index+=1
            previous=action
    quit()
