extends SceneTree
const Studio = preload("res://projection/studio.gd")
const DIR = "res://preview/projection/"
var demo
var failures = 0
var grip_error = 0.
var max_height = 0.
var min_height = 10.
var max_width = 0.

func check(ok, msg):
    if not ok:
        failures += 1
        if failures<8: push_error(msg)

func controls():
    var key = InputEventKey.new()
    key.pressed = true
    key.keycode = KEY_R
    demo._input(key)
    for code in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_SPACE]:
        key.keycode = code
        demo._input(key)
    var a = demo.actor
    check(not a.mechanical and a.missing and a.staff and a.impact==0 and demo.walking,"hotkeys")
    var mouse = InputEventMouseMotion.new()
    mouse.position = Vector2(92,210)
    demo._input(mouse)
    demo._process(.5)
    check(a.yaw<0 and a.pitch>0,"aim")
    var click = InputEventMouseButton.new()
    click.button_index = MOUSE_BUTTON_RIGHT
    click.pressed = true
    demo._input(click)
    mouse.relative = Vector2(150,0)
    demo._input(mouse)
    check(demo.goal_yaw>0,"rotate")
    click.pressed = false
    demo._input(click)
    click.button_index = MOUSE_BUTTON_LEFT
    click.pressed = true
    click.position = demo.buttons[5].get_center()
    demo._input(click)
    check(demo.field and demo.hall.visible and not demo.big.visible,"hall")
    var start = demo.hall.feet
    Input.action_press("ui_right")
    for i in 10: demo._process(.016)
    Input.action_release("ui_right")
    check(demo.hall.feet.x>start.x and demo.hall.walkable(demo.hall.feet),"walk")
    key.keycode = KEY_ESCAPE
    demo._input(key)
    check(not demo.field and demo.big.visible,"return")

func validate():
    var a = demo.actor
    var tex = demo.stage.get_texture().get_image()
    check(tex.get_pixel(0,0).a==0 and tex.get_pixel(tex.get_width()/2,tex.get_height()/2).a>.9,"alpha")
    check(demo.big.texture==demo.small.texture and demo.stage.own_world_3d,"shared projection")
    for config in 8:
        a.mechanical = (config&1)!=0
        a.missing = (config&2)!=0
        a.staff = (config&4)!=0
        a.equip()
        check(a.model.left_sets[int(a.mechanical)][1].visible and not a.model.left_sets[int(not a.mechanical)][1].visible,"arm")
        for j in 3: check(a.anchors["rl"+str(j)].visible!=a.missing,"leg")
        for i in 180:
            a.yaw = i*TAU/180
            a.pitch = .7*sin(i*.11)
            if i%38==0: a.impact = 0.
            a.animate_pose(1./30.,true)
            var t = a.pose_global[a.find_bone("grip")]
            if a.staff:
                grip_error = maxf(grip_error,(t*(Vector3.UP*.378)-a.joints.la2).length())
            for p in [t*(Vector3.UP*(1.71 if a.staff else 1.06)),
                a.pose_global[a.find_bone("head")]*Vector3(0,.83,-.39)]:
                var world = a.transform*p
                var y = world.y-.07*world.z
                max_height = maxf(y,max_height)
                min_height = minf(y,min_height)
                max_width = maxf(max_width,absf(world.x))
            for limb in ["la","ra","ll","rl"]:
                var l = a.ARM if limb.ends_with("a") else a.LEG
                for j in 2:
                    var d = a.joints[limb+str(j)].distance_to(a.joints[limb+str(j+1)])
                    check(absf(d-l)<.0001,"bone length")
    print("1440 poses, grip error = ",grip_error," projected extremes x = ",max_width," y = ",min_height," / ",max_height)
    check(grip_error<.001,"staff contact")
    check(max_height<3.54 and min_height>-.62 and max_width<2.60,"camera clipping")

func movie():
    var dir = "res://.godot/projection_frames/"
    DirAccess.make_dir_recursive_absolute(dir)
    for i in 360:
        var t = i/30.
        match i:
            40,110: demo.command(0)
            66: demo.command(4)
            94: demo.command(3)
            125: demo.command(2)
            178: demo.command(3)
            210: demo.command(1)
            259:
                demo.command(5)
                demo.hall.feet = Vector2(600,521)
                demo.command(4)
            295: demo.command(1)
            325: demo.command(2)
        if i<259:
            demo.goal_yaw = .75-2.02*smoothstep(0.,1.4,t)+2.02*smoothstep(1.9,3.9,t)
            if i>=135: demo.goal_yaw = .75+sin((t-4.5)*2.1)*.68
            demo.goal_pitch = .23*sin(t*3.)
        else:
            demo.goal_yaw = 1.16
            demo.goal_pitch = 0.
            demo.hall.feet.x += 1.5 if i<295 else 3.3
        demo._process(1./30.)
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png(dir+"%03d.png"%i)
func _initialize(): call_deferred("run")

func snap(id):
    await RenderingServer.frame_post_draw
    var frame = root.get_texture().get_image()
    frame.save_png(DIR+id+".png")

func run():
    demo = Studio.new()
    root.add_child(demo)
    demo.set_process(false)
    demo.set_process_input(false)
    demo.show_fps = false
    demo._process(.01)
    await process_frame
    if "--bench" in OS.get_cmdline_user_args():
        demo.command(2)
        demo.command(4)
        demo.show_fps = true
        for mode in ["studio","hall"]:
            for i in 60:
                demo._process(1./60.)
                await RenderingServer.frame_post_draw
            var start = Time.get_ticks_usec()
            var frames = 0
            while Time.get_ticks_usec()-start<4000000:
                demo.goal_yaw = 1.35*sin(frames*.029)
                demo._process(1./60.)
                await RenderingServer.frame_post_draw
                frames += 1
            print(mode," measured fps = ",frames*1e6/(Time.get_ticks_usec()-start))
            demo.command(5)
            demo.command(4)
        quit()
        return
    if "--movie" in OS.get_cmdline_user_args():
        await movie()
        quit()
        return
    await snap("bench")
    demo.command(0)
    demo.command(2)
    demo.goal_yaw = 1.12
    demo.goal_pitch = .14
    demo._process(.7)
    await snap("staff")
    demo.command(1)
    demo.command(4)
    demo.goal_yaw = .94
    demo.goal_pitch = -.24
    demo._process(.58)
    await snap("balance")
    demo.command(5)
    demo._process(.18)
    await snap("hall")
    demo.command(5)
    controls()
    validate()
    print("Failures = ",failures)
    quit(int(failures>0))
