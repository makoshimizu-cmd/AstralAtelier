extends RefCounted
## Rooms occupy their facade footprint. The street and its actors are not
## queried from here. Indoor records live for the lifetime of the expedition.
const MATERIAL = [0,1,2,3,1,0,1,1,2,2,2,2]
const PURPOSE = ["住院部","百货大厅","候车大厅","样本室","起居室","诊疗室","杂货铺","餐厅","维修间","停车棚","货仓","加工间"]
const W = [84,111,107,143,145,156,159,116,172]
const SMALL = [
    [0,5,8,7], [1,0,1,0], [4,4,3,7], [3,5,5,4],
    [6,7,7,6], [7,8,7,7], [7,7,7,6], [6,6,7,6]]
var rect:Rect2
var fittings=[]
var barriers=[]
var scanned=false
var loot=null
var defeated=false
var guard_parts=[]
var pattern=0
var target
var floor_id=0
var label=""
var style=0

func prop(id,x,y,k=1.):
    var width=W[id]*k
    var p=rect.position+Vector2(x,y)*rect.size
    var depth=[74.,43.,44.,48.,56.,49.,55.,51.,60.][id]
    var o={"sheet":4,"idx":id,"w":width,"p":p,"r":Vector2(width*.46,depth*k),"flip":false}
    fittings.append(o)
    barriers.append(Rect2(p-o.r-Vector2(14,9),o.r*2.+Vector2(28,18)))
    return o

func rail(x,y,w):
    var p=rect.position+Vector2(x,y)*rect.size
    var o={"sheet":5,"idx":6,"w":w,"p":p,"r":Vector2(w*.5,14),"flip":false}
    fittings.append(o)
    barriers.append(Rect2(p-Vector2(w*.5+15,21),Vector2(w+30,42)))

func plan(site,number):
    rect=site.bounds
    style=site.style
    floor_id=MATERIAL[style]
    label=PURPOSE[style]
    match style:
        0:
            for x in [.105,.245,.75,.89]:
                prop(0,x,.21)
                prop(0,x,.478)
            prop(1,.48,.12)
            rail(.18,.64,279)
            rail(.82,.64,279)
            prop(8,.18,.86)
            target=prop(1,.81,.86)
        1:
            for x in [.13,.32,.68,.87]:
                prop(4,x,.14)
            for x in [.14,.86]:
                prop(5,x,.44)
                prop(3,x,.77)
            prop(7,.32,.75)
            prop(8,.68,.53)
            target=prop(3,.48,.38,1.14)
        2:
            for y in [.30,.57]:
                for x in [.16,.37,.73]: prop(8,x,y)
            for x in [.12,.26,.87]: prop(7,x,.84)
            prop(6,.88,.14)
            target=prop(7,.53,.12)
        3:
            for x in [.11,.29,.71,.89]: prop(2,x,.16,1.06)
            rail(.19,.38,278)
            rail(.81,.38,278)
            prop(6,.15,.67)
            prop(1,.86,.74)
            prop(2,.67,.65,1.12)
            target=prop(6,.49,.17)
        _:
            var ids=SMALL[style-4].duplicate()
            if (number+int(site.p.x))%2: ids.reverse()
            prop(ids[0],.16,.24,.93)
            target=prop(ids[1],.52,.21,.92)
            prop(ids[2],.84,.24,.88)
            var far=.82 if site.door.x<rect.get_center().x else .16
            prop(ids[3],far,.71,.88)
            if style==7:
                prop(5,.49,.56,.82)
            elif style==9:
                var car={"sheet":3,"idx":7,"w":192.,"p":rect.position+rect.size*Vector2(.48,.61),"r":Vector2(82,57),"flip":false}
                fittings.append(car)
                barriers.append(Rect2(car.p-Vector2(99,66),Vector2(198,132)))
    fittings.sort_custom(func(a,b):return a.p.y<b.p.y)

func blocked(p,door,half_width):
    if p.x<rect.position.x+32 or p.x>rect.end.x-32 or p.y<rect.position.y+28: return true
    if p.y>rect.end.y-29 and absf(p.x-door.x)>half_width: return true
    for box in barriers:
        if box.has_point(p): return true
    return false

func in_reach(p):
    return p.distance_to(target.p)<146.
