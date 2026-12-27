extends SceneTree

const Lab = preload("res://lab.gd")
const Doll = preload("res://doll.gd")
var lab
var actor
var samples = 0
var worst = 0.0
var failures := 0

func _initialize():
    call_deferred("test")

func verify(ok,label):
    if not ok:
        failures+=1
        if failures<8: push_error(label)

func check_pose():
    actor.pose()
    samples+=1
    for id in actor.bones:
        verify(actor.point(id).is_finite(),id+" finite")
    for k in 4:
        var key = Doll.KEYS[k]
        var spec = actor.chain_data(k)
        for j in 2:
            var len_now = actor.point(key+str(j)).distance_to(actor.point(key+str(j+1)))
            worst = max(worst,absf(len_now-spec.lengths[j]))
        verify(absf(rad_to_deg(actor.bones[key+"1"].rotation))<=spec.bend[1]+.002,"angle")
        for j in 3:
            var piece = actor.layers[key+str(j)+"Skin"]
            verify(piece.visible and piece.texture!=null,"hidden limb")
            var m=actor.modules[k+3][j]
            if actor.skin.classic:
                verify(piece.texture.resource_path.ends_with("%s_%d.svg"%[spec.parts[j],m]),"wrong limb")
            else:
                var expected = spec.parts[j]
                var near_arm = k%2==actor.facing
                if expected=="hand":
                    var picking = actor.action==11 and k==actor.pick_hand() and actor.phase>.30 and actor.phase<.66
                    var closed = (actor.has_weapon() and (k==0 or actor.weapon==2)) or (actor.action in [3,7,8] and k==actor.attack_hand()) or (actor.action==9 and k==actor.attack_hand()) or actor.action==2 or picking
                    expected = ("hold" if near_arm else "grasp") if closed else ("hand" if near_arm else "palm")
                elif not near_arm and expected in ["upper","lower","foot"]:
                    expected += "_inner"
                verify(piece.texture is AtlasTexture and piece.texture.resource_name==actor.skin.SHEETS[m]+"/"+expected,"limb assignment")
                verify(piece.texture==actor.skin.texture(expected,m),"wrong region")
            verify(actor.layers[key+str(j)+"Joint"].visible==(actor.connector!=4),"cover mismatch")
    if actor.has_weapon() and not actor.skin.classic:
        var weapon = "blade" if actor.weapon==1 else "staff"
        verify(actor.layers.tool.texture==actor.skin.texture(weapon,actor.modules[3][2]),"weapon art")
        verify(actor.layers.tool.z_index<actor.layers.ra2Skin.z_index,"weapon layer")
        verify(actor.layers.tool.get_parent()==actor.bones.grip and actor.bones.grip.get_parent()==actor.bones.ra2,"grip owner")
    verify(actor.layers.get("tool")==null or actor.layers.tool.visible==actor.has_weapon(),"weapon")

func check_maimed(cfg):
    actor.lost = cfg.duplicate()
    actor.targets.clear()
    actor.bend_flip.clear()
    actor.weapon = 1
    for a in Doll.ACTIONS.size():
        verify(actor.action_label(a)!="","action label")
        actor.action = a
        for f in [0.,.25,.5,.75]:
            actor.phase = f
            actor.facing = 0
            actor.pose()
            for id in actor.bones:
                verify(actor.point(id).is_finite(),"maimed finite "+id)
            for k in 4:
                var key = Doll.KEYS[k]
                var spec = actor.chain_data(k)
                if not cfg[k]:
                    for j in 2:
                        var len_now = actor.point(key+str(j)).distance_to(actor.point(key+str(j+1)))
                        verify(absf(len_now-spec.lengths[j])<.002,"maimed limb length a="+str(a)+" k="+str(k))
                for j in 3:
                    var piece = actor.layers.get(key+str(j)+"Skin")
                    if cfg[k]:
                        verify(piece==null or not piece.visible,"lost limb visible k="+str(k)+" a="+str(a))
                    else:
                        verify(piece!=null and piece.visible and piece.texture!=null,"present limb hidden k="+str(k)+" a="+str(a))
            var tool = actor.layers.get("tool")
            if cfg[0]:
                verify(tool==null or not tool.visible,"lost arm weapon visible a="+str(a))
            else:
                verify(tool!=null and tool.visible,"weapon hidden a="+str(a))
            var snap = {}
            for id in actor.bones:
                snap[id] = actor.point(id)
            actor.pose()
            for id in actor.bones:
                verify(actor.point(id).distance_to(snap[id])<.001,"maimed pose drift "+id)
    actor.lost = [false,false,false,false]

func test():
    seed(106)
    lab = Lab.new()
    root.add_child(lab)
    await process_frame
    lab.set_process(false)
    actor = lab.doll
    verify(actor.bones.size()==20 and actor.skeleton.get_bone_count()==20,"bone hierarchy")
    for m in 3:
        for piece in actor.skin.PARTS+actor.skin.VARIANTS.keys()+["blade","staff"]:
            var sprite = actor.skin.texture(piece,m)
            verify(sprite is AtlasTexture and sprite.atlas!=null,"atlas loading")
            verify(Rect2(Vector2.ZERO,sprite.atlas.get_size()).encloses(sprite.region),"bounds")
    for n in 24:
        actor.head_percent = [65,75,80,105][n%4]
        lab.command("mix")
        actor.connector = n%5
        actor.weapon = n%3
        actor.spread = 1. if n%7==1 else 0.
        for a in Doll.ACTIONS.size():
            actor.action=a
            for f in 12:
                actor.phase=f/12.
                actor.facing=0
                check_pose()
                var right = {}
                for id in actor.bones:
                    right[id]=actor.point(id)
                actor.facing=1
                check_pose()
                for id in actor.bones:
                    if id=="grip": continue
                    var other = id
                    if id.left(2) in Doll.KEYS:
                        if a in [3,7,8,9,10,11] and id[1]=="a": continue # right-handed actions
                        other = ("l" if id[0]=="r" else "r")+id.substr(1)
                    verify((actor.point(id)-right[other]*Vector2(-1,1)).length()<.002,"mirror "+id+" a="+str(a))
                verify(actor.layers.la2Skin.z_index>actor.layers.ra2Skin.z_index,"left side depth")
    lab.command("reset")
    actor.spread=0.
    lab.command("slot3")
    lab.command("part2")
    lab.command("mat2")
    verify(actor.modules[3]==[0,2,0] and actor.modules[4]==[0,0,0],"part assignment")
    var data = {"format":1,"parts":actor.modules.duplicate(true),"joint":2,"weapon":1}
    lab.command("reset")
    verify(lab.apply_record(JSON.parse_string(JSON.stringify(data))) and actor.modules==data.parts,"round trip")
    verify(not actor.lost[0] and not actor.lost[1] and not actor.lost[2] and not actor.lost[3],"old save has intact limbs")
    verify(actor.skin.classic,"legacy save")
    check_pose()
    data.format=2
    data["lost"] = [false,false,true,true]
    verify(lab.apply_record(JSON.parse_string(JSON.stringify(data))) and not actor.skin.classic and actor.lost[2] and actor.lost[3],"origins save")
    verify(actor.action_label(1)=="爬行" and actor.action_label(0)=="伏地","legless labels")
    actor.lost = [false,false,false,false]
    data.erase("lost")
    data.parts[3][1] = 55
    verify(not lab.apply_record(data) and actor.modules[3][1]==2,"invalid save")
    for cfg in [[false,false,false,false],[true,false,false,false],[false,true,false,false],[true,true,false,false],[false,false,true,false],[false,false,false,true],[false,false,true,true],[true,true,true,true],[true,false,true,true],[false,true,true,false]]:
        check_maimed(cfg)
    actor.spread = 0.
    for k in 4:
        actor.pose()
        var key = Doll.KEYS[k]
        var origin = actor.point(key+"0")
        var target = origin+Vector2(81,64)
        actor.targets[k]=target
        check_pose()
        verify(target.distance_to(actor.point(key+"2"))<.002,"IK target")
        actor.targets[k]=origin
        check_pose()
        actor.targets[k]=origin+Vector2(900,300)
        check_pose()
    lab.command("play")
    verify(actor.targets.is_empty(),"release IK")
    lab.command("field")
    lab.move_avatar(.01)
    verify(lab.field and actor.scale.x<.25,"field mode")
    lab.command("field")
    verify(not lab.field and actor.modules[3][1]==2,"exit field")
    actor.reset_tunes()
    actor.action=0
    actor.phase=0.
    actor.pose()
    actor.bone_set("rl0","len",1.25)
    actor.pose()
    verify(absf(actor.point("rl0").distance_to(actor.point("rl1"))-actor.chain_data(2).lengths[0]*1.25)<.002,"tuned bone length")
    actor.reset_tunes()
    actor.part_set("head","offx",12)
    actor.pose()
    verify(absf(actor.layers.portrait.position.x-12.)<.001,"part tune offset")
    actor.reset_tunes()
    verify(worst<.002,"bone drift")
    print("Samples = ",samples,", max length error px = ",worst,", failures = ",failures)
    quit(1 if failures else 0)
