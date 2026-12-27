extends SceneTree
## Sample continuous movement, independent of render frame rate.
const Lab = preload("res://lab.gd")
const Doll = preload("res://doll.gd")
const Motion = preload("res://motion.gd")
const SAMPLES = 240
var failed := 0
var drift := 0.
var fastest_jump := 0.
var worst_head := 0.
var fastest_wrist := 0.
var lab
var actor

func _initialize():
    call_deferred("test")

func check(ok,why):
    if not ok:
        if failed<6: push_error(why)
        failed+=1

func cycle(a,facing):
    actor.action=a
    actor.facing=facing
    var side=1 if facing==0 else -1
    var stride=Motion.TRAVEL_SPEED[a]*Doll.DURATIONS[a]/Motion.FIELD_RATE[a]/Motion.FIELD_SCALE
    var logged={}
    var start={}
    var velocity={}
    var last={}
    for n in SAMPLES+1:
        actor.phase=n/float(SAMPLES)
        actor.pose()
        var center=actor.to_local(actor.bones.head.to_global(Vector2(0,-58)))
        worst_head=maxf(worst_head,absf(center.x-actor.point("body").x))
        for id in actor.bones:
            var p=actor.point(id)
            if n==0: start[id]=p
            if n==SAMPLES: check(start[id].distance_to(p)<.002,"cycle seam "+id)
            if n>0:
                var v=(p-last[id])*SAMPLES/Doll.DURATIONS[a]
                if n>1:
                    fastest_jump=maxf(fastest_jump,(v-velocity[id]).length())
                velocity[id]=v
            last[id]=p
        if a==0: continue
        for k in [2,3]:
            var id=Doll.KEYS[k]+"2"
            var u=fposmod(actor.phase+Motion.SUPPORT[a]*.5+(.0 if actor.near_side(k) else .5),1.)
            if u>Motion.SUPPORT[a]:
                logged.erase(id)
                continue
            var contact=actor.point(id)+Vector2(stride*actor.phase*side,0)
            if not logged.has(id): logged[id]=contact
            drift=maxf(drift,contact.distance_to(logged[id]))
            check(absf(actor.absolute_angle(id))<.001,"heel not grounded")

func test():
    lab=Lab.new()
    root.add_child(lab)
    lab.set_process(false)
    actor=lab.doll
    actor.weapon=1
    for facing in 2:
        for a in 3:
            cycle(a,facing)
        for a in [3,4,5,7,8,9,10,11]:
            actor.action=a
            var last_grip=Vector2.ZERO
            var planted=Vector2.ZERO
            var key="rl2" if actor.near_side(2) else "ll2"
            for n in SAMPLES+1:
                actor.phase=n/float(SAMPLES)
                actor.pose()
                if n==0: planted=actor.point(key)
                drift=maxf(drift,planted.distance_to(actor.point(key)))
                if n>0: fastest_wrist=maxf(fastest_wrist,last_grip.distance_to(actor.point("grip")))
                last_grip=actor.point("grip")
    check(drift<.003,"support foot slide")
    check(worst_head<13.,"head moves too far past waist")
    check(fastest_jump<130.,"sudden limb velocity change")
    check(fastest_wrist<14.,"discontinuous grip")
    for a in [0,1,2,1,0,3,4,5,0,7,8,9,10,11]:
        var old_phase=actor.phase
        var was=actor.action
        var start=actor.point("ra2")
        lab.animate(a)
        if was in [1,2] and a in [1,2]: check(actor.phase==old_phase,"lost stride")
        actor.pose(0.)
        check(start.distance_to(actor.point("ra2"))<.002,"transition discontinuity")
        for i in 12:
            lab._process(1./60.)
            for k in 4:
                for j in 2:
                    var id=Doll.KEYS[k]
                    var length_now=actor.point(id+str(j)).distance_to(actor.point(id+str(j+1)))
                    check(absf(length_now-actor.chain_data(k).lengths[j])<.002,"length during blend")
        check(lab.blend_time==0.,"unfinished transition")
    print("Motion errors: ",failed," | planted drift: ",drift," | head offset: ",worst_head," | velocity delta: ",fastest_jump," | grip step: ",fastest_wrist)
    quit(int(failed>0))
