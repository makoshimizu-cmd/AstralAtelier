extends Node2D
## Positive Y is the longitudinal axis of each cutout. All IK math is in rig space.
const Forms=preload("res://forms.gd")
const Motion = preload("res://motion.gd")
const ACTIONS = ["待机", "行走", "奔跑", "挥击", "闪避", "受击", "倒下", "连斩", "重击", "格挡", "施法", "拾取"]
const DURATIONS = [3.6, 1.1, 0.68, 1.25, 0.95, 0.94, 2.3, 1.15, 1.55, 1.6, 1.8, 1.05]
const DIRECTIONS = ["朝右", "朝左"]
const KEYS = ["ra", "la", "rl", "ll"]
const PART_KEYS = ["head","torso","hip","neck","core","hair-1","hair1","tool","ra0","ra1","ra2","la0","la1","la2","rl0","rl1","rl2","ll0","ll1","ll2"]
const BONE_IDS = ["pelvis","body","neck","head","core","hair-1","hair1","ra0","ra1","ra2","la0","la1","la2","rl0","rl1","rl2","ll0","ll1","ll2","grip"]
const LIMB_BONES = ["ra0","ra1","ra2","la0","la1","la2","rl0","rl1","rl2","ll0","ll1","ll2"]
const PART_SCHEMA = {"offx":0.0,"offy":0.0,"rot":0.0,"sx":1.0,"sy":1.0,"z":0.0}
const BONE_SCHEMA = {"offx":0.0,"offy":0.0,"rot":0.0,"scale":1.0,"len":1.0}
var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rig.json"))
var atlas_filter := ShaderMaterial.new()
var skeleton := Skeleton2D.new()
var bones := {}
var rest_pos := {}
var rest_rot := {}
var layers := {}
var part_tune := {}
var bone_tune := {}
var limp=[false,false,false,false]
var lost := [false, false, false, false]
var highlight_bone := ""
var highlight_part := ""
var skin = preload("res://skin.gd").new(spec)
var modules = [0,0,0,[0,0,0],[0,0,0],[0,0,0],[0,0,0]]
const DEFAULT_HEAD = 80
var head_percent := DEFAULT_HEAD
var connector := 0
var weapon := 0
var facing := 0
var action := 0
var phase := 0.0
var spread := 0.0
var show_rig := false
var targets := {}
var bend_flip := {}
var overlay := Node2D.new()
var slash_fx := Node2D.new()
var hit_points := {}
var previous_pose := {}

func _ready():
    atlas_filter.shader = preload("res://origins.gdshader")
    skeleton.name = "Skeleton2D"
    add_child(skeleton)
    bone("pelvis", "", Vector2.ZERO, 48, -PI/2)
    bone("body","pelvis",Vector2(0,-48),85,-PI/2)
    bone("neck","body",Vector2(0,-85),27,-PI/2)
    bone("head","neck",Vector2(0,-27),122,-PI/2)
    bone("core","body",Vector2(0,-56),14)
    for dir in [-1,1]:
        bone("hair"+str(dir),"head",Vector2(77*dir,-50),110)
    for k in 4:
        var chain = chain_data(k)
        var offset = Vector2(chain.start[0]*sign_for(k),chain.start[1])
        var parent = "body" if k < 2 else "pelvis"
        for n in 3:
            var id = KEYS[k]+str(n)
            bone(id,parent,offset,chain.lengths[n])
            parent = id
            offset = Vector2(0,chain.lengths[n])
    bone("grip","ra2",Vector2(0,15),140,-PI/2)
    add_child(slash_fx)
    slash_fx.draw.connect(draw_slash)
    overlay.z_index = 100
    add_child(overlay)
    overlay.draw.connect(draw_rig)
    pose()

func bone(id,parent,offset,length_px,axis=PI/2):
    var b = Bone2D.new()
    b.name = id
    b.set_autocalculate_length_and_angle(false)
    b.set_length(length_px)
    b.set_bone_angle(axis)
    b.position = offset
    b.rest = b.transform
    if parent == "":
        skeleton.add_child(b)
    else:
        bones[parent].add_child(b)
    bones[id] = b
    rest_pos[id] = b.position
    rest_rot[id] = b.rotation

func chain_data(k):
    return spec.chains.arm if k < 2 else spec.chains.leg

func sign_for(k):
    return -1 if k%2 == 0 else 1

# Anatomical slots never swap. A three-quarter turn swaps the visible surfaces.
func near_side(k):
    return k%2 == (0 if skin.classic else facing)

func limb_art(k,n):
    var part = chain_data(k).parts[n]
    if skin.classic: return part
    var outer = near_side(k)
    if part=="hand":
        var picking = action==11 and k==pick_hand() and phase>.30 and phase<.66
        var closed = (has_weapon() and (k==0 or two_handed())) or (action in [3,7,8] and k==attack_hand()) or (action==9 and k==attack_hand()) or (action==2 and not legs_gone()) or picking
        if closed: return "hold" if outer else "grasp"
        return "hand" if outer else "palm"
    if not outer and part in ["upper","lower","foot"]: return part+"_inner"
    return part

# Dismemberment helpers. Limbs are ordered like KEYS: right arm, left arm,
# right leg, left leg.
func legs_gone() -> bool:
    return lost[2] and lost[3]

func leg_one() -> bool:
    return lost[2] != lost[3]

func arms_gone() -> bool:
    return lost[0] and lost[1]

func attack_hand() -> int:
    if lost[0] and lost[1]: return -1
    return 0 if not lost[0] else 1

func pick_hand() -> int:
    if not lost[1]: return 1
    if not lost[0]: return 0
    return -1

func two_handed() -> bool:
    return Forms.hands(weapon)==2

func has_weapon() -> bool:
    if weapon==0 or lost[0]: return false
    if not two_handed(): return true
    # Free both palms during ground support, picking up and manual posing.
    return not lost[1] and not legs_gone() and not (leg_one() and action==1) and action!=11 and not targets.has(0) and not targets.has(1)

func bone_lost(id:String) -> bool:
    if skin.basic() and id.begins_with("hair"): return true
    for k in 4:
        if lost[k] and id.length()==3 and id.begins_with(KEYS[k]): return true
    return id=="grip" and lost[0]

func move_speed_factor(state:int) -> float:
    var legs = int(lost[2])+int(lost[3])
    if legs==2:
        if arms_gone(): return .09 if state==1 else .12
        return (.36 if state==1 else .37)*(.70 if lost[0] or lost[1] else 1.)
    if legs==1: return .38 if state==1 else .54
    if lost[0] and lost[1]: return .94
    return 1.0

func action_label(a:int) -> String:
    if a<0 or a>=ACTIONS.size(): return ""
    if legs_gone():
        if arms_gone():
            return ["残喘","蠕动","挣动","顶撞","翻滚","受击","倒下","连撞","猛撞","蜷缩","核心","叼取"][a]
        return ["伏地","爬行","疾爬","挥击","滚闪","受击","倒下","连斩","重击","护身","施法","拾取"][a]
    if leg_one():
        if arms_gone():
            return ["跪伏","拖行","蹦行","头槌","闪避","受击","倒下","连撞","猛撞","蜷缩","核心","叼取"][a]
        return ["跪伏","拖行","蹦行","挥击","闪避","受击","倒下","连斩","重击","格挡","施法","拾取"][a]
    if arms_gone():
        return ["待机","行走","奔跑","头槌","闪避","受击","倒下","连撞","猛撞","蜷缩","核心","叼取"][a]
    return ACTIONS[a]

# Fine tuning is data only: every entry keeps the same schema and defaults.
func tune_get(store:Dictionary, schema:Dictionary, id:String, field:String):
    if store.has(id): return store[id].get(field, schema[field])
    return schema[field]

func part_get(id:String, field:String):
    return tune_get(part_tune, PART_SCHEMA, id, field)

func part_set(id:String, field:String, value):
    if not part_tune.has(id): part_tune[id] = PART_SCHEMA.duplicate()
    part_tune[id][field] = value

func bone_get(id:String, field:String):
    return tune_get(bone_tune, BONE_SCHEMA, id, field)

func bone_set(id:String, field:String, value):
    if not bone_tune.has(id): bone_tune[id] = BONE_SCHEMA.duplicate()
    bone_tune[id][field] = value

func part_reset(id:String):
    part_tune.erase(id)

func bone_reset(id:String):
    bone_tune.erase(id)

func reset_tunes():
    part_tune.clear()
    bone_tune.clear()

func bone_len(id:String) -> float:
    if id in LIMB_BONES: return float(bone_get(id, "len"))
    return 1.0

func layer_key(id:String) -> String:
    if id.ends_with("Skin"): return id.substr(0, id.length()-4)
    if id.ends_with("Joint"): return id.substr(0, id.length()-5)
    match id:
        "cap", "face", "fringe", "portrait": return "head"
        "coat","shoulder": return "torso"
        "skirt": return "hip"
        "stone", "glow": return "core"
        "neck_skin": return "neck"
        "tail-1", "bow-1": return "hair-1"
        "tail1", "bow1": return "hair1"
    return id

func apply_tunes():
    for id in bones:
        var t = bone_tune.get(id)
        if t == null: continue
        var b = bones[id]
        b.rotation += deg_to_rad(float(t.get("rot", 0.0)))
        b.position += Vector2(float(t.get("offx", 0.0)), float(t.get("offy", 0.0)))
        var sc = float(t.get("scale", 1.0))
        if sc != 1.0: b.scale *= Vector2.ONE*sc

func part_layer(key:String):
    match key:
        "head": return layers.get("portrait") if layers.has("portrait") else layers.get("face")
        "hair-1": return layers.get("tail-1")
        "hair1": return layers.get("tail1")
        "core": return layers.get("stone")
        "torso": return layers.get("coat")
        "hip": return layers.get("skirt")
        "neck": return layers.get("neck_skin")
        "tool": return layers.get("tool")
    return layers.get(key+"Skin")


func limb_flip(k,n):
    var side = 1 if facing==0 else -1
    if skin.classic:
        if n==2 and k<2: return sign_for(k)
        return side if n==2 else 1
    if k<2 and n==2 and limb_art(k,n)=="hand": return -side
    if n==2 or k<2: return side
    return -sign_for(k)

func point(id):
    return to_local(bones[id].global_position)

func sprite(id,parent,art,m,z,offset=Vector2.ZERO,sx=1.0,sy=1.0):
    if not layers.has(id):
        var s = Sprite2D.new()
        s.name = id
        s.centered = false
        bones[parent].add_child(s)
        layers[id] = s
    var item = layers[id]
    item.texture = skin.texture(art,m)
    var rect = skin.frame(art,m)
    var unit = rect.size/item.texture.get_size()
    var atlas = item.texture is AtlasTexture
    item.material = atlas_filter if atlas else null
    item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if atlas or scale.x < .6 else CanvasItem.TEXTURE_FILTER_LINEAR
    item.offset = rect.position/unit
    var t = part_tune.get(layer_key(id))
    var pos = offset
    var spin = 0.0
    var gx = 1.0
    var gy = 1.0
    var dz = 0
    if t != null:
        pos += Vector2(float(t.get("offx", 0.0)), float(t.get("offy", 0.0)))
        spin = deg_to_rad(float(t.get("rot", 0.0)))
        gx = float(t.get("sx", 1.0))
        gy = float(t.get("sy", 1.0))
        dz = int(round(float(t.get("z", 0.0))))
    item.scale = Vector2(sx*gx, sy*gy)*unit
    item.position = pos
    item.rotation = spin
    item.z_index = z+dz
    item.visible = true
    return item

# Analytic two-link solver. Clamp radial reach via joint angle, preserving both lengths.
static func solve(v:Vector2, a:float,b:float,sign_bend:float,limits:Array):
    var c = clampf((v.length_squared()-a*a-b*b)/(2*a*b),-1,1)
    var bend = sign_bend*clampf(acos(c),deg_to_rad(limits[0]),deg_to_rad(limits[1]))
    var angle = v.angle()-PI/2-atan2(b*sin(bend),a+b*cos(bend))
    return Vector2(angle,bend)

func absolute_angle(id):
    return bones[id].global_rotation-global_rotation

# Blend joint transforms, keeping the local distances to elbow, wrist, knee
# and ankle fixed. Direct sampling and timeline scrubbing are history-free.
func capture_pose():
    previous_pose.clear()
    for id in bones:
        var b = bones[id]
        previous_pose[id] = [b.position,b.rotation]

func apply_transition(weight:float):
    if weight>=1.:
        previous_pose.clear()
        return
    for id in previous_pose:
        var b = bones[id]
        var pose_from = previous_pose[id]
        if not id.begins_with("hair"):
            b.position = pose_from[0].lerp(b.position,weight)
        b.rotation = lerp_angle(pose_from[1],b.rotation,weight)

func pose(blend:float=1.):
    for layer in layers.values():
        layer.visible = false
    for id in bones:
        var rb = bones[id]
        rb.position = rest_pos[id]
        rb.rotation = rest_rot[id]
        rb.scale = Vector2.ONE
    var t = phase*TAU
    var lateral = 1 if facing==0 else -1
    var moving = action in [1,2]
    var run = action==2
    var breath = sin(t) if action==0 else 0.
    var wave = sin(t) if moving else 0.
    var bounce = sin(t)
    var bob = .7*breath
    if moving:
        bob = 7.8+15.*(1.-bounce*bounce) if run else 1.8+11.3*bounce*bounce
    var prep = Motion.pulse(phase,.01,.21,.21,.39) if action==3 else 0.
    var slash = Motion.pulse(phase,.215,.431,.46,.87) if action==3 else 0.
    var prep7 = Motion.pulse(phase,.01,.20,.20,.34) if action==7 else 0.
    var slash7 = Motion.pulse(phase,.20,.40,.42,.82) if action==7 else 0.
    var prep8 = Motion.pulse(phase,.02,.36,.36,.44) if action==8 else 0.
    var slash8 = Motion.pulse(phase,.38,.58,.62,.94) if action==8 else 0.
    var guard = Motion.pulse(phase,.0,.12,.86,1.) if action==9 else 0.
    var lift = Motion.pulse(phase,.02,.24,.74,.98) if action==10 else 0.
    var burst = Motion.pulse(phase,.70,.80,.80,.96) if action==10 else 0.
    var down = Motion.pulse(phase,.0,.30,.56,.96) if action==11 else 0.
    var reach = Motion.pulse(phase,.08,.34,.54,.86) if action==11 else 0.
    var dodge = Motion.pulse(phase,.055,.40,.49,.96) if action==4 else 0.
    var hit = Motion.pulse(phase,.0,.16,.17,.72) if action==5 else 0.
    var recoil = Motion.pulse(phase,.50,.73,.73,.98) if action==5 else 0.
    var fall = smoothstep(.17,.63,phase) if action==6 else 0.
    var buckle = Motion.pulse(phase,.04,.31,.32,.67) if action==6 else 0.
    var settle = Motion.pulse(phase,.57,.64,.64,.76) if action==6 else 0.
    var lean = lateral
    var root = bones.pelvis
    var lost_ra = lost[0]
    var lost_la = lost[1]
    var legs_gone = lost[2] and lost[3]
    var leg_one = lost[2] != lost[3]
    var arms_gone = lost_ra and lost_la
    var attack_arm = attack_hand()
    var cast_arm = attack_arm
    var pick_arm = pick_hand()
    var arm_count = int(not lost_ra)+int(not lost_la)
    var dragging = leg_one and action==1
    var prone = legs_gone or dragging
    var travel = Motion.stride(action,DURATIONS[action],move_speed_factor(action)) if moving else 0.
    var single_step = Motion.contact(phase,Motion.HOP_STANCE if run else .68,travel) if moving and leg_one else Vector2.ZERO
    var sway = sin(t-.30)*(2. if run else 2.6) if moving else .9*breath
    var shift = sway+slash*19-prep*10+slash7*15-prep7*8+slash8*24-prep8*17+dodge*40-hit*20+recoil*3-fall*44
    shift += guard*4-lift*1+burst*3+down*3
    var lower = bob+slash*14+prep*4+slash7*10+prep7*3+slash8*16+prep8*6+dodge*46+hit*12+recoil*2+buckle*46+fall*109+settle*6
    lower += guard*11+lift*2+burst*4+down*48
    var std_shift = shift
    var std_lower = lower
    var std_root_rot = lean*(-.022*wave+.007*breath+.04*prep-.043*slash+.035*prep7-.036*slash7+.05*prep8-.052*slash8+fall*1.40+.035*settle)
    std_root_rot += lean*(.025*down-.02*guard+.015*burst)
    var gait = 0.
    if moving:
        gait = (.134 if run else .035) + .017*sin(t-.35) + .014*sin(2*t-.8)
    var torso = gait+.008*breath+.18*slash-.13*prep+.43*dodge-.26*hit+.044*recoil+.17*buckle
    torso += .15*slash7-.11*prep7+.27*slash8-.20*prep8+.07*guard-.09*lift+.12*burst+.34*down
    var head_wind = 0.0
    var head_hit = 0.0
    if arms_gone and action in [3,7,8]:
        head_wind = prep if action==3 else (prep7 if action==7 else prep8)
        head_hit = slash if action==3 else (slash7 if action==7 else slash8)
    # Missing limbs change the base stance: legless puppets crawl low and use
    # the arms as supports, single-leg puppets kneel/drag, armless puppets
    # attack with the head and shoulder.
    var root_rot = std_root_rot
    if prone:
        # The pelvis trails the arms. Keep the shoulders low enough for the
        # shorter (near) arm to meet the floor without stretching either link.
        var pull = (2. if arm_count==2 else 1.)*t
        var surge = sin(pull-.3)*(4. if run else 2.5) if moving else .6*breath
        var pressure = cos(pull)*(.045 if run else .025) if moving else .009*breath
        var exertion = slash+slash7+slash8+guard+burst
        lower = 133.+pressure*45.+breath+2.*exertion+2.*down
        shift = surge+(std_shift-sway)*.42
        root_rot = lean*(.72+pressure+.055*exertion+.12*dodge)
        torso = .62+pressure+.07*exertion-.035*hit+.08*down+.12*dodge
        if action==6:
            lower = lerpf(lower,138.,fall)+settle*3.
            root_rot = lean*lerpf(.72,1.37,fall)
            torso = lerpf(.62,.10,fall)
    elif leg_one:
        lower = 78.+(std_lower-bob)*.32+1.2*breath
        root_rot = std_root_rot+lean*.10
        torso += .07
        if run:
            lower = 78.+6.*cos(t)-single_step.y*44.
            shift = 4.*sin(t)
            root_rot = lean*(.10+.04*cos(t))
            torso = .13+.06*cos(t-.4)
        elif action==6:
            lower = lerpf(78.,109.,fall)+buckle*14.+settle*6.
            root_rot -= lean*.10*fall
            torso -= .07*fall
    if arms_gone:
        if legs_gone:
            # With no palm support the chest rests on the ground, including
            # the first frame of the fall and the recovery from attacks.
            root_rot += lean*.43*(1.-fall)
            torso += .06*(1.-fall)
        if action in [3,7,8]:
            shift += head_hit*(30. if action==8 else 23.)-head_wind*11.
            lower += (head_hit*6.+head_wind*3.)*(.2 if legs_gone else 1.)
            torso += head_hit*.32-head_wind*.20
            root_rot += lean*(.055*head_wind-.11*head_hit)
        elif action==9:
            lower += guard*10.
            torso += guard*.10
            root_rot += lean*.02*guard
        elif action==10:
            torso += -.05*lift+.07*burst
        elif action==11:
            torso += (.05 if legs_gone else .41)*down
        if legs_gone and moving:
            var wr = sin((2. if run else 1.)*t)
            shift += wr*(7. if run else 5.)
            lower += absf(wr)*(3. if run else 2.)
            torso += (.10 if run else .07)*wr
            root_rot += lean*(.07 if run else .05)*wr
        elif legs_gone and action==0:
            torso += .04*sin(t*2.)
            root_rot += lean*.03*sin(t*2.)
    root.position = Vector2(lean*shift, lower)
    root.rotation = root_rot
    bones.body.position = Vector2(0,-48+breath*1.8-spread*11)
    bones.body.rotation = lean*torso
    # Stabilize the gaze in world space. The neck absorbs the torso tilt,
    # while the head follows the pelvis during the actual fall.
    var nod = .012*sin(t-.9) if action==0 else 0.
    if moving:
        nod = (.024 if run else .013)*sin(2*t-.94)+.009*sin(t-.5)
    var gaze = -.040+nod+(.046 if run else .011 if moving else 0.)
    gaze += .058*slash-.031*prep+.05*slash7-.03*prep7+.075*slash8-.05*prep8+.115*dodge-.092*hit+.049*recoil+.12*buckle+.047*settle
    gaze += -.03*guard-.045*lift+.07*burst+.11*down
    if prone:
        gaze -= (.085+(.03 if moving else 0.))*(1.-fall)
    if arms_gone:
        if legs_gone: gaze += .32*(1.-fall)
        if action in [3,7,8]:
            gaze += .16*head_hit-.08*head_wind
        elif action==9:
            gaze += .08*guard
        elif action==10:
            gaze += -.04*lift+.05*burst
        elif action==11:
            gaze += (.18 if legs_gone else .35)*down
    bones.neck.rotation = -.84*bones.body.rotation
    # Seat the underside of the jaw in the collar as the head size changes.
    # Only the origin portraits have a chin about 22 units below their pivot.
    var neck_rise = 31. if skin.classic else 18.+.27*(head_percent-DEFAULT_HEAD)
    bones.head.position = Vector2(-lateral*((3.5 if skin.classic else 4.5)+gait*13.),-neck_rise-spread*36)
    bones.head.scale = Vector2.ONE*spec.head_scale*(head_percent*.01)
    bones.head.rotation = lean*(gaze+fall*1.40)-absolute_angle("neck")
    var h = modules[0]
    var body = modules[1]
    var core = modules[2]
    var blink = int((phase>.47 and phase<.505 and action==0) or hit>.36 or fall>.25 or burst>.35)
    var plain=skin.basic()
    var coat=plain and skin.armor>0
    var turn=lateral if plain else 1.
    sprite("neck_skin","neck","neck",body if skin.classic else [1,1,0][body],5)
    sprite("coat","body","coat" if coat else "chest",skin.armor-1 if coat else body,7,Vector2.ZERO,.96*turn)
    if coat:
        # Only the near shoulder cap sits above the upper arm as it swings.
        sprite("shoulder","body","shoulder",skin.armor-1,12,Vector2.ZERO,.96*turn)
    sprite("skirt","pelvis","skirt" if coat else "hip",skin.armor-1 if coat else body,8 if coat else 6,Vector2.ZERO,.96*turn)
    # The position belongs to the chest socket, the pulse to the selected core.
    var socket = Vector2(9,-56) if skin.classic else [Vector2(0,-57),Vector2(0,-72),Vector2(0,-53)][body]
    if plain: socket=Vector2(19,-70) if body==1 else Vector2(21,-63)
    bones.core.position = Vector2(lateral*(socket.x+74*spread),socket.y-8*spread)
    var pulse = .055*sin(t*2)
    if not skin.classic:
        var beat = pow(maxf(0,sin(4*t)),6)
        pulse = [.115*beat,.022*sin(6*t),.025*sin(t*2)][core]
    var power = (1.0+pulse)*(1-.8*fall)
    if arms_gone and action==10:
        power += (.2*lift+.55*burst)*(1.-fall)
    var stone = sprite("stone","core","core",core,9,Vector2.ZERO,power,power)
    stone.modulate = Color.WHITE.darkened(.8*fall)
    stone.rotation = (t if not skin.classic and core==1 else 0.)+deg_to_rad(float(part_get("core","rot")))
    var glow = sprite("glow","core","aura",core if skin.classic else [1,1,0][core],10,Vector2.ZERO,power*.75,power*.75)
    glow.modulate = Color.WHITE if skin.classic else [Color("ff4864"),Color("ffad55"),Color("4deeff")][core]
    glow.modulate.a = (.65 if skin.classic else .48+2.*pulse)*(1.-fall)
    if coat and spread<.1:
        stone.visible=false
        glow.visible=false
    elif plain:
        glow.modulate.a*=.45
    # One set of cutouts for both facings. Shift the face within the hair silhouette.
    if skin.classic:
        sprite("cap","head","cap",h,-20,Vector2.ZERO,lateral)
        sprite("face","head","face"+str(blink),h,12,Vector2(lateral*16,0),lateral*.89)
        sprite("fringe","head","fringe",h,14,Vector2(lateral*12,-1),lateral*.94)
    else:
        sprite("portrait","head","head",h,14,Vector2.ZERO,lateral)
    # Stagger the ponytails slightly behind acceleration and recovery.
    var trail = .024*sin(t-1.1) if action==0 else 0.
    if moving:
        trail = (.205 if run else .078)+(.084 if run else .046)*sin(2*t-1.37)
    if action==3: trail = .23*Motion.pulse(phase,.27,.5,.5,.84)-.065*Motion.pulse(phase,.68,.82,.82,1.)
    if action==4: trail = .34*Motion.pulse(phase,.13,.51,.56,.99)
    if action==5: trail = -.18*Motion.pulse(phase,.02,.28,.29,.73)+.065*recoil
    if action==6: trail = -.52*fall+.16*buckle
    if action==7: trail = .22*Motion.pulse(phase,.24,.46,.50,.86)-.06*Motion.pulse(phase,.68,.82,.86,1.)
    if action==8: trail = .30*Motion.pulse(phase,.42,.61,.65,.94)-.08*Motion.pulse(phase,.74,.88,.92,1.)
    if action==9: trail = -.05*guard+.02*guard*sin(2*t)
    if action==10: trail = .12*lift+.24*burst-.06*Motion.pulse(phase,.0,.1,.1,.3)
    if action==11: trail = .08*down-.06*Motion.pulse(phase,.55,.68,.70,.95)
    for s in [-1,1]:
        var id = "hair"+str(s)
        var d = lateral*s
        bones[id].position = Vector2(75*d-6*lateral,-62) if skin.classic else Vector2(68*d-5*lateral,-69)
        var flutter = .032*sin(t-1.) if moving or action==0 else 0.
        bones[id].rotation = d*(-.08+flutter)+lean*trail
        if not plain: sprite("tail"+str(s),id,"tail",h,-21,Vector2.ZERO,d*.91,.94)
        if skin.classic: sprite("bow"+str(s),id,"bow",h,16 if s<0 else 10,Vector2.ZERO,d)

    for k in 4:
        if lost[k] and not limp[k]: continue
        var arm = k<2
        var chain = chain_data(k)
        var key = KEYS[k]
        var s = sign_for(k)
        var d = s*lateral if skin.classic else s
        var near_limb = near_side(k)
        var parent = "body" if arm else "pelvis"
        var a = bones[key+"0"]
        var b = bones[key+"1"]
        var end = bones[key+"2"]
        var width = .92 if skin.classic else 1.03
        if plain: width=(.88 if coat else .76) if arm else .84
        var x = d*chain.start[0]*(width if not moving else (.72 if arm else .58))+(d*spread*(54 if arm else 21))
        if arm and prone:
            x = d*(20.+54.*spread)
        elif not arm and leg_one:
            x = d*(10.+21.*spread)
        a.position = Vector2(x,chain.start[1]+(spread*15 if not arm else 0))
        if plain and arm and not prone:
            a.position.y+=14.
            if near_limb: a.position.x+=lateral*4.
        var len0 = chain.lengths[0]*bone_len(key+"0")
        var len1 = chain.lengths[1]*bone_len(key+"1")
        b.position = Vector2(0,len0)
        end.position = Vector2(0,len1)
        var origin = point(key+"0")
        var bend_dir = -lateral if arm else lateral
        var delta : Vector2
        var plane = -1 if near_limb else 1
        var end_angle = 0.
        if arm:
            delta = Vector2(d*(37+2.7*breath),117-2.*breath)
            if moving and not prone:
                var swing_arm = Motion.arm(t,plane,lateral,run,chain.lengths)
                delta = Vector2(swing_arm.x,swing_arm.y)
                end_angle = swing_arm.z
            elif k==attack_arm and not has_weapon() and action in [3,7,8] and (lost_ra or lost_la or prone or leg_one):
                # A fist drives forward from a tucked elbow. The sword's
                # overhead arc would carry a substitute hand across the face.
                var wind = prep+prep7+prep8
                var drive = slash+slash7+slash8
                var aim = Vector2(121.,25.)
                if action==7: aim = Vector2(112.,-9.)
                if action==8: aim = Vector2(118.,43.)
                var tuck = Vector2(18. if near_limb else -12.,72. if action==7 else 49.)
                delta = delta.lerp(tuck*Vector2(lean,1),wind).lerp(aim*Vector2(lean,1),drive)
                end_angle = lean*lerpf(-.63*wind,aim.angle()-PI/2,drive)
            elif action==3 and k==attack_arm:
                delta = Motion.strike(delta,phase,near_limb,lean)
                end_angle = lean*(.38*prep-.66*slash)
            elif action==3:
                delta = delta.lerp(Vector2(lean*79,64),prep).lerp(Vector2(-lean*91,65),slash)
                end_angle = lean*.35*slash
            elif action==7 and k==attack_arm:
                delta = Motion.swing(delta,phase,Vector2(66,86),Vector2(84,-16),lean,.20,.42,.46,.95,false)
                end_angle = lean*(.32*prep7-.62*slash7)
            elif action==7:
                delta = delta.lerp(Vector2(lean*76,60),prep7).lerp(Vector2(-lean*88,62),slash7)
                end_angle = lean*.34*slash7
            elif action==8 and k==attack_arm:
                delta = Motion.swing(delta,phase,Vector2(-96,-10),Vector2(112,38),lean,.40,.62,.65,.98,true)
                end_angle = lean*(.42*prep8-.72*slash8)
            elif action==8:
                delta = delta.lerp(Vector2(lean*72,42),prep8).lerp(Vector2(-lean*78,66),slash8)
                end_angle = lean*.38*slash8
            elif action==9:
                if k==attack_arm:
                    delta = delta.lerp(Vector2(lean*84,52),guard)
                    end_angle = lean*.18*guard
                else:
                    delta = delta.lerp(Vector2(lean*62,40),guard)
                    end_angle = lean*.24*guard
            elif action==10 and k==cast_arm:
                delta = delta.lerp(Vector2(lean*98,24),lift).lerp(Vector2(lean*122,6),burst)
                end_angle = lean*(.30*lift-.20*burst)
            elif action==10:
                delta = delta.lerp(Vector2(lean*64,8),lift).lerp(Vector2(lean*104,12),burst)
                end_angle = lean*(.36*lift-.25*burst)
            elif action==11:
                if k==pick_arm:
                    delta = delta.lerp(Vector2(lean*48,118),reach)
                    end_angle = lean*(.55*reach-.25*Motion.pulse(phase,.38,.46,.50,.62))
                else:
                    delta = delta.lerp(Vector2(d*54,104),down)
                    end_angle = lean*.10*down
            delta = delta.lerp(Vector2(-lean*95,49+19*plane),dodge).lerp(Vector2(d*93,50),hit)
            end_angle += lean*(.48*dodge+.21*hit)
            if prone:
                var path = Motion.crawl_hand(phase,k,run,arm_count==2,travel) if moving else Vector2.ZERO
                var palm = Vector2(lean*((111. if near_limb else 143.)+path.x), (173. if near_limb else 168.)-path.y)
                # Keep the other hand braced during windup, casting and recovery.
                var free = 0.
                if k==attack_arm:
                    if action in [3,7,8]:
                        free = Motion.pulse(phase,0.,.20,.60,.98)
                        delta.y = minf(delta.y,64.)
                    elif action==9: free = guard
                    elif action==10: free = maxf(lift,burst)
                if action==11 and k==pick_arm:
                    free = reach
                    delta = Vector2(lean*85.,minf(88.,154.-origin.y))
                delta = (palm-origin).lerp(delta,free)
                end_angle = lerpf(lean*(-1.02+.32*path.y/29.),end_angle,free)

        else:
            # World-space contact, independent of the rolling hips. The slight
            # depth offset keeps both soles visible in three-quarter view.
            var foot = Vector2(x+d*18,(170 if moving else 171)-3*plane)
            if leg_one:
                # A trailing shin slides behind the planted knee. Compute the
                # ankle from two lengths to avoid forcing the knee below ground.
                if dragging:
                    var dy = 171.-single_step.y*15.-origin.y
                    var shin_dy = -24.+single_step.y*8.
                    foot.x = origin.x-lean*(sqrt(maxf(0.,len0*len0-dy*dy))+sqrt(maxf(0.,len1*len1-shin_dy*shin_dy)))
                    foot.y = origin.y+dy+shin_dy
                    end_angle = lean*(1.24+.16*single_step.y)
                else:
                    foot.x = lean*(-8.+single_step.x)
                    foot.y = 170.-single_step.y*57.
                    end_angle = lean*.41*single_step.y
            elif moving:
                var step = Motion.step(phase,action,near_limb,DURATIONS[action])
                foot.x = x + lateral*step.x
                foot.y -= step.y
                end_angle = step.z*lean
            elif not near_limb and action in [3,4,7,8]:
                var advance = 0.
                var dist = 0.
                var clearance_h = 0.
                if action==3:
                    advance = Motion.pulse(phase,.19,.42,.53,.92)
                    dist = 32.; clearance_h = 13.
                elif action==4:
                    advance = dodge; dist = 53.; clearance_h = 22.
                elif action==7:
                    advance = Motion.pulse(phase,.19,.40,.50,.90)
                    dist = 30.; clearance_h = 12.
                else:
                    advance = Motion.pulse(phase,.40,.60,.68,.96)
                    dist = 46.; clearance_h = 16.
                var clearance = pow(sin(PI*advance),2)
                foot.x += lean*advance*dist
                foot.y -= clearance*clearance_h
                end_angle = lean*clearance*.15
            delta = foot-origin
        if fall>0:
            if arm:
                if legs_gone or leg_one:
                    var rest_hand = Vector2(lean*(14. if near_limb else 164.),156. if near_limb else 142.)
                    delta = delta.lerp(rest_hand-origin,fall)
                    delta.y = minf(delta.y,170.-origin.y)
                else:
                    delta = delta.lerp(Vector2(d*49,106).rotated(root.rotation),fall)
            else:
                var landing = Vector2(-lean*(202 if near_limb else 180),130 if near_limb else 161)
                delta = delta.lerp(landing-origin,fall)
                if leg_one:
                    delta -= Vector2(lean*23.,62.)*sin(PI*fall)
            end_angle += root.rotation*fall
        if limp[k]:
            delta=Vector2(-lean*(48 if arm else 113),clampf(167.-origin.y,26.,len0+len1-2.))
            end_angle=lean*.5
        if targets.has(k):
            delta = targets[k]-origin
        if bend_flip.get(k,false):
            bend_dir *= -1
        var angles = solve(delta,len0,len1,bend_dir,chain.bend)
        a.rotation = angles.x-absolute_angle(parent)
        b.rotation = angles.y
        if targets.has(k):
            end_angle = .36*absolute_angle(key+"1") if arm else 0.
        end.rotation = end_angle-absolute_angle(key+"1")
        var z = (19 if arm else 0) if near_limb else (-15 if arm else -16)
        if action in [3,7,8] and k==attack_arm and near_limb:
            z = 29
        var mats = modules[3+k]
        for n in 3:
            var part = key+str(n)
            var off = Vector2(0,spread*n*24)
            var flip = limb_flip(k,n)
            var art=limb_art(k,n)
            var surface=mats[n]
            var fitted=false
            if coat and arm and n==1:
                art="cuff"
                surface=skin.armor-1
                fitted=true
            if coat and not arm and n>=1:
                art="boot" if n==1 else "toe"
                surface=skin.armor-1
                flip=lateral
                fitted=true
            var item = sprite(part+"Skin",part,art,surface,z+n,off,flip,bone_len(part))
            if coat and arm and n==0 and near_limb:
                item.z_index-=z-11
                fitted=true
            item.modulate = Color("997373") if limp[k] else Color.WHITE if near_limb else Color(.65,.69,.8)
            var material = mats[n]
            var prev = body if n==0 else mats[n-1]
            var style = connector-1 if connector else (maxi(prev,material) if skin.classic else material)
            if style<3 and not fitted:
                var r = chain.radii[n]/14.0*(1. if skin.classic else (1.07 if arm else 1.14))
                var joint = "joint"+str(style) if skin.classic else "joint"
                var cover = sprite(part+"Joint",part,joint,material if skin.classic else style,z+3,off,r,r)
                cover.modulate = item.modulate
                cover.rotation = (-bones[part].rotation*.65 if style==1 and not skin.classic else 0.)+deg_to_rad(float(part_get(part,"rot")))
    var rest_angle = -2.14 if near_side(0) else -2.42
    var near = near_side(0)
    var blade_angle = rest_angle+.11*wave
    if action==3:
        var wind = smoothstep(0.,.225,phase)
        var cut = smoothstep(.245,.467,phase)
        var recover = smoothstep(.495,.965,phase)
        var raised = -.85 if near else -.24
        var impact = 1.90 if near else -1.90
        var finish = rest_angle+TAU if near else rest_angle
        blade_angle = lerpf(lerpf(lerpf(rest_angle,raised,wind),impact,cut),finish,recover)
    elif action==7:
        # Rising backhand: wind low, cut upward, then settle backwards.
        var wind = smoothstep(0.,.20,phase)
        var cut = smoothstep(.21,.42,phase)
        var recover = smoothstep(.46,.95,phase)
        var raised = 2.36-TAU if near else -2.36
        var impact = -1.30-TAU if near else 1.30
        var finish = rest_angle-TAU if near else rest_angle+TAU
        if phase<.21:
            blade_angle = lerpf(rest_angle,raised,wind)
        elif phase<.46:
            blade_angle = lerpf(raised,impact,cut)
        else:
            blade_angle = lerpf(impact,finish,recover)
    elif action==8:
        # Heavy cleave with a long windup and follow-through.
        var wind = smoothstep(0.,.38,phase)
        var cut = smoothstep(.40,.62,phase)
        var recover = smoothstep(.65,.98,phase)
        var raised = -.62 if near else -.12
        var impact = 2.42 if near else -2.30
        var finish = rest_angle+TAU if near else rest_angle
        blade_angle = lerpf(lerpf(lerpf(rest_angle,raised,wind),impact,cut),finish,recover)
    elif action==9:
        blade_angle = lerpf(rest_angle,.58 if near else -.58,guard)
    elif action==10:
        blade_angle = lerpf(rest_angle,.85 if near else -.85,lift)
        blade_angle = lerpf(blade_angle,1.15 if near else -1.15,burst)
    elif action==11:
        blade_angle = rest_angle+.10*down*(1 if near else -1)
    if prone or leg_one:
        # Carry the weapon nearly parallel to the floor. Sweep above the floor
        # on low attacks, with the same forward arc for both facing directions.
        var carry = 1.42 if prone else 1.92
        var cut = carry-.09*wave-1.70*prep-.26*slash-1.26*slash7-2.04*prep8+.09*slash8-.98*guard-.73*lift-.24*burst-.32*down
        blade_angle = lean*lerpf(cut,1.53,fall)
    bones.grip.position = Vector2(0,15*bone_len("ra2"))
    if (leg_one or legs_gone) and has_weapon():
        var reach_px = -skin.frame("staff" if weapon==2 else "blade",modules[3][2]).position.y
        var limit = acos(clampf((point("grip").y-191.)/reach_px,-1.,1.))
        blade_angle = clampf(blade_angle,-limit,limit)
    bones.grip.rotation = -absolute_angle("ra2")+blade_angle
    if has_weapon():
        var palm_z = 20 if two_handed() else layers.ra2Skin.z_index
        var grip_offset = Vector2(0,spread*48).rotated(-bones.grip.rotation)
        if two_handed(): grip_offset.y+=-24. if near_side(0) else 24.
        sprite("tool","grip","staff" if weapon==2 else "blade",modules[3][2],palm_z-1,grip_offset)
    apply_tunes()
    if not previous_pose.is_empty():
        apply_transition(blend)
    if has_weapon() and two_handed():
        hold_staff(lateral,guard,lift,burst,prep+prep7+prep8,slash+slash7+slash8,fall)
    hit_points = {0:point("head")+Vector2(0,-79*head_percent*.01).rotated(absolute_angle("head")),1:point("body"),2:point("core")}
    for k in 4:
        hit_points[3+k] = point(KEYS[k]+"1")
    slash_fx.z_index = layers.ra2Skin.z_index-2 if has_weapon() and action in [3,7,8] else 27
    slash_fx.queue_redraw()
    overlay.queue_redraw()

# Solve both wrists on a single shaft after pose blending. The right hand
# owns the grip node. The near hand is always the lower of the two.
func hold_staff(side,guard,lift,burst,wind,drive,fall):
    var step = sin(phase*TAU) if action in [1,2] else 0.
    var angle = .83+.065*step-.32*guard-.36*lift+.88*burst
    angle+=(-.66*wind+1.23*drive) if action!=7 else (1.05*wind-.58*drive)
    angle=side*lerpf(angle,1.46,fall)
    var axis=Vector2(sin(angle),-cos(angle))
    var center=point("body")+Vector2(side*(50.+4.*step+9.*drive-14.*wind),10.-14.*guard-12.*lift-9.*wind)
    if leg_one(): center.y=minf(center.y,65.)
    var offsets=[]
    var wrist_angles=[]
    for k in 2:
        var tilt=side*(-.72 if near_side(k) else -.40)
        wrist_angles.append(tilt)
        offsets.append(axis*(-24. if near_side(k) else 24.)-Vector2(0,15.*bone_len(KEYS[k]+"2")).rotated(tilt))
    # Keep the shared handle within the reach of both elbow chains.
    var chain=chain_data(0)
    for iteration in 4:
        for k in 2:
            var key=KEYS[k]
            var base=point(key+"0")-offsets[k]
            var v=center-base
            var a=chain.lengths[0]*bone_len(key+"0")
            var b=chain.lengths[1]*bone_len(key+"1")
            var min_r=Vector2(a,0).distance_to(Vector2(-b,0).rotated(deg_to_rad(chain.bend[1])))
            center=base+v.normalized()*clampf(v.length(),min_r+.02,a+b-.02)
    for k in 2:
        var key=KEYS[k]
        var aim=center+offsets[k]-point(key+"0")
        var bend=-side
        var angles=solve(aim,chain.lengths[0]*bone_len(key+"0"),chain.lengths[1]*bone_len(key+"1"),-bend if bend_flip.get(k,false) else bend,chain.bend)
        bones[key+"0"].rotation=angles.x-absolute_angle("body")
        bones[key+"1"].rotation=angles.y
        bones[key+"2"].rotation=wrist_angles[k]-absolute_angle(key+"1")
        # Bring both hands in front of the shaft even when the right arm is far.
        layers[key+"1Skin"].z_index=17 if near_side(k) else 5
        layers[key+"2Skin"].z_index=22 if near_side(k) else 21
        for n in [1,2]:
            var ring=layers.get(key+str(n)+"Joint")
            if ring and ring.visible: ring.z_index=23 if n==2 else 18 if near_side(k) else 6
    bones.grip.rotation=angle-absolute_angle("ra2")

func draw_slash():
    var mint = Color("7affdf")
    var attack_arm = attack_hand()
    var source = modules[3+attack_arm][2] if attack_arm>=0 else modules[0]
    var trail = mint if skin.classic else [Color("ff6470"),Color("ffb33a"),Color("6eeaff")][source]
    var energy = mint if skin.classic else [Color("ff6470"),Color("ffb33a"),Color("6eeaff")][modules[2]]
    var lateral = 1 if facing==0 else -1
    var burst = Motion.pulse(phase,.70,.80,.80,.96) if action==10 else 0.
    var has_w = has_weapon()
    if has_w and action in [3,7,8] and spread<.01:
        var t0 = .25
        var t1 = .49
        var step_a = .071
        var reach = 154.
        var thick = 13.
        var fade = .48
        var dir_flip = 1.
        var count = 24
        if action==7:
            t0 = .22; t1 = .45; reach = 152.; thick = 12.; fade = .46; dir_flip = -1.
        elif action==8:
            t0 = .41; t1 = .64; step_a = .082; reach = 182.; thick = 17.; fade = .50; count = 30
        if phase>t0 and phase<t1:
            var c = point("grip")
            var u = (phase-t0)/(t1-t0)
            var direction = (float(lateral) if legs_gone() or leg_one() else (1. if near_side(0) else -1.))*dir_flip
            var theta = absolute_angle("grip")-PI/2
            for i in count:
                var a = theta-direction*i*step_a
                var tint = Color(trail, (1-i/float(count))*sin(PI*u)*.69)
                slash_fx.draw_line(c+Vector2.from_angle(a)*reach,c+Vector2.from_angle(a-direction*step_a)*reach,tint,thick-i*.48,true)
    # Unarmed strikes still get a short crescent from the attacking hand.
    if not has_w and attack_arm>=0 and action in [3,7,8] and spread<.01:
        var t0 = .33
        var t1 = .55
        if action==7: t0 = .29; t1 = .51
        elif action==8: t0 = .48; t1 = .70
        if phase>t0 and phase<t1:
            var u = (phase-t0)/(t1-t0)
            var c = point(KEYS[attack_arm]+"2")
            var base = 0. if lateral>0 else PI
            var r = 34.+18.*sin(PI*u)
            for i in 10:
                var a = base-1.05+(i/9.)*2.1
                slash_fx.draw_line(c+Vector2.from_angle(a)*(r-8.),c+Vector2.from_angle(a)*r,Color(trail,.58*sin(PI*u)),6.,true)
    # Armless strikes are headbutts: brief impact rays at the brow.
    if attack_arm<0 and action in [3,7,8] and spread<.01:
        var t0 = .33
        var t1 = .55
        if action==7: t0 = .29; t1 = .51
        elif action==8: t0 = .48; t1 = .70
        if phase>t0 and phase<t1:
            var u = (phase-t0)/(t1-t0)
            var c = to_local(bones.head.to_global(Vector2(lateral*88.,-56.)))
            var pulse = sin(PI*u)
            var big = 1.35 if action==8 else 1.
            for j in 10:
                var a = j*TAU/10.+u*1.8
                slash_fx.draw_line(c+Vector2.from_angle(a)*(12.+10.*pulse)*big,c+Vector2.from_angle(a)*(30.+22.*pulse)*big,Color(trail,.78*pulse),4.,true)
            slash_fx.draw_circle(c,7.*pulse*big,Color(trail,.82*pulse))
            slash_fx.draw_arc(c,20.+26.*pulse*big,0,TAU,24,Color(trail,.6*pulse),3.5,true)
    # Heavy cleave sends a ground ring out from under the feet.
    if action==8 and spread<.01 and phase>.58 and phase<.82:
        var u2 = (phase-.58)/.24
        var ground = Vector2(point("pelvis").x,188.)
        slash_fx.draw_set_transform(ground,0,Vector2(1,.32))
        slash_fx.draw_arc(Vector2.ZERO,24+90*u2,0,TAU,48,Color(trail,(1-u2)*.55),5*(1-u2)+1,true)
        slash_fx.draw_arc(Vector2.ZERO,14+55*u2,0,TAU,36,Color(trail,(1-u2)*.35),3*(1-u2)+1,true)
        slash_fx.draw_set_transform(Vector2.ZERO)
    # Casting builds an orbit at the weapon hand, then releases a fan forward.
    if action==10 and spread<.01:
        var cast_arm = attack_hand()
        var origin:Vector2
        if cast_arm<0:
            origin = point("core")
        elif cast_arm==0 and has_w:
            origin = point("grip")
            if two_handed():
                var y=layers.tool.position.y+skin.frame("staff",modules[3][2]).position.y+36.
                origin=to_local(bones.grip.to_global(Vector2(0,y)))
        else:
            origin = point(KEYS[cast_arm]+"2")
        if phase>.20 and phase<.80:
            var u3 = (phase-.20)/.60
            var grow = sin(PI*u3)
            var channel = Motion.pulse(phase,.30,.46,.52,.70)
            var boost = 1.35 if cast_arm<0 else 1.
            var core_r = (15.+20.*grow+8.*channel)*boost
            var spin = phase*15.
            for j in 3:
                var a0 = spin+j*TAU/3
                slash_fx.draw_arc(origin,core_r+j*5,a0,a0+1.45,10,Color(energy,.86*grow),3.6*boost,true)
            if cast_arm<0:
                slash_fx.draw_arc(origin,core_r+14.,-spin*.6,-spin*.6+2.4,12,Color(energy,.72*grow),3.,true)
                slash_fx.draw_arc(origin,core_r+22.,spin*.5,spin*.5+1.8,12,Color(energy,.55*grow),2.5,true)
            for j in 5:
                var ang = -spin*.7+j*1.9
                var rr = core_r*(.55+.22*(j%3))
                slash_fx.draw_circle(origin+Vector2.from_angle(ang)*rr,3.0*boost,Color(energy,.68*grow))
        if burst>0.01:
            var base = 0. if lateral>0 else PI
            slash_fx.draw_arc(origin,22+54*burst,base-1.2,base+1.2,20,Color(energy,.8*burst),5.,true)
            slash_fx.draw_line(origin,origin+Vector2.from_angle(base)*(70+40*burst),Color(energy,.45*burst),8.,true)
            for j in 6:
                var ang2 = base+(j-2.5)*.22
                var dir2 = Vector2.from_angle(ang2)
                slash_fx.draw_line(origin+dir2*(36+20*burst),origin+dir2*(60+38*burst),Color(energy,.6*burst),3.,true)
    # Pickup glint on the reaching palm, or at the mouth when armless.
    if action==11 and spread<.01:
        var grab = Motion.pulse(phase,.32,.42,.50,.62)
        if grab>0.01:
            var ph = pick_hand()
            var p:Vector2
            if ph<0:
                p = to_local(bones.head.to_global(Vector2(lateral*27.,5.)))
            else:
                p = point(KEYS[ph]+"2")+Vector2(0,24).rotated(absolute_angle(KEYS[ph]+"2"))
            for j in 4:
                var ang = phase*7.+j*PI/2
                var dir = Vector2.from_angle(ang)
                slash_fx.draw_line(p+dir*6*grab,p+dir*21*grab,Color("ffe5a6",grab),2.5,true)
            slash_fx.draw_circle(p,4*grab,Color("fff3cf",grab))

func draw_rig():
    var mint = Color("7affdf")
    if not show_rig and spread<.05:
        return
    for id in bones:
        var b = bones[id]
        if bone_lost(id): continue
        if id=="grip" and not (weapon or action in [3,7,8,9,10]): continue
        var p = point(id)
        var reach = b.get_length()*(bone_len(id) if id in LIMB_BONES else 1.0)
        var q = to_local(b.to_global(Vector2.from_angle(b.get_bone_angle())*reach))
        if show_rig:
            var chosen = id==highlight_bone
            var normal = (q-p).orthogonal().normalized()*(6 if chosen else 5)
            var center = p.lerp(q,.23)
            var tint = Color("ffdf8a") if chosen else mint
            overlay.draw_colored_polygon(PackedVector2Array([p,center+normal,q,center-normal]),Color("ffc85a8c") if chosen else Color("26eecea0"))
            overlay.draw_line(p,q,tint,3.0 if chosen else 1.6,true)
            overlay.draw_circle(p,6 if chosen else 5,Color("142535"))
            overlay.draw_circle(p,6 if chosen else 4,tint,false,2.0 if chosen else 1.5,true)
        elif b.get_parent() is Bone2D:
            overlay.draw_dashed_line(point(b.get_parent().name),p,Color("eed59c99"),1.4,5)
    if highlight_part != "" and spread<.01:
        var layer = part_layer(highlight_part)
        if layer != null and layer.visible:
            var r = layer.get_rect()
            var pts = PackedVector2Array()
            for c in [r.position, Vector2(r.end.x,r.position.y), r.end, Vector2(r.position.x,r.end.y)]:
                pts.append(to_local(layer.to_global(c)))
            pts.append(pts[0])
            overlay.draw_polyline(pts, Color("ffe5a6"), 2.0, true)
    for k in 4:
        if lost[k]: continue
        var p = point(KEYS[k]+"2")
        if show_rig:
            overlay.draw_circle(p,10,Color("ffda86"),false,2,true)
            if targets.has(k):
                overlay.draw_dashed_line(p,targets[k],Color("ffa36e"),2,5)

