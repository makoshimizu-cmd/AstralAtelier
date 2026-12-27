extends Skeleton3D
const Model = preload("res://projection/model.gd")
const Motion = preload("res://motion.gd")
const ARM = .397
const LEG = .467
const UP = Vector3.UP
var model = Model.new()
var anchors = {}
var pose_global = {}
var mechanical = true
var missing = false
var staff = false
var yaw = .67
var pitch = .08
var clock = 0.
var phase = 0.
var impact = 1.
var stride = 0.
var step_rate = 1.
var travel_axis = Vector3.BACK
var balance = 0.
var joints = {}

func bone(id, parent, offset):
    var i = add_bone(id)
    if parent != "": set_bone_parent(i,find_bone(parent))
    set_bone_rest(i,Transform3D(Basis.IDENTITY,offset))
    var anchor = BoneAttachment3D.new()
    anchor.name = id
    add_child(anchor)
    anchor.bone_idx = i
    anchors[id] = anchor

func _ready():
    bone("pelvis","",UP*1.03)
    bone("body","pelvis",Vector3.ZERO)
    bone("head","body",UP*1.217)
    for s in [-1,1]:
        var a = "la" if s==1 else "ra"
        var l = "ll" if s==1 else "rl"
        bone(a+"0","body",Vector3(s*.318,.607,0))
        bone(l+"0","pelvis",Vector3(s*.156,0,0))
        for j in [1,2]:
            bone(a+str(j),a+str(j-1),-UP*ARM)
            bone(l+str(j),l+str(j-1),-UP*LEG)
        model.leg(anchors[l+"0"],anchors[l+"1"],anchors[l+"2"])
        var arm = [anchors[a+"0"],anchors[a+"1"],anchors[a+"2"]]
        model.arm(arm,s==1,false)
        if s==1: model.arm(arm,true,true)
    bone("grip","ra2",Vector3.ZERO)
    model.gear(anchors.grip)
    model.head(anchors.head)
    model.torso(anchors.body,anchors.pelvis)
    reset_bone_poses()
    equip()
    animate_pose(0.,false)

func equip():
    for i in 2:
        for socket in model.left_sets[i]: socket.visible = i == int(mechanical)
        model.weapons[i].visible = i == int(staff)
    for i in 3: anchors["rl"+str(i)].visible = not missing

# Keep a skeleton-space copy for the IK pass. Attachments follow local bone poses.
func place(id, t: Transform3D):
    var index = find_bone(id)
    var parent = get_bone_parent(index)
    pose_global[index] = t
    joints[id] = t.origin
    set_bone_pose(index,t if parent < 0 else pose_global[parent].inverse()*t)

func solve(prefix, start: Vector3, end: Vector3, pole: Vector3, length: float, tip: Basis):
    var diff = end-start
    var axis = diff.normalized()
    var half = minf(diff.length()*.5,length-.00001)
    var bend = (pole-axis*pole.dot(axis)).normalized()
    var middle = start+axis*half+bend*sqrt(length*length-half*half)
    end = start+axis*half*2.
    place(prefix+"0",Transform3D(Basis(Quaternion(Vector3.DOWN,(middle-start).normalized())),start))
    place(prefix+"1",Transform3D(Basis(Quaternion(Vector3.DOWN,(end-middle).normalized())),middle))
    place(prefix+"2",Transform3D(tip,end))

func animate_pose(dt, walking):
    clock += dt
    impact += dt
    stride = move_toward(stride,float(walking),dt*5.)
    balance = move_toward(balance,float(missing),dt*4.)
    phase = fposmod(phase+dt*step_rate*Motion.FIELD_RATE[1]/1.1,1.)
    var swing = sin(phase*TAU)*stride
    var breath = sin(clock*2.7)
    var kick = sin(impact*23.)*exp(-impact*7.5) if impact<.72 else 0.
    var flight = pow(maxf(0.,-cos(phase*TAU)),2.)*stride*balance
    var h = 1.028 + .009*breath - .036*abs(swing) - .12*balance + .231*flight
    var origin = Vector3(.031*swing-.086*balance,h,0)
    var pelvis = Transform3D(Basis(UP,.126*swing),origin)
    var torso = Transform3D(Basis.from_euler(Vector3(.066*stride+.127*balance-.14*kick-.19*pitch,
        -.136*swing+.27*kick, -.084*balance+.025*swing)),origin)
    place("pelvis",pelvis)
    place("body",torso)
    var head = torso*Transform3D(Basis.from_euler(Vector3(-.37*pitch-.053*stride+.013*breath,
        -.19*sin(yaw)+.092*swing,.034*breath-.19*kick)),UP*(1.217+.009*breath))
    place("head",head)
    for eye in model.eyes:
        eye.scale.y = .188*clampf(absf(fposmod(clock,3.7)-3.44)*13.,.07,1.)
    for s in [-1,1]:
        var foot = Motion.step(phase,1,s<0,1.1)*stride
        var target = Vector3(s*.212,.133+foot.y/166.,.062*s)+travel_axis*foot.x/166.
        if s==1:
            target = target.lerp(Vector3(.064,.133+.142*flight,0)-travel_axis*.105*swing,balance)
        solve("ll" if s>0 else "rl",pelvis*Vector3(s*.156,0,0),target,
            Vector3(.13*s,0,1),LEG,Basis.from_euler(Vector3(foot.z*(1.-balance),.134*s,0)))
    # Weapon points up its local Y axis. Both contacts are derived from that axis.
    var angle = pitch + (.19 if staff else .39) + .038*breath + .36*kick
    if staff: angle = clampf(angle,-.36,.9)
    var direction = Vector3(.37 if staff else 0.,sin(angle),cos(angle)).normalized()
    var right = Vector3(-.099,-.182,.32) if staff else Vector3(-.36,-.235,.543)
    right = Vector3(0,.607,0)+Basis(Vector3.RIGHT,-pitch*.54)*right
    var hand_basis = Basis(Vector3.RIGHT,PI/2.-angle)
    if staff:
        var z = Vector3.RIGHT.cross(direction).normalized()
        hand_basis = Basis(direction.cross(z),direction,z)
    var left = Vector3(.475,-.065,-.035-.284*swing-.28*kick)
    left.y += .36*kick+.057*abs(swing)
    if staff: left = right+direction*.378
    solve("ra",torso*Vector3(-.318,.607,0),torso*right,torso.basis*Vector3(-1,-1,-.44),ARM,torso.basis*hand_basis)
    solve("la",torso*Vector3(.318,.607,0),torso*left,torso.basis*Vector3(1.+kick,-.85,-.85-kick),ARM,
        torso.basis*(hand_basis if staff else Basis(Vector3.RIGHT,.3+kick)))
    place("grip",Transform3D(torso.basis*hand_basis,joints.ra2))
    rotation.y = yaw
