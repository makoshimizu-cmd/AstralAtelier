extends RefCounted
## The art manifest owns footprint, name and path. Gameplay rules live here.
const FILE = "res://art/loot/items.json"
const CLUES = ["cryo_handover","neural_record"]
const BOOKS = ["regeneration","transmission","vessels"]
const GROUPS = {
    "结构":["scrap_metal","worn_gear","fasteners","lumber","alloy","gearbox"],
    "柔性":["cloth","rubber_hose"],
    "电子":["copper_wire","control_chip"],
    "生物":["living_tissue","gland","cells","mutant_sample"],
    "能源":["battery","energy_core"],
    "化学":["glass","china_shards","coolant","matrix","precision_joint","mold","crystal"]
}
const PART_GROUPS = [["生物","柔性"],["结构","电子"],["化学","能源"]]
const TOOLS = [
    ["pliers","cutters","pick_roll","file"],
    ["hammer","screwdriver","wrench","hand_drill"],
    ["caliper","soldering_iron","hacksaw","toolbox"]
]
const RARE = ["energy_core","mutant_sample","crystal","archives","prototype_data"]
# Same style numbering as interior.gd. First row is guaranteed, second is the local pool.
const TABLES = [
    [["cryo_handover","living_tissue","pliers"],["cloth","cells","coolant","gland","regeneration","mutant_sample","botany"]],
    [["hammer","scrap_metal","copper_wire"],["wrench","screwdriver","fasteners","battery","field_notes","toolbox","gear_print","cloth"]],
    [["wrench","gearbox","alloy"],["hand_drill","control_chip","transmission","energy_core","gear_print","battery"]],
    [["neural_record","matrix","caliper"],["precision_joint","crystal","mold","archives","vessels","prototype_data","sealed_plans"]],
    [["cloth","lumber"],["glass","fasteners","china_shards","screwdriver","field_notes"]],
    [["living_tissue","cloth"],["gland","cells","pliers","botany","coolant"]],
    [["fasteners","screwdriver"],["scrap_metal","wrench","cutters","hammer","copper_wire"]],
    [["glass","china_shards"],["cloth","lumber","rubber_hose","file","battery"]],
    [["worn_gear","wrench"],["gearbox","rubber_hose","alloy","soldering_iron","copper_wire"]],
    [["scrap_metal","rubber_hose"],["battery","fasteners","control_chip","hacksaw","copper_wire"]],
    [["lumber","scrap_metal"],["toolbox","hacksaw","glass","sealed_plans","pick_roll"]],
    [["worn_gear","file"],["caliper","pick_roll","hand_drill","gear_print","soldering_iron","mold"]]
]
static var catalog = {}

static func load_catalog():
    if catalog.is_empty():
        var raw=JSON.parse_string(FileAccess.get_file_as_string(FILE))
        for d in raw.items:
            d.group="研究资料" if d.type=="research" else "工坊工具"
            for group in GROUPS:
                if d.id in GROUPS[group]: d.group=group
            d.stack_max=5 if d.type=="common" else 3 if d.group in GROUPS else 1
            d.value=0 if d.id in CLUES else 8 if d.id in RARE else 3 if d.type=="common" else 4
            d.icon=load(d.path)
            catalog[d.id]=d

static func item(id):
    load_catalog()
    if not catalog.has(id): return preload("res://forms.gd").item(id)
    return catalog[id]

static func purpose(id):
    var d=item(id)
    if d.type in ["body","equipment","layer"]: return "在组装台试装外观。"
    if id in CLUES: return "撤离带回，自动登记为复苏研究档案。"
    if id in BOOKS: return "研究台可消耗此书，免费掌握对应技术。"
    for i in 3:
        var family=["血肉","机械","塑造"][i]
        if id in TOOLS[i]: return family+"部件专用工具，制造时保留。"
        if d.group in PART_GROUPS[i]: return d.group+"原料，可在组装台制作"+family+"部件。"
    return "可在物资库回收为通用废料。"

static func fill(box,site,seed_value):
    var rng=RandomNumberGenerator.new()
    rng.seed=seed_value+int(site.p.x)*41+int(site.p.y)*173
    var table=TABLES[site.style]
    var ids=table[0].duplicate()
    var pool=table[1].duplicate()
    for i in (3 if site.kind==0 else 2):
        ids.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
    for id in ids:
        var count=2 if item(id).type=="common" and (rng.randf()<.35 or id=="scrap_metal") else 1
        var placed=box.auto_place(id,0,count)
        assert(placed)

