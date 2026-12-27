extends SceneTree
const Forms=preload("res://forms.gd")
const Grid=preload("res://raid/inventory.gd")
const Lab=preload("res://lab.gd")
var errors=0
var samples=0
var images={}
var min_overlap=500

func _initialize():
    call_deferred("test")

func check(ok,label):
    if not ok:
        errors+=1
        if errors<12: push_error(label)

func grids():
    var source=JSON.parse_string(FileAccess.get_file_as_string(Forms.FILE))
    check(source.cell_px==64 and source.items.size()==54,"manifest")
    for d in source.items:
        var img=Forms.item(d.id).icon.get_image()
        check(img.get_size()==Vector2i(d.grid[0],d.grid[1])*64,d.id+" grid")
        var g=Grid.new()
        var rows=g.mask_of(d.id)
        for y in rows.size():
            for x in rows[y].length():
                var content=img.get_region(Rect2i(x*64,y*64,64,64)).get_used_rect()
                check(content.has_area()==(rows[y][x]=="#"),d.id+" pixel mask")
        if not d.has("mask"): continue
        for turn in 4:
            g.clear()
            check(g.place(d.id,0,0,turn),"rotated "+d.id)
            check(g.used()==(14 if d.get("slot")=="armor" else 4 if d.id.ends_with("boot") else 6),"area")
            var mask=g.mask_of(d.id,turn)
            for y in mask.size():
                for x in mask[y].length():
                    var hole=mask[y][x]=="."
                    check((g.index_at(Vector2i(x,y))<0)==hole,"pick")
                    check(g.place("flesh_core",x,y)==hole,"fill only corners")
            check(g.used()==mask.size()*mask[0].length(),"filled")
            var before=g.contents()
            check(g.auto_sort() and g.contents()==before,"sort")

func opaque(layer,world):
    var pixel=layer.to_local(world)-layer.offset
    var rect=layer.texture.region
    if not Rect2(Vector2.ZERO,rect.size).has_point(pixel): return false
    var atlas=layer.texture.atlas
    if not images.has(atlas): images[atlas]=atlas.get_image()
    return images[atlas].get_pixelv(Vector2i(rect.position+pixel)).a>.5

func samples_for(d):
    for material in 3:
        for style in 3:
            d.skin.armor=style
            d.modules=[material,material,material,[0,1,2],[1,2,0],[2,0,1],[0,1,2]]
            for face in 2:
                d.facing=face
                for action in 12:
                    d.action=action
                    for n in 8:
                        d.phase=n/8.
                        for size in [65,80,105]:
                            d.head_percent=size
                            d.pose()
                            samples+=1
                            for name in ["coat","portrait","skirt"]:
                                check((d.layers[name].scale.x<0)==bool(face),"facing "+name)
                            if action<3:
                                var overlap=0
                                for x in range(-16,17,3):
                                    for y in range(-25,6,3):
                                        var p=d.bones.neck.to_global(Vector2(x,y))
                                        if opaque(d.layers.coat,p) and opaque(d.layers.portrait,p): overlap+=1
                                min_overlap=mini(overlap,min_overlap)
                                check(overlap>=5,"collar "+str([material,style,face,action,n,size,overlap]))
                            if style:
                                for k in 4:
                                    var id=d.KEYS[k]+"1"
                                    var layer=d.layers[id+"Skin"]
                                    check(layer.get_parent()==d.bones[id] and layer.texture.resource_name.begins_with(Forms.PREFIX[style-1]),"attachment "+id)
    d.weapon=2
    for face in 2:
        d.facing=face
        for action in 11:
            d.action=action
            for n in 40:
                d.phase=n/40.
                d.pose()
                var local=d.bones.grip.to_local(d.bones.la2.to_global(Vector2(0,15)))
                check(absf(local.x)<.2 and absf(absf(local.y)-48.)<.2,"staff grip "+str([face,action,n,local]))
                check(d.layers.tool.z_index<mini(d.layers.ra2Skin.z_index,d.layers.la2Skin.z_index),"tool z")
    for mask in 16:
        for k in 4: d.lost[k]=bool(mask&(1<<k))
        for action in 12:
            d.action=action
            d.pose()
            if d.lost[0] or d.lost[1]: check(not d.has_weapon() and not d.layers.tool.visible,"two arms required")
            for k in 4:
                for n in 3:
                    check(d.layers[d.KEYS[k]+str(n)+"Skin"].visible!=d.lost[k],"detached equipment")

func test():
    if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/formtest/"):
        push_error("Use isolated APPDATA under .godot/formtest")
        quit(1)
        return
    grids()
    var lab=Lab.new()
    root.add_child(lab)
    lab.set_process(false)
    var d=lab.doll
    var hall=lab.hall
    var old=lab.record()
    old.erase("plain")
    old.erase("armor")
    lab.command("suit1")
    lab.command("item2")
    check(d.skin.armor==1 and d.weapon==2,"equip")
    var data=JSON.parse_string(JSON.stringify(lab.record()))
    check(lab.apply_record(old) and not d.skin.basic(),"legacy")
    check(lab.apply_record(data) and d.skin.basic() and d.skin.armor==1 and d.weapon==2,"editor save")
    hall.state.add(lab.record(),false)
    hall.initialized=true
    hall.enter()
    hall.open(2)
    hall.run("wardrobe")
    hall.run("suit2")
    hall.run("equip1")
    var loaded=hall.State.new()
    loaded.start({})
    check(loaded.current().armor==2 and loaded.current().weapon==1 and loaded.stock==48,"workshop save")
    hall.leave(false)
    check(d.skin.armor==2,"editor entry")
    lab.command("suit0")
    check(hall.state.current().armor==2,"independent editor")
    hall.enter()
    hall.leave(true)
    check(d.skin.basic() and d.skin.armor==2 and d.weapon==1 and lab.exploring,"field")
    hall.state.pending=false
    hall.state.save()
    samples_for(d)
    print("Forms samples: ",samples," | min overlap: ",min_overlap," | failures: ",errors)
    quit(int(errors>0))
