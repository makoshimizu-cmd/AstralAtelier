extends Node2D
## A sentry is tethered to one cache. Like GreyHarbor's melee enemies it checks
## reach, commits to an attack, then recovers. The wind-up is visible and dodgeable.
const Doll=preload("res://doll.gd")
const RANGE=159.
const RED=Color("ff907d")
const Body=preload("res://raid/condition.gd")
const View=preload("res://raid/condition_view.gd")
# target zone, damage kind, power. Wind-up announces a committed target.
const MOVES=[[0,1,1.],[5,0,1.],[0,1,1.],[2,0,1.4],[4,2,1.],[5,3,1.],[3,1,1.],[1,1,1.],[4,2,1.]]
var parts=[]
var freed=[]
var target=5
var move=[]
var locked=5
var impact_kind=0
var failed_save=false
var enemy=Doll.new()
var site=null

var cooldown=0.
var wind=0.
var flash=0.
var struck=false
var aim=Vector2.ZERO
var swing=0.
var hit_text=""
var fade=0.

func _ready():
    enemy.modules=[1,1,0,[1,1,1],[1,1,1],[1,1,1],[1,1,1]]
    enemy.weapon=1
    enemy.scale=Vector2.ONE*.27
    enemy.position=Vector2(0,-53)
    add_child(enemy)
    visible=false

func reset():
    if parts.is_empty(): parts=Body.init({})
    freed=[]
    failed_save=false
    target=5
    move=[]
    struck=false
    wind=0.
    watch(null)

func watch(building):
    wind=0.
    site=building if building!=null and building.style in [1,2,3] and not building.room.defeated else null
    visible=site!=null
    if not visible: return
    position=site.room.target.p+Vector2(56,122)
    if site.room.guard_parts.is_empty(): site.room.guard_parts=Body.init({})
    Body.apply(enemy,site.room.guard_parts)
    target=5
    move=[]
    cooldown=.6
    wind=0.
    flash=0.
    swing=0.
    fade=0.
    enemy.action=0
    enemy.phase=0.
    enemy.modulate=Color("eeb1a5")
    enemy.pose()
    queue_redraw()

func checkpoint(lab):
    Body.apply(lab.doll,parts)
    var state=lab.hall.state
    state.current().lost=Body.flags(parts)
    failed_save=not state.save()

func release(lab,i):
    var r=lab.hall.state.current()
    if i>=4 or parts[i].gone: return
    var mats=r.parts[i+3]
    freed.append({"id":(i+3)*3+mats[0],"parts":mats.duplicate(),"health":parts[i].duplicate()})
    parts[i].gone=true
    parts[i].hp=0
    checkpoint(lab)

func attack(lab,which,dir=Vector2.ZERO):
    var actor=lab.doll
    if which==3 and actor.action in [3,7] and actor.phase>=.45:
        which=7 if actor.action==3 else 8
    elif actor.action>=3: return
    aim=dir.normalized()
    if guarding():
        var auto_aim=lab.city.feet.direction_to(position)
        if aim==Vector2.ZERO or aim.dot(auto_aim)>.68:
            aim=auto_aim if parts[4].hp>=40 else Vector2(actor.facing*-2+1,0) if aim==Vector2.ZERO else aim
    locked=target
    impact_kind=3 if which==10 else 2 if which==7 else 1 if actor.has_weapon() and actor.weapon==1 else 0
    if aim.x!=0: actor.facing=int(aim.x<0)
    struck=false
    lab.animate(which)

func guarding():
    return site!=null and not site.room.defeated

func tick(lab,dt):
    if not visible: return
    var city=lab.city
    var hero=lab.doll
    var to=city.feet-position
    var dist=to.length()
    if fade>0.:
        fade=maxf(0.,fade-dt)
        enemy.phase=1.-fade/.78
        enemy.modulate.a=minf(1.,fade*3.)
        enemy.pose()
        if fade<=0.: visible=false
        return
    cooldown-=dt
    flash=maxf(0.,flash-dt)
    swing=maxf(0.,swing-dt)
    enemy.facing=int(to.x<0)
    if not struck and hero.action in [3,7,8,10] and hero.phase>=(.48 if hero.action in [8,10] else .32):
        struck=true
        var reach=244. if hero.action==10 else 148. if hero.has_weapon() else 122.
        reach*=.8+.2*Body.factor(parts[4])
        if dist<=reach and (aim==Vector2.ZERO or aim.dot(-to.normalized())>.24):
            var power=2.2 if hero.action==8 else 1.0
            if hero.action==10 and hero.has_weapon() and hero.weapon==2: power=1.6
            if not hero.lost[0] and hero.modules[3][0]==1 and hero.action!=10: power+=1.
            power*=[1.,1.,.85,.75][site.style]
            var other=site.room.guard_parts
            var i=5 if other[locked].gone else locked
            var prior=other[i].hp
            Body.hit(other,i,impact_kind,power)
            Body.apply(enemy,other)
            flash=.28
            hit_text=Body.NAMES[i]+" −%d"%(prior-other[i].hp)
            if Body.fatal(other):
                site.room.defeated=true
                wind=0.
                fade=.78
                enemy.action=6
                enemy.phase=0.
                city.announce("守卫停机  ·  靠近金色标记按 E 搜查")
                queue_redraw()
                return
    if wind>0.:
        wind=maxf(0.,wind-dt)
        if wind<=0.:
            cooldown=1.12
            swing=.34
            if dist<=attack_range() and hero.action not in [4,9] and not parts[move[0]].gone:
                var power=move[2]*(.65 if enemy.arms_gone() else .8 if enemy.lost[0] else Body.factor(site.room.guard_parts[0]))
                city.announce(Body.hit(parts,move[0],move[1],power))
                checkpoint(lab)
                lab.animate(5)
    elif cooldown<=0 and dist<=attack_range():
        var seq=site.room.pattern
        site.room.pattern+=1
        move=MOVES[seq%MOVES.size()].duplicate()
        if seq>=MOVES.size(): move=[5,3,1.]
        if parts[move[0]].gone: move=[5,0,1.]
        wind=.86
    enemy.action=3 if wind>0. or swing>0. else 5 if flash>0. else 0
    if wind>0.: enemy.phase=(1.-wind/.86)*.38
    elif swing>0.: enemy.phase=.38+.62*(1.-swing/.34)
    elif flash>0.: enemy.phase=1.-flash/.28
    else: enemy.phase=fmod(city.clock/3.6,1.)
    enemy.modulate=Color("ff645d") if flash>.14 else Color("eeb1a5")
    enemy.pose()
    queue_redraw()

func attack_range():
    var r=RANGE
    if enemy.lost[0]: r-=24
    if enemy.lost[1]: r-=12
    if enemy.leg_one() or enemy.legs_gone(): r-=26
    return r

func _draw():
    if not guarding(): return
    draw_circle(Vector2.ZERO,30,Color("290f1499"))
    if wind>0.:
        draw_circle(Vector2.ZERO,attack_range(),Color("dc38262b"))
        draw_arc(Vector2.ZERO,attack_range(),0,TAU,90,Color("ff8a6899"),2.,true)
        draw_arc(Vector2.ZERO,attack_range()*(1.-wind/.86),0,TAU,90,RED,3.,true)

func hud(lab,city):
    View.compact(lab,parts,32,120,"结构诊断    /    P",move[0] if wind>0 else -1)
    if not guarding(): return
    View.compact(lab,site.room.guard_parts,1164,120,"守卫    /    点击锁定部位",target,true)
    var p=city.screen(position-Vector2(0,179))
    p.y=maxf(106.,p.y)
    var msg=Body.TYPES[move[1]]+"  →  "+Body.NAMES[move[0]] if wind>0 else "失控守卫"
    lab.box(Rect2(p-Vector2(76,21),Vector2(152,36)),Color("190f16ed"),RED)
    lab.text(msg,p.x-76,p.y+1,16,RED,152)
    if wind>0: lab.box(Rect2(p.x-68,p.y+6,136.*(1.-wind/.86),4),RED)
    if flash>0: lab.text(hit_text,p.x+80,p.y+40*flash,21,lab.GOLD)

