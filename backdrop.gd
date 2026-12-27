extends Node2D
const CENTER = Vector2(720,395)
const ORE = Color("dcc18a")
const FOG = Color("759ea9")
var field := false

func ring(p,r,c,w=1.0,start=0.0,span=TAU):
    draw_arc(p,r,start,start+span,192,c,w,true)

func star(p,r,c):
    var points = PackedVector2Array()
    for i in 8:
        points.append(p+Vector2.from_angle(i*PI/4)*(r if i%2==0 else r*.26))
    draw_colored_polygon(points,c)

func _draw():
    draw_rect(Rect2(-5,-5,1450,910),Color("0c111d"))
    for i in 151:
        var v = i/150.0
        draw_circle(CENTER,850-850*v,Color("0c111d").lerp(Color("224051"),v*v))
    var rnd = RandomNumberGenerator.new()
    rnd.seed = 992
    for i in 470:
        var p=Vector2(rnd.randf_range(0,1440),rnd.randf_range(0,900))
        var color = Color(ORE if i%3 else FOG,rnd.randf_range(.09,.56))
        if i%9: draw_circle(p,rnd.randf_range(.4,1.5),color)
        else: star(p,rnd.randf_range(1.2,4.2),color)
    if field:
        for i in range(-20,21):
            for s in [-1,1]:
                var p = Vector2(720+i*135,0)
                draw_line(p,p+Vector2(1500*s,900),Color(FOG,.14),1.2,true)
        return
    for i in [201,207,250,264,269,306,341,343]:
        ring(CENTER,i,Color(ORE,.21 if i in [269,207] else .10))
    for i in 120:
        var dir = Vector2.from_angle(i*TAU/120)
        var major = i%10==0
        draw_line(CENTER+dir*250,CENTER+dir*(267 if major else 259 if i%2==0 else 254),Color(ORE,.39 if major else .23),1.2,true)
        if major:
            ring(CENTER+dir*269,6,Color(ORE,.62))
            star(CENTER+dir*269,5,ORE)
            draw_line(CENTER+dir*200,CENTER+dir*244,Color(ORE,.19),1,true)
            draw_line(CENTER+dir*207,CENTER+dir.rotated(PI/3)*207,Color(ORE,.11),1,true)
            ring(CENTER,277,Color(ORE,.3),1.5,i*TAU/120+.085,PI/6-.17)
    for s in [-1,1]:
        var p = CENTER+Vector2(307*s,0)
        ring(p,15,Color(ORE,.48))
        ring(p,20,Color(ORE,.24))
        star(p,13,ORE)
        draw_line(p+Vector2(0,26),p+Vector2(0,92),Color(ORE,.27))
        star(p+Vector2(0,99),4,ORE)
    draw_set_transform(Vector2(720,659),0,Vector2(1,.148))
    for r in [149,168,177,222]:
        ring(Vector2.ZERO,r,Color(ORE,.43),2.8)
    for i in 44:
        draw_circle(Vector2.ZERO,150-i*2.6,Color(.01,.02,.05,.032))
    for i in 8:
        star(Vector2.from_angle(i*PI/4)*173,11,ORE)
    draw_set_transform(Vector2.ZERO)
