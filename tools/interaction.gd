extends SceneTree
## Uses an isolated save. Run with APPDATA directed under .godot/testdata.
var lab
var actor
var failed := 0

func _initialize():
    call_deferred("run")

func check(ok,what):
    if not ok:
        push_error(what)
        failed+=1

func mouse(at,down,button=MOUSE_BUTTON_LEFT):
    var ev = InputEventMouseButton.new()
    ev.position=at
    ev.button_index=button
    ev.pressed=down
    root.push_input(ev,true)

func click(id):
    var pos=lab.buttons[id].get_center()
    mouse(pos,true)
    mouse(pos,false)
    await RenderingServer.frame_post_draw

func key(code):
    var ev = InputEventKey.new()
    ev.keycode=code
    ev.pressed=true
    root.push_input(ev,true)
    ev.pressed=false
    root.push_input(ev,true)

func run():
    lab=preload("res://lab.gd").new()
    root.add_child(lab)
    actor=lab.doll
    await RenderingServer.frame_post_draw
    for i in 3:
        await click("set"+str(i))
        check(lab.full_set(i) and not actor.skin.classic,"full set")
    await click("classic")
    check(actor.skin.classic,"legacy")
    await click("reset")
    await click("smaller")
    check(actor.head_percent==75,"head size")
    await click("slot4")
    await click("part2")
    await click("mat2")
    await click("item1")
    await click("join2")
    check(actor.modules[4]==[0,2,0] and actor.weapon==1 and actor.connector==2,"choose segments")
    await click("fine")
    check(lab.fine and actor.show_rig,"fine panel")
    await click("ft1")
    await click("sel1")
    await click("fup_rot")
    check(absf(actor.bone_get("la1","rot")-1.0)<.001,"bone nudge")
    await click("ft0")
    await click("sel2")
    await click("fup_offx")
    check(absf(actor.part_get("la2","offx")-.5)<.001,"part nudge")
    var track = lab.sliders["offx"]
    var drag_x = track.position.x+8.+track.size.x*.75
    mouse(Vector2(drag_x,track.get_center().y),true)
    mouse(Vector2(drag_x,track.get_center().y),false)
    check(actor.part_get("la2","offx")>20.,"slider drag")
    var tuned_part = actor.part_get("la2","offx")
    await click("fine")
    check(not lab.fine,"leave fine panel")
    await click("maim")
    check(lab.maim,"maim panel")
    await click("lose2")
    await click("lose3")
    check(actor.lost[2] and actor.lost[3] and actor.action_label(1)=="爬行","mark lost legs")
    await click("maim")
    check(not lab.maim,"leave maim panel")
    if "testdata" in OS.get_user_data_dir():
        await click("save")
        await click("reset")
        check(not actor.lost[2] and not actor.lost[3],"reset clears lost")
        await click("load")
        check(actor.modules[4]==[0,2,0] and actor.weapon==1 and actor.connector==2 and actor.head_percent==75 and not actor.skin.classic,"load saved record")
        check(absf(actor.bone_get("la1","rot")-1.0)<.001 and absf(actor.part_get("la2","offx")-tuned_part)<.001,"load saved tunes")
        check(actor.lost[2] and actor.lost[3] and actor.action_label(1)=="爬行","load saved lost limbs")
    else:
        check(false,"testdata isolation missing, skipping save")
    await click("maim")
    await click("pre_noarms")
    check(actor.lost[0] and actor.lost[1] and not actor.lost[2] and not actor.lost[3],"armless preset")
    await click("clearlost")
    check(not actor.lost[0] and not actor.lost[2],"clear lost limbs")
    await click("maim")
    await click("next")
    check(actor.facing==1,"switch direction")
    await click("act3")
    await click("seek")
    check(not lab.play and absf(actor.phase-.5)<.02,"scrub")
    key(KEY_1)
    await process_frame
    await RenderingServer.frame_post_draw
    var dest = actor.to_global(actor.point("ra0")+Vector2(96,47))
    mouse(actor.to_global(actor.point("ra2")),true)
    var motion=InputEventMouseMotion.new()
    motion.position=dest
    root.push_input(motion,true)
    mouse(dest,false)
    await process_frame
    await RenderingServer.frame_post_draw
    check(not lab.play and actor.show_rig and actor.bones.ra2.global_position.distance_to(dest)<.1,"drag wrist")
    mouse(dest,true,MOUSE_BUTTON_RIGHT)
    check(actor.bend_flip.get(0,false),"flip elbow")
    key(KEY_SPACE)
    check(lab.play and actor.targets.is_empty(),"resume")
    await click("spread")
    check(lab.explode,"exploded view")
    await click("field")
    key(KEY_J)
    await RenderingServer.frame_post_draw
    check(lab.field and actor.action==3,"field attack")
    actor.phase=.5
    key(KEY_J)
    await process_frame
    check(actor.action==7,"combo chain")
    actor.phase=.5
    key(KEY_J)
    await process_frame
    check(actor.action==8,"combo finisher")
    actor.phase=.2
    key(KEY_I)
    await process_frame
    check(actor.action==10,"field cast")
    key(KEY_ESCAPE)
    check(not lab.field and actor.action==0 and lab.explode,"exit field")
    print("Interaction failures = ",failed)
    quit(int(failed>0))
