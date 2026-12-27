extends SceneTree
const Lab=preload("res://lab.gd")
const Doll=preload("res://doll.gd")
const Forms=preload("res://forms.gd")
const DIR="res://preview/forms/"
var lab
var actors=[]
var motion=false
func _initialize(): call_deferred("run")

func board():
    lab.box(Rect2(0,0,1440,900),Color("111b29"))
    for i in 3:
        var x=240+480*i
        var tint=Lab.COLORS[i]
        lab.panel(x-221,24,442,852)
        lab.text(["01   /   F L E S H","02   /   M A C H I N E","03   /   S C U L P T E D"][i],x-190,69,15,tint,380,lab.latin)
        lab.text(Lab.MATERIAL[i]+"   ·   "+(["行走","奔跑","格挡"][i] if motion else ["茜红","乌铜","月白"][i]),x-190,112,28,Lab.WHITE,380,lab.serif)
        if not motion:
            lab.text("基础素体",x-180,482,18,tint,360)
            lab.text("巡林",x-191,837,18,Lab.GOLD,160)
            lab.text("誓银",x+31,837,18,Lab.GOLD,160)
        else:
            lab.text("巡林   /   朝右",x-180,482,18,tint,360)
            lab.text("誓银   /   朝左",x-180,837,18,Lab.GOLD,360)

func snap(file):
    lab.ui.queue_redraw()
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(DIR+file+".png")

func run():
    lab=Lab.new()
    root.add_child(lab)
    lab.set_process(false)
    lab.doll.hide()
    lab.ui.draw.disconnect(lab.draw_ui)
    lab.ui.z_index=-60
    lab.ui.draw.connect(board)
    for i in 3:
        for j in 3:
            var d=Doll.new()
            d.modules=[i,i,i,[i,i,i],[i,i,i],[i,i,i],[i,i,i]]
            d.skin.plain=true
            d.skin.armor=j
            lab.add_child(d)
            d.position=Vector2(240+480*i+[0,-111,111][j],311 if j==0 else 672)
            d.scale=Vector2.ONE*(.62 if j==0 else .61)
            d.facing=int(j==2)
            actors.append(d)
            d.pose()
    await snap("lineup")
    motion=true
    for i in 3:
        actors[i*3].hide()
        for j in [1,2]:
            var d=actors[i*3+j]
            d.position=Vector2(240+480*i,311 if j==1 else 672)
            d.action=[1,2,9][i]
            d.phase=[.18,.27,.39][i]
            d.scale=Vector2.ONE*.61
            d.pose()
    await snap("motion")
    if not "--movie" in OS.get_cmdline_user_args():
        for i in 3:
            for j in [1,2]:
                var d=actors[i*3+j]
                d.action=[0,1,10][i]
                d.weapon=j
                d.facing=int(i==1)
                d.pose()
        lab.ui.draw.disconnect(board)
        lab.ui.draw.connect(weapons_board)
        await snap("weapons")
        lab.ui.draw.disconnect(weapons_board)
        lab.ui.draw.connect(board)
    if "--movie" in OS.get_cmdline_user_args():
        await record_motion()
        quit()
        return
    for d in actors: d.hide()
    lab.ui.draw.disconnect(board)
    lab.ui.draw.connect(lab.draw_ui)
    lab.ui.z_index=0
    lab.doll.show()
    lab.layout()
    lab.command("suit1")
    lab.command("set1")
    lab.command("item2")
    lab.doll.pose()
    await snap("mix")
    lab.command("suit0")
    lab.hall.state.add(lab.record(),false)
    lab.hall.initialized=true
    lab.hall.enter()
    lab.hall.open(2)
    lab.hall.run("wardrobe")
    lab.hall.state.current().armor=2
    lab.hall.state.current().weapon=1
    await snap("wardrobe")
    lab.hall.hide()
    lab.ui.draw.disconnect(lab.draw_ui)
    lab.ui.draw.connect(grid_board)
    await snap("grid")
    quit()

func weapons_board():
    lab.box(Rect2(0,0,1440,900),Color("111b29"))
    for i in 3:
        var x=240+480*i
        lab.panel(x-221,24,442,852)
        lab.text(Lab.MATERIAL[i]+"   ·   "+["待机","行走","施法"][i],x-190,88,26,Lab.COLORS[i],380,lab.serif)
        lab.text("单手   /   赤羽剑",x-180,482,18,Lab.GOLD,360)
        lab.text("双手   /   月轮杖",x-180,837,18,Lab.MINT,360)

func grid_board():
    lab.box(Rect2(0,0,1440,900),Color("111b29"))
    lab.text("装备占格     /     64 × 64 px",0,148,32,Lab.GOLD,1440,lab.serif)
    for i in 2:
        var pack=preload("res://raid/pack_view.gd").new()
        var prefix=Forms.PREFIX[i]+"_"
        var x=256+i*544
        lab.panel(x-50,217,484,470)
        lab.text(Forms.SETS[i+1],x,282,28,Lab.WHITE,384,lab.serif)
        pack.bag.place(prefix+"armor",0,0)
        pack.bag.place("field_blade",4,0)
        pack.bag.place(["flesh_core","sculpted_core"][i],0,3)
        pack.bag.place(["flesh_hand","sculpted_hand"][i],3,3)
        pack.draw_grid(lab,pack.bag,Vector2(x,326))
        lab.text("整套防具   14 格      /      赤羽剑   3 格",x,643,16,Lab.MINT,384)
    lab.text("防具只占一个装备栏。收纳时，左右空角各能放一件单格物品。",0,762,19,Lab.MUTED,1440)

func track():
    lab.box(Rect2(0,0,1440,900),Color("101a27"))
    lab.text("星律人偶工坊    /    移动与穿戴",61,70,31,Lab.GOLD,0,lab.serif)
    lab.text("血肉   ·   机械   ·   塑造",1048,68,18,Lab.MUTED,320)
    for i in 3:
        var y=239+i*256
        lab.panel(54,y-129,1332,239)
        lab.line(Vector2(279,y+87),Vector2(1350,y+87),Color("425365"))
        for tick in 33:
            var x=290+tick*33
            lab.line(Vector2(x,y+87),Vector2(x,y+(78 if tick%4==0 else 83)),Color("425365"))
        lab.text(Forms.SETS[i],78,y-24,30,Lab.COLORS[i],168,lab.serif)
        lab.text(Lab.MATERIAL[i]+"   /   "+Forms.NAMES[0][i],78,y+20,17,Lab.WHITE,168)
        lab.line(Vector2(259,y-66),Vector2(259,y+46),Color("655b49"))

func record_motion():
    var dir="res://.godot/forms_film/"
    DirAccess.make_dir_recursive_absolute(dir)
    lab.ui.draw.disconnect(board)
    lab.ui.draw.connect(track)
    lab.ui.queue_redraw()
    var cast=[]
    for d in actors: d.hide()
    for i in 3:
        var d=actors[i*4]
        d.show()
        d.weapon=i
        d.position=Vector2(366,239+i*256)
        d.scale=Vector2.ONE*.43
        d.action=0
        d.facing=0
        d.phase=0.
        d.pose()
        cast.append(d)
    var frame=0
    for step in [[0,14,0],[1,67,0],[2,33,0],[0,16,0],[1,67,1],[2,33,1],[0,16,1]]:
        for d in cast:
            d.capture_pose()
            d.action=step[0]
            d.facing=step[2]
            if d.action==1: d.phase=.25
        for f in step[1]:
            for d in cast:
                var time=1./30.
                d.phase=fmod(d.phase+time*Doll.Motion.FIELD_RATE[d.action]/Doll.DURATIONS[d.action],1.)
                d.position.x+=time*Doll.Motion.TRAVEL_SPEED[d.action]*d.scale.x/Doll.Motion.FIELD_SCALE*(1-2*d.facing)
                d.pose(smoothstep(0.,1.,(f+1)/4.))
            await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_png(dir+"%03d.png"%frame)
            frame+=1
