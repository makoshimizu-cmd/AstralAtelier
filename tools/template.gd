extends SceneTree
## Generate one right-facing guide from runtime transforms. Mirror for the other view.
var actor
var svg := ""
var labels = {"ra0":"SHOULDER","ra1":"ELBOW","ra2":"WRIST","rl0":"HIP","rl1":"KNEE","rl2":"ANKLE","head":"HEAD","body":"WAIST","core":"CORE","grip":"GRIP"}
func _initialize():
    call_deferred("run")

func run():
    actor=preload("res://doll.gd").new()
    actor.skin.classic = true
    actor.head_percent = 100
    root.add_child(actor)
    actor.pose()
    svg="""<svg xmlns="http://www.w3.org/2000/svg" width="840" height="740" viewBox="-420 -440 840 740">
<rect x="-420" y="-440" width="840" height="740" fill="#101926"/>
<g font-family="Georgia, serif" text-anchor="middle" fill="#f6d493">
<text x="0" y="-397" font-size="22">ASTRAL   /   01   •   RIG GUIDE</text>
<text x="0" y="-372" font-size="11">RIGHT FACING    /    1 UNIT = 1 PX    /    PELVIS ORIGIN</text></g>
<g stroke="#405269" stroke-width="0.65">
"""
    for i in range(-16,17):
        svg+='<path d="M%d -352 V240"/>'%(i*24)
    for i in range(-14,11):
        svg+='<path d="M-384 %d H384"/>'%(i*24)
    svg+='</g><g id="silhouette" opacity=".62">'
    var layers = actor.layers.values()
    layers.sort_custom(func(a,b): return a.z_index < b.z_index)
    for layer in layers:
        if not layer.visible or layer.name=="glow": continue
        var xf = layer.global_transform
        var file = FileAccess.get_file_as_string(layer.texture.resource_path)
        var art = file.substr(file.find("<g "),file.find("</svg>")-file.find("<g "))
        for fill in ["g","s","j","p","h"]: art=art.replace("url(#"+fill+")","#8595aa")
        svg+='<g id="%s" transform="matrix(%f %f %f %f %f %f)">%s</g>\n'%[layer.name,xf.x.x*2,xf.x.y*2,xf.y.x*2,xf.y.y*2,xf.origin.x,xf.origin.y,art]
    svg+='</g><g id="anchors" fill="#f5d692" stroke="#72f1db">'
    for id in actor.bones:
        var b=actor.bones[id]
        var p=actor.point(id)
        var q=b.to_global(Vector2.from_angle(b.get_bone_angle())*b.get_length())
        if id!="grip":
            svg+='<path d="M%.3f %.3f L%.3f %.3f" stroke-width="1.5"/>'%[p.x,p.y,q.x,q.y]
        svg+='<circle id="anchor-%s" cx="%.3f" cy="%.3f" r="4" stroke="#162031" stroke-width="1.3"/>'%[id,p.x,p.y]
    svg+='</g><g id="labels" font-size="12" font-family="monospace" fill="#e4e5de">'
    for id in labels:
        var p = actor.point(id)
        var sign_x=1 if id in ["head","body","core","grip"] else -1
        var offset=24 if id=="grip" else 0
        var x=sign_x*215
        svg+='<path d="M%.2f %.2f L%d %.2f" fill="none" stroke="#f5d692" stroke-dasharray="3 3"/>'%[p.x,p.y,x,p.y+offset]
        svg+='<text x="%d" y="%.1f" text-anchor="%s">%s  (%d,%d)</text>'%[x+sign_x*8,p.y+4+offset,"start" if sign_x>0 else "end",labels[id],roundi(p.x),roundi(p.y)]
    svg+='<text y="270" text-anchor="middle">01   /   shoulder → wrist    67 + 63     •     hip → ankle    90 + 86</text></g></svg>'
    var file=FileAccess.open("res://preview/anchors.svg",FileAccess.WRITE)
    file.store_string(svg)
    file.close()
    quit()
