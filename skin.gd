extends RefCounted
## Both the workbench and the rig read the same textures and attachment rectangles.
const SHEETS = ["flesh", "machine", "sculpted"]
const PARTS = ["head","chest","hip","core","upper","lower","hand","joint","thigh","shin","foot","tail"]
const VARIANTS = {
    "palm":"hands", "hold":"hands", "grasp":"hands",
    "foot_inner":"inside", "lower_inner":"inside", "upper_inner":"inside"
}
const WEAPONS = {
    "blade": [[21,26,243,947,-29,-174,58,219],[266,29,243,938,-29,-174,58,219],[520,28,240,940,-29,-174,58,219]],
    "staff": [[781,27,226,941,-30,-165,60,252],[1025,43,245,925,-33,-165,66,252],[1283,28,236,943,-31,-165,62,252]]
}
const Forms = preload("res://forms.gd")
var classic := false
var plain := false
var armor := 0

func basic():
    return plain and not classic

func restore(record):
    classic=record.format==1
    plain=record.get("plain",false)==true
    armor=Forms.read_armor(record)

func base_art(art):
    return art.trim_suffix("_inner")

func form_id(art,m):
    var part=base_art(art)
    if part=="toe": part="boot"
    if part=="shoulder": part="coat"
    if part in WEAPONS: return "field_"+part
    return (Forms.PREFIX[m] if part in Forms.ARMOR_LAYERS else SHEETS[m])+"_"+part
var spec: Dictionary
var regions: Dictionary
var textures := {}

func _init(rig):
    spec = rig
    regions = JSON.parse_string(FileAccess.get_file_as_string("res://art/origins/regions.json"))

func entry(art,m):
    if not classic and art in VARIANTS: return regions[art][m]
    if not classic and art in WEAPONS: return WEAPONS[art][m]
    var id = PARTS.find(art)
    if classic or id==-1: return []
    return regions[SHEETS[m]][id]

func frame(art,m):
    if basic() and Forms.FIT.has(base_art(art)):
        var fit=Forms.FIT[base_art(art)]
        return Rect2(fit[0],fit[1],fit[2],fit[3])
    var row = entry(art,m)
    if row.is_empty():
        var box = spec.boxes[art]
        return Rect2(box[0],box[1],box[2],box[3])
    return Rect2(row[4],row[5],row[6],row[7])

func texture(art,m):
    if basic() and Forms.FIT.has(base_art(art)):
        var id=form_id(art,m)
        var fid=id+"/"+art
        if not textures.has(fid): textures[fid]=Forms.sprite_texture(id,art)
        return textures[fid]
    var key = ("svg/" if classic else "atlas/")+art+str(m)
    if textures.has(key): return textures[key]
    var row = entry(art,m)
    if row.is_empty():
        textures[key] = load("res://art/%s_%d.svg" % [art,m])
    else:
        var crop = AtlasTexture.new()
        var sheet = "weapons" if art in WEAPONS else VARIANTS.get(art,SHEETS[m])
        crop.atlas = load("res://art/origins/%s.png"%sheet)
        crop.region = Rect2(row[0],row[1],row[2],row[3])
        crop.filter_clip = true
        crop.resource_name = "%s/%s"%[SHEETS[m],art]
        textures[key] = crop
    return textures[key]
