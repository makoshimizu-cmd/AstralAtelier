extends RefCounted
## Periodic motion in rig space. Fractional phases also support exact timeline scrubbing.
const FIELD_SCALE = .23
const TRAVEL_SPEED = [0.,84.,202.]
const FIELD_RATE = [1.,1.9,2.,1.9,1.9,1.9,1.,1.9,1.9,1.6,1.9,1.9]
const SUPPORT = [0.,.58,.34]

static func pulse(x:float, start:float, peak:float, release:float, end:float) -> float:
    return smoothstep(start,peak,x)*(1.-smoothstep(release,end,x))

# One contact interval per foot. Travel cancels root movement in the support phase.
# The cubic swing meets the same horizontal velocity at liftoff and touchdown.
static func step(phase:float, action:int, near_leg:bool, duration:float) -> Vector3:
    var run = action==2
    var stance = SUPPORT[action]
    var cycle = duration/FIELD_RATE[action]
    var stride = TRAVEL_SPEED[action]*cycle/FIELD_SCALE
    var u = fposmod(phase + stance*.5 + (0. if near_leg else .5),1.)
    var swing = clampf((u-stance)/(1.-stance),0.,1.)
    var travel = stride*(stance*.5-u+smoothstep(0.,1.,swing))
    var arc = sin(PI*swing)
    var lift = arc*arc*(1.+.27*cos(PI*swing))
    var pitch = lift*((.84 if run else .49)*cos(PI*swing)+(.32 if run else .11))
    return Vector3(travel,lift*(62. if run else 27.),pitch)

# Design the arm swing in shoulder/elbow angles to keep a soft bend even on
# the backstroke, then hand the endpoint to the same two-bone solver as dragging.
static func arm(t:float, plane:int, side:int, run:bool, lengths:Array) -> Vector3:
    var swing = plane*sin(t-.14)
    var delayed = plane*sin(t-.46)
    var upper = (.56+.97*swing) if run else (.43+.51*swing)
    var bend = (1.57-.23*delayed) if run else (.83-.29*delayed)
    var forearm = upper-bend
    var v = Vector2.DOWN.rotated(upper)*lengths[0] + Vector2.DOWN.rotated(forearm)*lengths[1]
    var wrist = forearm*(.78 if run else .47)+.08*plane*sin(t-.85)
    return Vector3(v.x*side,v.y,wrist*side)

# Arc controlled by attack progress, with continuous velocity at the keys.
static func strike(rest:Vector2, phase:float, near_arm:bool, side:int) -> Vector2:
    var raised = Vector2(-101,7) if near_arm else Vector2(-34,85)
    var extended = Vector2(111,29)
    var v:Vector2
    if phase<.22:
        v = rest.lerp(raised*Vector2(side,1),smoothstep(0.,.22,phase))
    elif phase<.45:
        var p = smoothstep(.22,.45,phase)
        var radius = lerpf(raised.length(),extended.length(),p)
        var angle = lerpf(raised.angle(),extended.angle()+TAU,p)
        if near_arm:
            v = Vector2.from_angle(angle)*radius
        else:
            v = raised.lerp(extended,p) - Vector2(0,25*sin(p*PI))
        v.x *= side
    else:
        var p = smoothstep(.49,.96,phase)
        v = (extended*Vector2(side,1)).lerp(rest,p) + Vector2(0,14*sin(p*PI))
    return v

# Shared keyed arm path for the added strikes. Revolved swings sweep through
# the full circle; direct swings take the short way for rising cuts.
static func swing(rest:Vector2, phase:float, raised:Vector2, extended:Vector2, side:int, windup_end:float, hit_end:float, recover_start:float, recover_end:float, revolve:bool, lift:float=0.) -> Vector2:
    var v:Vector2
    if phase<windup_end:
        v = rest.lerp(raised*Vector2(side,1),smoothstep(0.,windup_end,phase))
    elif phase<hit_end:
        var p = smoothstep(windup_end,hit_end,phase)
        var radius = lerpf(raised.length(),extended.length(),p)
        var a0 = raised.angle()
        var a1 = extended.angle()
        if revolve:
            a1 = a0+fposmod(a1-a0,TAU)
        v = Vector2.from_angle(lerpf(a0,a1,p))*radius
        v.x *= side
    else:
        var p = smoothstep(recover_start,recover_end,phase)
        v = (extended*Vector2(side,1)).lerp(rest,p) + Vector2(0,lift*sin(p*PI))
    return v

# One cycle moves the avatar by this distance in local rig space.
static func stride(action:int, duration:float, factor:float) -> float:
    return TRAVEL_SPEED[action]*duration*factor/(FIELD_RATE[action]*FIELD_SCALE)

# The support moves backwards exactly as far as the root travels. The free
# return eases into that same velocity on both ends of the loop.
static func contact(phase:float, stance:float, travel:float) -> Vector2:
    var u = fposmod(phase+stance*.5,1.)
    var swing = clampf((u-stance)/(1.-stance),0.,1.)
    return Vector2(travel*(stance*.5-u+smoothstep(0.,1.,swing)),sin(PI*swing)**2)

const PALM_STANCE = .62
const HOP_STANCE = .48
static func crawl_hand(phase:float, arm:int, fast:bool, paired:bool, travel:float) -> Vector2:
    var path = contact(phase+(.5*arm if paired else 0.),PALM_STANCE,travel)
    return Vector2(path.x,path.y*(29. if fast else 20.))
