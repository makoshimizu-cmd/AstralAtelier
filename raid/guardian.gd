extends Node2D
## A sentry is tethered to one cache. Like GreyHarbor's melee enemies it checks
## reach, commits to an attack, then recovers. The wind-up is visible and dodgeable.
const Doll=preload("res://doll.gd")
const RANGE=159.
const RED=Color("ff907d")
const HP_MAX=4
var hp=HP_MAX
var enemy=Doll.new()
var site=null
var maximum=0
var cooldown=0.
var wind=0.
var flash=0.
var hurt=0.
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
    hp=HP_MAX
    hurt=0.
    struck=false
    watch(null)

func watch(building):
    site=building if building!=null and building.style in [1,2,3] and not building.room.defeated else null
    visible=site!=null
    if not visible: return
    position=site.room.target.p+Vector2(56,122)
    maximum=[0,3,4,5][site.style]
    if site.room.guard_hp==0: site.room.guard_hp=maximum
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

func attack(lab,which,dir=Vector2.ZERO):
    var actor=lab.doll
    if which==3 and actor.action in [3,7] and actor.phase>=.45:
        which=7 if actor.action==3 else 8
    elif actor.action>=3: return
    aim=dir.normalized()
    if guarding():
        var auto_aim=lab.city.feet.direction_to(position)
        if aim==Vector2.ZERO or aim.dot(auto_aim)>.68: aim=auto_aim
    if aim.x!=0: actor.facing=int(aim.x<0)
    struck=false
    lab.animate(which)

func guarding():
    return site!=null and not site.room.defeated

func tick(lab,dt):
    hurt=maxf(0.,hurt-dt)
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
        if dist<=reach and (aim==Vector2.ZERO or aim.dot(-to.normalized())>.24):
            var damage=2 if hero.action==8 or (hero.action==10 and hero.has_weapon() and hero.weapon==2) else 1
            if not hero.lost[0] and hero.modules[3][0]==1 and hero.action!=10: damage+=1
            site.room.guard_hp=maxi(0,site.room.guard_hp-damage)
            flash=.28
            hit_text="−%d"%damage
            if site.room.guard_hp==0:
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
            if dist<=RANGE and hero.action not in [4,9]:
                hp-=1
                hurt=.48
                lab.animate(5)
    elif cooldown<=0 and dist<=RANGE:
        wind=.86
    enemy.action=3 if wind>0. or swing>0. else 5 if flash>0. else 0
    if wind>0.: enemy.phase=(1.-wind/.86)*.38
    elif swing>0.: enemy.phase=.38+.62*(1.-swing/.34)
    elif flash>0.: enemy.phase=1.-flash/.28
    else: enemy.phase=fmod(city.clock/3.6,1.)
    enemy.modulate=Color("ff645d") if flash>.14 else Color("eeb1a5")
    enemy.pose()
    queue_redraw()

func _draw():
    if not guarding(): return
    draw_circle(Vector2.ZERO,30,Color("290f1499"))
    if wind>0.:
        draw_circle(Vector2.ZERO,RANGE,Color("dc38262b"))
        draw_arc(Vector2.ZERO,RANGE,0,TAU,90,Color("ff8a6899"),2.,true)
        draw_arc(Vector2.ZERO,RANGE*(1.-wind/.86),0,TAU,90,RED,3.,true)

func hud(lab,city):
    var c=RED if hurt>0 else lab.MINT
    lab.box(Rect2(32,113,241,37),Color("101924ed"))
    lab.text("耐久",49,138,15,c)
    for i in HP_MAX:
        lab.box(Rect2(104+i*39,128,33,7),c if i<hp else Color("4b4551"))
    if not guarding(): return
    var p=city.screen(position-Vector2(0,179))
    p.y=maxf(106.,p.y)
    lab.box(Rect2(p-Vector2(76,21),Vector2(152,36)),Color("190f16ed"),RED)
    lab.text("蓄力  ·  闪避或格挡" if wind>0 else "失控守卫",p.x-76,p.y,15,RED,152)
    lab.box(Rect2(p.x-68,p.y+6,136.*site.room.guard_hp/maximum,4),RED)
    if flash>0: lab.text(hit_text,p.x+80,p.y+40*flash,23,lab.GOLD)

