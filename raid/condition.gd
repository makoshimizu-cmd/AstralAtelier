extends RefCounted
## Slot order follows Doll.lost, then the two vital modules. Core shares the torso.
const NAMES=["右臂","左臂","右腿","左腿","头部","躯干"]
const SLOTS=[3,4,5,6,0,1]
const ORDER=[4,5,0,1,2,3]
const TYPES=["钝击","劈砍","穿刺","能量"]
const IMPACT=[ [32,26], [68,5], [48,10], [40,8] ]
const FEES=[1,2,5]

static func fresh():
    return {"hp":100,"cap":100,"gone":false}

static func init(record):
    if not record.has("health"):
        var lost=record.get("lost",[false,false,false,false])
        record.health=[]
        for i in 6:
            var p=fresh()
            if i<4 and lost[i]:
                p.gone=true
                p.hp=0
            record.health.append(p)
    return record.health

static func valid(parts):
    if not parts is Array or parts.size()!=6: return false
    for i in 6:
        var p=parts[i]
        if not p is Dictionary or not p.get("hp") is int or not p.get("cap") is int or not p.get("gone") is bool: return false
        if p.cap<1 or p.cap>100 or p.hp>p.cap or p.hp< -100 or (p.gone and (i>=4 or p.hp>0)): return false
    return true

static func fatal(parts):
    return parts[4].hp<=0 or parts[5].hp<=0

static func flags(parts):
    var result=[]
    for i in 4: result.append(parts[i].gone or parts[i].hp<=0)
    return result

static func apply(actor,parts):
    actor.lost=flags(parts)
    for i in 4: actor.limp[i]=actor.lost[i] and not parts[i].gone

static func status(p):
    if p.gone: return "脱落"
    if p.hp<=0: return "失能"
    if p.hp<40: return "重损"
    if p.hp<70: return "受损"
    return "磨损" if p.cap<100 else "完好"

static func factor(p):
    return .6 if p.hp<40 else .84 if p.hp<70 else 1.0

static func speed(parts):
    var rate=1.
    for i in [2,3]:
        if parts[i].hp>0: rate*=factor(parts[i])
    return rate

static func hit(parts,i,kind,power=1.):
    if parts[i].gone or fatal(parts): return ""
    var p=parts[i]
    var before=p.hp
    var mult=power*(1.16 if i!=5 and parts[5].hp<40 else 1.)
    if (kind==2 and i==4) or (kind==3 and i==5): mult*=1.35
    var wear=roundi(IMPACT[kind][1]*mult)
    p.cap=maxi(1,p.cap-wear)
    p.hp=maxi(-100,mini(p.cap,p.hp-roundi(IMPACT[kind][0]*mult)))
    if i<4 and p.hp<0:
        var chance=-p.hp*(1.5 if kind==1 else .75)
        p.gone=p.hp<=-100 or randf()*100<chance
    return "%s  %s  −%d  ·  %s"%[TYPES[kind],NAMES[i],before-p.hp,"毁坏" if i>=4 and p.hp<=0 else status(p)]

static func repair(p,grade):
    if p.gone or p.hp==p.cap and (grade==0 or p.cap>=95): return false
    if grade==0:
        p.hp=mini(p.cap,p.hp+40)
    else:
        var amount=6 if grade==1 else 22
        p.cap=maxi(p.cap,mini(95,p.cap+amount))
        p.hp=p.cap
    return true
