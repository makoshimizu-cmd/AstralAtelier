extends SceneTree
## Offline playback through the actual workshop inputs; no warps between spaces.
var lab
var errors=0
func _initialize(): call_deferred("run")
func key(code,down):
    var event=InputEventKey.new()
    event.keycode=code
    event.pressed=down
    if code in [KEY_SHIFT,KEY_W,KEY_S]: Input.parse_input_event(event)
    else: root.push_input(event,true)

func run():
    lab=preload("res://lab.gd").new()
    root.add_child(lab)
    lab.set_process(false)
    var movie="video" in OS.get_cmdline_user_args()
    if movie: DirAccess.make_dir_recursive_absolute("res://.godot/world/film")
    await process_frame
    key(KEY_M,true)
    await process_frame
    key(KEY_M,false)
    if not lab.exploring:
        push_error("city shortcut")
        quit(1)
        return
    lab.city.begin(530187)
    for n in 216:
        match n:
            12: key(KEY_SHIFT,true); key(KEY_W,true)
            92: key(KEY_W,false); key(KEY_SHIFT,false)
            98: key(KEY_E,true)
            99: key(KEY_E,false)
            109: key(KEY_TAB,true)
            110: key(KEY_TAB,false)
            123: key(KEY_SHIFT,true); key(KEY_S,true)
            203: key(KEY_SHIFT,false); key(KEY_S,false)
        await process_frame
        if movie:
            # Refresh held keys in case focus changes during offline capture.
            key(KEY_SHIFT,(n>=12 and n<92) or (n>=123 and n<203))
            key(KEY_W,n>=12 and n<92)
            key(KEY_S,n>=123 and n<203)
            Input.flush_buffered_events()
        lab._process(1./24.)
        if movie:
            await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_png("res://.godot/world/film/%03d.png"%n)
    print("Transitions: ",lab.city.district.door_event,"  searches: ",lab.city.found,"  return error: ",lab.city.feet.distance_to(lab.city.Model.START))
    if lab.city.district.door_event!=2 or lab.city.found!=1 or lab.city.feet.distance_to(lab.city.Model.START)>1.: errors+=1
    key(KEY_ESCAPE,true)
    await process_frame
    if lab.field: errors+=1
    quit(int(errors>0))
