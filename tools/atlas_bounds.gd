extends SceneTree
## Read-only guide for selecting Godot AtlasTexture regions in a transparent sheet.
func _initialize():
    for path in OS.get_cmdline_user_args():
        var img = Image.load_from_file(path)
        var boxes: Array[Rect2i] = []
        print(path,"  ",img.get_size(),"  ",img.detect_alpha())
        for y in img.get_height():
            var start = -1
            for x in img.get_width()+1:
                if x<img.get_width() and img.get_pixel(x,y).a8>=35:
                    if start<0: start=x
                elif start>=0:
                    var run=Rect2i(start,y,x-start,1)
                    for j in range(boxes.size()-1,-1,-1):
                        if boxes[j].grow(2).intersects(run):
                            run=run.merge(boxes[j])
                            boxes.remove_at(j)
                    boxes.append(run)
                    start=-1
        boxes.sort_custom(func(a,b):return a.position.y < b.position.y)
        for box in boxes:
            if box.get_area()>256:
                print("    [",box.position.x,",",box.position.y,",",box.size.x,",",box.size.y,"],")
    quit()
