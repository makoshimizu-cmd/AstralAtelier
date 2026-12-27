extends SceneTree
## Compare the actual source regions used at runtime. All samples face screen right.
const Lab = preload("res://lab.gd")
var lab
var skin
func _initialize():
    call_deferred("run")

func run():
    lab=Lab.new()
    root.add_child(lab)
    lab.set_process(false)
    lab.doll.hide()
    lab.backdrop.hide()
    skin=lab.doll.skin
    lab.ui.draw.disconnect(lab.draw_ui)
    lab.ui.draw.connect(draw_sheet)
    lab.ui.queue_redraw()
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png("res://preview/origins/variants.png")
    quit()

func draw_sheet():
    var ui=lab.ui
    lab.box(Rect2(0,0,1440,900),Color("0c131f"))
    lab.text("星律人偶工坊   /   手与足",56,71,31,Lab.WHITE,0,lab.serif)
    lab.text("朝右视角     ·     右侧肢体靠近镜头",1012,67,18,Lab.GOLD,380)
    lab.line(Vector2(52,98),Vector2(1388,98),Color("786953"))
    var list=["hand","palm","hold","grasp","foot","foot_inner"]
    var titles=["右手  ·  手背","左手  ·  掌心","右手  ·  外握","左手  ·  内握","右足  ·  外侧","左足  ·  内侧"]
    for j in 6:
        lab.text(titles[j],165+204*j,152,20,Lab.GOLD,190)
    for m in 3:
        var y=184+222*m
        lab.panel(51,y,1338,202)
        lab.text(Lab.MATERIAL[m],62,y+110,23,Lab.COLORS[m],104,lab.serif)
        for j in 6:
            var x=165+204*j
            var art=list[j]
            var sprite=skin.texture(art,m)
            var size_px=skin.frame(art,m).size* (2.5 if j>=4 else 3.15)
            ui.draw_set_transform(Vector2(x+95,y+100),0,Vector2(-1 if j==0 else 1,1))
            ui.draw_texture_rect(sprite,Rect2(-size_px*.5,size_px),false)
            ui.draw_set_transform(Vector2.ZERO)
            if j%2==0:
                lab.line(Vector2(x-5,y+34),Vector2(x-5,y+168),Lab.EDGE)
