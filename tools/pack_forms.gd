extends SceneTree
## Pack the original transparent sheets for the shared 64 px inventory and rig.
const DIR = "res://art/forms/"
const CELL = 64
const TYPES = ["flesh","machine","sculpted","ranger","knight","field"]
const NAMES = ["血肉","机械","塑造","巡林","誓银",""]
# Part id, name, grid, optional packed bounds & occupied rows.
const BODY = [
    ["head","头部",3,3],["chest","躯干",2,2],["hip","腰胯",2,2],["core","核心",1,1]
]
const LIMBS = [
    ["upper","上臂",1,2],["lower","前臂",1,2],["hand","手掌",1,1],
    ["joint","关节",1,1],["thigh","大腿",1,2],["shin","小腿",1,2],["foot","足部",1,1]
]
const GEAR = [
    ["coat","胸甲",4,2,Rect2i(30,3,177,104),["####",".##."]],
    ["skirt","腰甲",3,2],["cuff","护臂",1,2],
    ["boot","长靴",2,3,Rect2i(4,6,93,175),["#.","#.","##"]]
]
var items = []
var layers = {}

func sheet(file,xs,ys,parts,first):
    var src=Image.load_from_file("res://tools/form_sources/"+file+".png")
    for row in ys.size()-1:
        for col in parts.size():
            var cut=src.get_region(Rect2i(xs[col],ys[row],xs[col+1]-xs[col],ys[row+1]-ys[row]))
            # Reject the faint atlas haze before measuring the edge of each sprite.
            for y in cut.get_height():
                for x in cut.get_width():
                    var c=cut.get_pixel(x,y)
                    if c.a<.10: cut.set_pixel(x,y,Color.TRANSPARENT)
            pack(cut.get_region(cut.get_used_rect()),parts[col],first+row)

func pack(image,part,family):
    var id=TYPES[family]+"_"+part[0]
    var size=Vector2i(part[2],part[3])*CELL
    var dest=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
    var scale=minf(float(size.x-8)/image.get_width(),float(size.y-8)/image.get_height())
    var fit=Vector2i((Vector2(image.get_size())*scale).round())
    var box=Rect2i((size-fit)/2,fit) if part.size()==4 else part[4]
    image.resize(box.size.x,box.size.y,Image.INTERPOLATE_LANCZOS)
    dest.blit_rect(image,Rect2i(Vector2i.ZERO,box.size),box.position)
    var path=DIR+id+".png"
    var item={"id":id,"name":NAMES[family]+part[1],"type":"layer" if family>=3 else "body",
        "grid":[part[2],part[3]],"path":path,"region":[box.position.x,box.position.y,box.size.x,box.size.y]}
    if family==5 or part[0]=="armor":
        item.type="equipment"
        item.slot="weapon" if family==5 else "armor"
        if family==5: item.hands=1 if part[0]=="blade" else 2
    if part.size()>4:
        item.mask=part[5]
        for y in part[3]:
            for x in part[2]:
                if item.mask[y][x]==".":
                    var blank=Rect2i(x*CELL,y*CELL,CELL,CELL)
                    assert(dest.get_region(blank).get_used_rect().size==Vector2i.ZERO,"spill "+id)
    var err=dest.save_png(path)
    assert(err==OK)
    items.append(item)
    if item.type=="layer": layers[id]=dest

func armor_icon(family):
    var icon=Image.create_empty(256,256,false,Image.FORMAT_RGBA8)
    for piece in [["boot",65,148,61,102,true],["boot",130,148,61,102,false],
            ["cuff",8,62,46,94,true],["cuff",202,62,46,94,false],
            ["coat",50,4,156,127,false],["skirt",44,101,168,91,false]]:
        var name=TYPES[family]+"_"+piece[0]
        var layer=layers[name]
        layer=layer.get_region(layer.get_used_rect())
        if piece[5]: layer.flip_x()
        layer.resize(piece[3],piece[4],Image.INTERPOLATE_LANCZOS)
        icon.blend_rect(layer,Rect2i(Vector2i.ZERO,layer.get_size()),Vector2i(piece[1],piece[2]))
    pack(icon,["armor","套装",4,4,Rect2i(0,0,256,256),["####","####","####",".##."]],family)

func _initialize():
    sheet("body",[0,484,815,1220,1536],[0,338,683,1024],BODY,0)
    sheet("limbs",[0,282,510,749,973,1205,1420,1774],[0,285,585,887],LIMBS,0)
    sheet("hands",[0,428,845,1254],[0,418,835,1254],[["palm","掌心",1,1],["hold","外握",1,1],["grasp","内握",1,1]],0)
    sheet("gear",[0,474,1013,1370,1774],[0,430,887],GEAR,3)
    for family in [3,4]: armor_icon(family)
    sheet("weapons",[0,599,1254],[0,1254],[
        ["blade","赤羽剑",1,3],
        ["staff","月轮杖",3,4,Rect2i(54,3,84,248),["###",".#.",".#.",".#."]]],5)
    var out=FileAccess.open(DIR+"items.json",FileAccess.WRITE)
    out.store_line('{"cell_px":64,"items":[')
    for i in items.size():
        out.store_line("  "+JSON.stringify(items[i],"",false)+("," if i<items.size()-1 else ""))
    out.store_line("]}")
    print("Packed ",items.size()," parts")
    quit(int(items.size()!=54))
