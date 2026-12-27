extends SceneTree
## Deterministic regression for combined losses, ground contacts and portrait fit.
const Doll = preload("res://doll.gd")
const Motion = preload("res://motion.gd")
var actor
var errors := 0
var samples := 0
var drift := 0.
var contacts := 0
var min_overlap := 999

func _initialize():
    call_deferred("test")

func check(ok, tag):
    if not ok:
        if errors<8:
            push_error("%s  lost=%s action=%d phase=%.3f facing=%d" % [tag, actor.lost, actor.action, actor.phase, actor.facing])
        errors += 1

func check_support(arm, stride, side, planted):
    var id = Doll.KEYS[arm]+"2"
    var near = actor.near_side(arm)
    var paired = not actor.lost[0] and not actor.lost[1]
    var u = fposmod(actor.phase+Motion.PALM_STANCE*.5+(.5*arm if paired else 0.),1.)
    if actor.action!=0 and u>Motion.PALM_STANCE:
        planted.erase(id)
        return
    var p = actor.point(id)
    check(absf(p.y-(173. if near else 168.))<.01,"palm height")
    check(absf(wrapf(actor.absolute_angle(id)+side*1.02,-PI,PI))<.001,"palm pitch")
    var ground = p+Vector2(actor.phase*stride*side,0)
    if not planted.has(id): planted[id]=ground
    drift = maxf(drift,ground.distance_to(planted[id]))
    contacts += 1

func sample_action(a):
    actor.action=a
    var side = 1 if actor.facing==0 else -1
    var stride = Motion.stride(a,Doll.DURATIONS[a],actor.move_speed_factor(a)) if a in [1,2] else 0.
    var steps = 80 if a<=2 else 16
    var start = {}
    var planted = {}
    for n in steps+1:
        actor.phase=n/float(steps)
        actor.pose()
        samples+=1
        for id in actor.bones:
            var p=actor.point(id)
            check(p.is_finite(),"nonfinite "+id)
            if a<=2:
                if n==0: start[id]=p
                if n==steps: check(p.distance_to(start[id])<.002,"loop "+id)
        for k in 4:
            var key = Doll.KEYS[k]
            for j in 3:
                var piece=actor.layers[key+str(j)+"Skin"]
                check(piece.visible!=actor.lost[k],"visibility "+key)
            if actor.lost[k]: continue
            if k<2 and ((actor.legs_gone() and a<=2) or (actor.leg_one() and a==1)):
                check_support(k,stride,side,planted)
            if k>=2 and actor.leg_one():
                if a==1: check(actor.point(key+"1").y<=171.01,"drag knee")
                if a==2 and fposmod(actor.phase+Motion.HOP_STANCE*.5,1.)<=Motion.HOP_STANCE:
                    var foot=actor.point(key+"2")
                    check(absf(foot.y-170.)<.01,"hop height")
                    var world=foot.x+stride*side*actor.phase
                    if n==0: planted[key]=world
                    if actor.phase<.5: drift=maxf(drift,absf(world-planted[key]))
        check(actor.layers.tool.visible==actor.has_weapon(),"tool owner")
        if actor.has_weapon() and (actor.leg_one() or actor.legs_gone()):
            var h = actor.skin.frame("blade" if actor.weapon==1 else "staff",actor.modules[3][2]).position.y
            var tip = actor.to_local(actor.bones.grip.to_global(Vector2(0,h)))
            check(tip.y<=191.01,"weapon tip")
        if a==6 and n==0:
            if actor.legs_gone(): check(absf(actor.point("pelvis").y-133.)<.01,"prone fall entry")
            elif actor.leg_one(): check(absf(actor.point("pelvis").y-78.)<.01,"hop fall entry")

func opaque(layer, atlas, world):
    var texel = layer.to_local(world)-layer.offset
    var region = layer.texture.region
    if not Rect2(Vector2.ZERO,region.size).has_point(texel): return false
    return atlas.get_pixelv(Vector2i(region.position+texel)).a>.5

func check_collars():
    var atlases = []
    for sheet in actor.skin.SHEETS:
        atlases.append(load("res://art/origins/"+sheet+".png").get_image())
    actor.lost=[false,false,false,false]
    for head in 3:
        actor.modules[0]=head
        for torso in 3:
            actor.modules[1]=torso
            for size in [65,Doll.DEFAULT_HEAD,105]:
                actor.head_percent=size
                for f in 2:
                    actor.facing=f
                    for a in 3:
                        actor.action=a
                        for n in 8:
                            actor.phase=n/8.
                            actor.pose()
                            var overlap=0
                            for x in range(-16,17,2):
                                for y in range(-22,5,2):
                                    var p=actor.bones.neck.to_global(Vector2(x,y))
                                    if opaque(actor.layers.coat,atlases[torso],p) and opaque(actor.layers.portrait,atlases[head],p):
                                        overlap+=1
                            min_overlap=mini(min_overlap,overlap)
                            check(overlap>=12,"collar overlap %d/%d size %d count %d"%[head,torso,size,overlap])

func test():
    actor=Doll.new()
    root.add_child(actor)
    actor.weapon=1
    actor.pose()
    for mask in 16:
        actor.lost=[(mask&1)!=0,(mask&2)!=0,(mask&4)!=0,(mask&8)!=0]
        check(actor.attack_hand()==(-1 if actor.arms_gone() else 1 if actor.lost[0] else 0),"striking arm")
        if actor.arms_gone(): check(actor.action_label(11)=="叼取","pickup label")
        for f in 2:
            actor.facing=f
            actor.weapon=1+f
            for a in Doll.ACTIONS.size():
                sample_action(a)
    check(drift<.01,"stance drift")
    check_collars()
    print("Limb samples: ",samples," | planted palms: ",contacts," | drift: ",drift," | min collar overlap: ",min_overlap," | errors: ",errors)
    quit(int(errors>0))
