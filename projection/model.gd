extends RefCounted
## Rigid porcelain/clockwork parts. +Z is forward, +X is the doll's left.
const IVORY = "f8eedb"
const GOLD = "eeb259"
const EDGE = "ffda89"
const INK = "202139"
const BLUE = "314776"
const STEEL = "516586"
const GLASS = "46f6ef"
const DARK = "101727"
const RED = "a53d36"
var materials = {}
var eyes = []
var left_sets = [[], []]
var weapons = []

func material(color):
    if not materials.has(color):
        var m = StandardMaterial3D.new()
        m.albedo_color = Color(color)
        m.roughness = .34
        if color in [GOLD, EDGE, STEEL]:
            m.metallic = .38
        if color == GLASS:
            m.emission_enabled = true
            m.emission = Color("28d9cb")
            m.emission_energy_multiplier = .65
        materials[color] = m
    return materials[color]

func part(parent, shape, at, color, angles = Vector3.ZERO):
    var node = MeshInstance3D.new()
    node.mesh = shape
    node.material_override = material(color)
    node.position = at
    node.rotation = angles
    parent.add_child(node)
    return node

func oval(parent, p, radii, color, roll = 0.):
    var mesh = SphereMesh.new()
    mesh.radial_segments = 64 if radii.x>.4 else 20
    mesh.rings = 36 if radii.x>.4 else 12
    var node = part(parent, mesh, p, color, Vector3(0,0,roll))
    node.scale = radii * 2.
    return node

func taper(parent, y, top, bottom, length, color, sides = 16):
    var mesh = CylinderMesh.new()
    mesh.top_radius = top
    mesh.bottom_radius = bottom
    mesh.height = length
    mesh.radial_segments = sides
    return part(parent, mesh, Vector3(0,y,0), color)

func facet(parent, p, size, color):
    var mesh = BoxMesh.new()
    mesh.size = size
    return part(parent, mesh, p, color, Vector3(0,0,PI/4))

func ring(parent, p, r, width, color):
    var mesh = TorusMesh.new()
    mesh.outer_radius = r + width
    mesh.inner_radius = r - width
    mesh.rings = 48
    mesh.ring_segments = 8
    return part(parent, mesh, p, color, Vector3(PI/2,0,0))

func head(n):
    # Inset glass face, helmet rim, hinged ear pieces and swept porcelain fins.
    oval(n, Vector3(0,0,-.035), Vector3(.493,.474,.455), IVORY)
    oval(n, Vector3(0,-.036,.133), Vector3(.464,.391,.331), GOLD)
    oval(n, Vector3(0,-.041,.196), Vector3(.428,.339,.327), DARK)
    for s in [-1,1]:
        var eye = oval(n,Vector3(.169*s,-.065,.493),Vector3(.042,.094,.02),GLASS)
        eye.rotation.y = .30*s
        eyes.append(eye)
        for j in 3:
            oval(n,Vector3((.226+.03*j)*s,-.151,.456-.019*j),Vector3(.009,.022,.009),GOLD,-.36)
        var ear = Node3D.new()
        n.add_child(ear)
        ear.position = Vector3(.454*s,-.043,-.017)
        ear.rotation.z = -s*PI/2
        for layer in [[0,.187,.11,INK],[.06,.171,.055,GOLD],[.094,.131,.03,BLUE],[.115,.092,.023,EDGE],[.132,.063,.023,GLASS]]:
            taper(ear,layer[0],layer[1],layer[1],layer[2],layer[3])
        for j in 3:
            var fin = oval(n,Vector3(s*(.41+.054*j),.16-.078*j,-.23),Vector3(.066,.287-.04*j,.083),IVORY,.16*s)
            fin.rotation.x = -.76-.19*j
        oval(n,Vector3(.485*s,-.25,0),Vector3(.026,.117,.026),GOLD)
        facet(n,Vector3(.485*s,-.366,0),Vector3(.077,.077,.065),GLASS)
        oval(n,Vector3(s*.222,.273,.301),Vector3(.234,.097,.107),IVORY,.44*s)
    facet(n,Vector3(0,.234,.422),Vector3(.137,.137,.043),GOLD)
    facet(n,Vector3(0,.234,.45),Vector3(.081,.081,.024),GLASS)
    var halo = Node3D.new()
    n.add_child(halo)
    halo.position = Vector3(0,.235,-.39)
    ring(halo,Vector3.ZERO,.525,.016,GOLD)
    ring(halo,Vector3.ZERO,.47,.007,EDGE)
    for i in 12:
        var a = i*TAU/12.
        var r = .089 if i%3 == 0 else .043
        facet(halo,Vector3(sin(a),cos(a),0)*.525,Vector3(r,r,.038),EDGE)
    facet(halo,Vector3(0,.525,.029),Vector3(.055,.055,.02),GLASS)

func torso(body, hip):
    taper(body,.31,.218,.166,.44,INK)
    oval(body,Vector3(0,.515,0),Vector3(.309,.254,.224),IVORY)
    taper(body,.43,.271,.185,.26,IVORY).scale.z = .83
    taper(body,.305,.194,.191,.034,GOLD)
    taper(body,.699,.238,.279,.106,BLUE)
    taper(body,.657,.27,.281,.026,EDGE)
    for s in [-1,1]:
        oval(body,Vector3(.117*s,.476,.172),Vector3(.034,.16,.027),GOLD,-.48*s)
    oval(body,Vector3(0,.555,.219),Vector3(.109,.127,.04),GOLD)
    oval(body,Vector3(0,.555,.248),Vector3(.083,.10,.03),INK)
    oval(body,Vector3(0,.555,.268),Vector3(.061,.078,.03),GLASS)
    taper(hip,.02,.207,.366,.287,BLUE,12)
    taper(hip,-.128,.363,.379,.033,GOLD,12)
    taper(hip,-.161,.364,.37,.036,INK,12)
    taper(hip,.162,.204,.238,.068,GOLD)
    for i in 10:
        var p = Node3D.new()
        hip.add_child(p)
        p.rotation.y = TAU*i/10
        var plate = oval(p,Vector3(0,.022,.293),Vector3(.087,.165,.024),IVORY)
        plate.rotation.x = -.49
        facet(p,Vector3(0,-.058,.36),Vector3(.042,.042,.017),GOLD)
    facet(hip,Vector3(0,.168,.223),Vector3(.112,.112,.028),EDGE)
    facet(hip,Vector3(0,.168,.246),Vector3(.068,.068,.018),GLASS)

func leg(thigh, shin, foot):
    taper(thigh,-.2,.117,.088,.388,INK)
    taper(thigh,-.35,.098,.095,.035,GOLD)
    oval(shin,Vector3.ZERO,Vector3.ONE*.106,GOLD)
    taper(shin,-.229,.131,.078,.355,IVORY)
    taper(shin,-.08,.134,.131,.044,BLUE)
    taper(shin,-.107,.132,.13,.022,EDGE)
    facet(shin,Vector3(0,-.134,.126),Vector3(.061,.061,.017),GOLD)
    taper(shin,-.396,.092,.09,.044,GOLD)
    oval(foot,Vector3(0,-.023,.046),Vector3(.118,.107,.187),BLUE)
    oval(foot,Vector3(0,-.045,.149),Vector3(.119,.076,.121),IVORY)
    oval(foot,Vector3(0,-.094,.069),Vector3(.124,.04,.21),GOLD)

func arm(nodes, left, machine):
    var sockets = []
    for anchor in nodes:
        var socket = Node3D.new()
        anchor.add_child(socket)
        sockets.append(socket)
        if left: left_sets[int(machine)].append(socket)
    var upper = sockets[0]
    var lower = sockets[1]
    var hand = sockets[2]
    oval(upper,Vector3.ZERO,Vector3.ONE*.127,GOLD)
    taper(upper,-.218,.082,.07,.306,INK)
    taper(upper,-.041,.131,.164,.156,RED if machine else IVORY)
    taper(upper,-.128,.17,.171,.038,GOLD)
    oval(lower,Vector3.ZERO,Vector3.ONE*.091,STEEL)
    if machine:
        taper(lower,-.193,.16,.126,.274,RED,8)
        for y in [-.082,-.269,-.32]:
            taper(lower,y,.167,.162,.042,GOLD,8)
        for i in 6:
            var a = TAU*i/6
            oval(lower,Vector3(sin(a)*.148,-.176,cos(a)*.148),Vector3(.022,.081,.022),GLASS)
    else:
        taper(lower,-.183,.103,.071,.275,IVORY)
        taper(lower,-.286,.088,.084,.073,BLUE)
        taper(lower,-.322,.086,.086,.023,GOLD)
    oval(hand,Vector3.ZERO,Vector3(.087,.088,.094),INK)
    for i in 3:
        oval(hand,Vector3(0,(i-1)*.043,.052),Vector3(.085,.024,.058),GOLD if machine else IVORY)
    if machine: hand.scale *= 1.26

func gear(grip):
    for i in 2:
        var w = Node3D.new()
        grip.add_child(w)
        weapons.append(w)
        if i == 0:
            taper(w,0,.034,.034,.35,INK)
            taper(w,-.182,.048,.028,.063,GOLD)
            oval(w,Vector3(0,.175,0),Vector3(.072,.046,.219),GOLD)
            taper(w,.629,.012,.104,.851,IVORY,4)
            taper(w,.338,.041,.112,.302,EDGE,4)
            for s in [-1,1]:
                oval(w,Vector3(s*.065,.275,0),Vector3(.023,.053,.04),GLASS)
        else:
            taper(w,.41,.032,.036,1.58,INK)
            for y in [-.38,-.12,.51,1.116]:
                taper(w,y,.051,.051,.085,GOLD)
            taper(w,1.202,.105,.046,.123,EDGE)
            ring(w,Vector3(0,1.404,0),.169,.022,GOLD).rotation = Vector3(0,PI/2,0)
            oval(w,Vector3(0,1.404,0),Vector3(.086,.122,.086),GLASS)
            taper(w,1.629,0,.057,.161,EDGE,6)
            for s in [-1,1]:
                oval(w,Vector3(0,1.36,s*.183),Vector3(.034,.175,.036),IVORY).rotation.x = s*.42
