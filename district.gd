extends RefCounted
## One unit = one logical pixel at normal field scale. Positions are footprints.
const SIZE = Vector2(13200,8624)
const FIRST = Vector2(1320,1100)
const STEP = Vector2(2112,1606)
const LANDMARKS = [
    [7,"中央医院","医用物资","急诊楼的冷藏柜还在运作。病历里夹着一张低温舱交接单。","a3e4be"],
    [14,"商业中心","通用补给","穹顶下还挂着旧商会的价目牌。沿骑楼向东可抵达车站。","ffd391"],
    [16,"交通枢纽","机械零件","最后一列货车停在进站口。站台上散落着待运的传动箱。","f2a582"],
    [10,"研究院","研究档案","标本罐旁的残页提到三种不同的生命延续方案。","86e0ee"],
    [21,"旧水塔","维护材料","工人把备用阀门锁在塔下。输水管一路伸向北面的旧街。","b6caff"]]
const MODULES = [
    ["民居","布料与日用品"],["诊所","药品与绷带"],["商铺","通用物资"],["餐厅","食品与燃料"],
    ["车库","传动组件"],["停车场","废旧金属"],["仓库","建材与容器"],["小型工坊","维修零件"]]
const WINGS = ["瞭望台","石塔","储水罐","木棚","锻炉","货摊","街灯","水井","货堆"]
const COMPATIBLE = [[3,6,7],[2,6,7],[5,6,8],[3,5,7],[2,4,8],[0,6,8],[0,3,8],[2,3,4]]
const EXITS = [[Vector2(360,3090),"西街站"],[Vector2(12830,6300),"东货站"],[Vector2(5544,8140),"南门站"]]
const START = Vector2(5544,4582)
const BODY = Vector2(18,11)
const BORDER = Vector2(61,65)
const COUNT = 20

var objects = []
var places = []
var slots = []
var round_seed = 0
var random = RandomNumberGenerator.new()
var buckets = {}

static func anchor(slot):
    return FIRST+STEP*Vector2(slot%6,slot/6)

func item(sheet,idx,p,w,r,flip=false):
    var o = {"sheet":sheet,"idx":idx,"p":p,"w":float(w),"r":r,"flip":flip}
    objects.append(o)
    return o

func place(kind,name,goods,note,color,base):
    var marker = {"kind":kind,"name":name,"goods":goods,"note":note,"color":Color(color),"base":base,"p":base.p}
    places.append(marker)
    return marker


const Room = preload("res://interior.gd")
var buildings=[]
var active=null
var indoor=false
var door_event=0
const OPENING=57.

func building(site,depth,door_ratio,style):
    var o=site.base
    var w=o.w*.93
    var bounds=Rect2(o.p-Vector2(w*.5,depth),Vector2(w,depth))
    site["bounds"]=bounds
    site["door"]=o.p+Vector2((door_ratio-.5)*o.w,0)
    site["style"]=style
    site["room"]=null
    buildings.append(site)

func generate(value):
    round_seed=value
    objects.clear()
    buildings.clear()
    places.clear()
    slots.clear()
    buckets.clear()
    active=null
    indoor=false
    door_event=0
    for n in 30: slots.append(n)
    for i in LANDMARKS.size():
        var def=LANDMARKS[i]
        slots.erase(def[0])
        var p=anchor(def[0])
        var tower=i==4
        var o=item(2 if tower else 0,2 if tower else i,p,407 if tower else 1160,Vector2(175,172) if tower else Vector2.ZERO)
        var site=place(0,def[1],def[2],def[3],def[4],o)
        if tower:
            item(2,7,p+Vector2(-308,45),154,Vector2(64,59))
            item(2,6,p+Vector2(331,24),180,Vector2(81,45))
        else:
            building(site,820,[.505,.5,.505,.5][i],i)
    for entry in EXITS:
        var base=item(1,8,entry[0],270,Vector2(119,83))
        place(2,entry[1],"撤离站","从这里离开城区，返回人偶工坊。","93f6d1",base)
    # Refill the pool every eight draws so all eight types are represented.
    random.seed=value
    var pool=[]
    for i in COUNT:
        if pool.is_empty(): pool=range(MODULES.size())
        var id=pool.pop_at(random.randi_range(0,pool.size()-1))
        var slot=slots.pop_at(random.randi_range(0,slots.size()-1))
        var p=anchor(slot)+Vector2(random.randi_range(-49,49),random.randi_range(-39,26))
        var side=1 if random.randi()%2 else -1
        var wing=COMPATIBLE[id][random.randi()%COMPATIBLE[id].size()]
        var base=item(1,id,p,734,Vector2.ZERO,side<0)
        var annex=item(2,wing,p+Vector2(side*466,-184),225,Vector2(94,81),side>0)
        var site=place(1,MODULES[id][0],MODULES[id][1],WINGS[wing],"e4c995",base)
        site["annex"]=annex
        var entry=[.50,.50,.50,.50,.49,.50,.5,.52][id]
        building(site,476,1.-entry if base.flip else entry,4+id)

    # Independent scenery stream. Reserve facades, doorways, and continuous
    # cross streets even on empty lots, regardless of expedition seed.
    random.seed=17743
    for slot in 30:
        var center=anchor(slot)
        var taken=[]
        for n in 135:
            var local=Vector2(random.randf_range(-886,886),random.randf_range(-1085,157))
            if absf(local.x)<699 and local.y> -1015: continue
            var p=center+local
            if p.y<145: continue
            var free=true
            for stop in EXITS:
                if p.distance_to(stop[0])<336: free=false
            for v in taken:
                if v.distance_to(p)<154: free=false
            if not free: continue
            taken.append(p)
            var idx=random.randi_range(4,8)
            if random.randf()<(.69 if slot%6<3 else .43):
                idx=random.randi_range(0,3)
                if idx==2 and slot%6>=3: idx=3
            var w=[316,253,290,219,143,224,181,226,163][idx]*random.randf_range(.77,1.17)
            var foot=Vector2(w*.17,w*.15) if idx<4 else Vector2(w*.42,w*.32)
            item(3,idx,p,w,foot,random.randi()%2==0)
            if taken.size()>=18: break
        # Irregular corner clusters leave the middle of the next street open.
        for j in 3:
            var px=center+Vector2((1 if j%2 else -1)*random.randf_range(326,603),random.randf_range(95,170))
            if slot in slots: px.x+=random.randf_range(-285,285)
            item(3,random.randi_range(4,8),px,138,Vector2(55,43),j==1)
    # The unoccupied parcels become salvage yards and pocket gardens.
    for slot in slots:
        var center=anchor(slot)-Vector2(0,413)
        for j in 11:
            var offset=Vector2((j%4-1.5)*287.,(j/4-1)*298.)
            offset+=Vector2(random.randf_range(-64.,64.),random.randf_range(-52.,52.))
            var idx=([0,2,3,4,5] if slot%2 else [3,5,6,7,8])[random.randi()%5]
            item(3,idx,center+offset,random.randf_range(160.,234.),Vector2(44 if idx<4 else 82,34 if idx<4 else 63),j%2==0)
    for j in 66:
        var p=Vector2(116+j*199,8477+random.randf_range(-47,47))
        if absf(p.x-5544)>280: item(3,random.randi_range(0,4),p,238,Vector2(42,40))
    # Limit identical silhouettes in the same patch without changing the seed
    # stream or any footprint. Keep large car wrecks on their original sites.
    var patches={}
    for o in objects:
        if o.sheet!=3: continue
        var region=Vector2i((o.p/830.).floor())
        if not patches.has(region): patches[region]=[]
        var neighbors=patches[region]
        var pool_ids=[0,1,2,3] if o.idx<4 else [4,5,6,8]
        for candidate in pool_ids:
            if not neighbors.any(func(v): return v.idx==o.idx and v.p.distance_squared_to(o.p)<243000.): break
            if o.idx!=7 and not neighbors.any(func(v): return v.idx==candidate): o.idx=candidate
        neighbors.append(o)
    objects.sort_custom(func(a,b):return a.p.y<b.p.y)
    for o in objects:
        if o.r==Vector2.ZERO: continue
        var r=o.r+BODY+Vector2(15,15)
        var lo=cell(o.p-r)
        var hi=cell(o.p+r)
        for y in range(lo.y,hi.y+1):
            for x in range(lo.x,hi.x+1):
                var key=Vector2i(x,y)
                if not buckets.has(key): buckets[key]=[]
                buckets[key].append(o)

static func cell(p):
    return Vector2i((p/384.).floor())

func outside_blocked(p):
    if p.x<BORDER.x or p.y<BORDER.y or p.x>SIZE.x-BORDER.x or p.y>SIZE.y-BORDER.y: return true
    for o in buckets.get(cell(p),[]):
        if ((p-o.p)/(o.r+BODY)).length_squared()<1.: return true
    for site in buildings:
        if site.bounds.grow(10).has_point(p):
            if absf(p.x-site.door.x)<=OPENING and p.y>=site.door.y: continue
            return true
    return false

func step_axis(pos,delta):
    var p=pos+delta
    if indoor:
        var door=active.door
        if p.y>=door.y and absf(p.x-door.x)<=OPENING and delta.y>0.:
            indoor=false
            active=null
            door_event+=1
            return p
        if active.room.blocked(p,door,OPENING): return pos
        return p
    if delta.y<0.:
        for site in buildings:
            if pos.y>=site.door.y and p.y<site.door.y and absf(p.x-site.door.x)<=OPENING:
                if site.room==null:
                    site.room=Room.new()
                    site.room.plan(site,round_seed)
                active=site
                indoor=true
                door_event+=1
                return p
    return pos if outside_blocked(p) else p

func slide(start,travel):
    var pos=start
    var steps=maxi(1,ceili(travel.length()/7.))
    var part=travel/steps
    for i in steps:
        if part.x!=0.: pos=step_axis(pos,Vector2(part.x,0))
        if part.y!=0.: pos=step_axis(pos,Vector2(0,part.y))
    return pos

func nearby(p):
    if indoor: return active
    for site in places:
        var target=site.get("door",site.p)
        if target.distance_to(p)<(238. if not site.has("door") else 150.): return site
    return null
