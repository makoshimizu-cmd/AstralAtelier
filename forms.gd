extends RefCounted
## The same padded PNG supplies the inventory icon and the bone-local sprite.
const FILE = "res://art/forms/items.json"
const SETS = ["素体","巡林","誓银"]
const EQUIPMENT_SLOTS = ["weapon","armor","backpack","accessory"]
const ARMOR_LAYERS = ["coat","skirt","cuff","boot"]
const WEAPONS = ["","field_blade","field_staff"]
const PREFIX = ["ranger","knight"]
const NAMES = [["茜红","乌铜","月白"],["茜红织衣","乌铜机壳","月白瓷胎"],["赤晶","琥珀","碧晶"]]
const SERIES = ["绯革骨节","乌铜关节","月白瓷节"]

static func read_armor(record):
    var n=record.get("armor",0)
    return int(n) if (n is int or n is float) and n>=0 and n<=2 and n==int(n) else 0

static func hands(weapon):
    return int(item(WEAPONS[weapon]).hands) if weapon else 0

# Rig units, independent of inventory padding. Positive X points forward.
const FIT = {
    "blade":[-23,-183,46,213], "staff":[-38,-192,76,277],
    "head":[-86,-121,166,141], "chest":[-49,-116,106,129],
    "hip":[-53,-51,110,84], "core":[-14,-14,28,28],
    "upper":[-16,-12,32,87], "lower":[-15,-7,30,76],
    "hand":[-14,-6,28,47], "joint":[-12,-12,24,24],
    "palm":[-19,-6,34,47], "hold":[-13,-6,28,42], "grasp":[-16,-6,30,41],
    "thigh":[-22,-8,44,105], "shin":[-19,-7,38,99], "foot":[-17,-6,61,34],
    "coat":[-74,-118,144,132], "skirt":[-78,-55,156,98],
    "shoulder":[-74,-118,56,72],
    "cuff":[-21,-11,42,80], "boot":[-25,-13,50,111], "toe":[-21,-13,72,42]
}
static var catalog = {}

static func item(id):
    if catalog.is_empty():
        var source=JSON.parse_string(FileAccess.get_file_as_string(FILE))
        for d in source.items:
            d.group="人偶装备" if d.type=="equipment" else "素体部件"
            d.stack_max=1
            d.value=0
            d.icon=load(d.path)
            catalog[d.id]=d
    return catalog[id]

static func sprite_texture(id,part):
    var d=item(id)
    var rect=d.region
    var tex=AtlasTexture.new()
    tex.atlas=d.icon
    tex.region=Rect2(rect[0],rect[1],rect[2],rect[3])
    if part=="shoulder":
        tex.region.size*=Vector2(56./144.,72./132.)
    # Overlap the two articulated areas at the ankle so a bent foot stays attached.
    if part=="boot": tex.region=Rect2(4,6,58,133)
    if part=="toe": tex.region=Rect2(4,125,93,56)
    tex.filter_clip=true
    tex.resource_name=id+"/"+part
    return tex

