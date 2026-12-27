extends RefCounted
## Adapted from GreyHarbor/scripts/Inventory.gd. Both sides share these grid rules.
const Loot = preload("res://raid/loot.gd")

static var _raw_mask_cache: Dictionary = {}
static var _mask_rot_cache: Dictionary = {}


const COLS := 6
const ROWS := 4

var cols := COLS
var rows := ROWS
var items: Array = []  # {id, x, y, rot, count}
var _grid: Array = []
var _grid_owner: Array = []   # 每格占用者 items 下标（-1=空），can_place 免逐物品扫描
func _init(p_cols: int = COLS, p_rows: int = ROWS) -> void:
    cols = maxi(1, p_cols)
    rows = maxi(1, p_rows)
    clear()

func clear() -> void:
    items.clear()
    _grid.clear()
    _grid_owner.clear()
    for y in rows:
        var row: Array = []
        var orow: Array = []
        for x in cols:
            row.append(false)
            orow.append(-1)
        _grid.append(row)
        _grid_owner.append(orow)

func stack_max(id: String) -> int:
    return Loot.item(id).stack_max

func count_of(it: Dictionary) -> int:
    return maxi(1, int(it.get("count", 1)))

func _add_count(id: String, n: int) -> int:
    var left := maxi(0, n)
    if stack_max(id) <= 1:
        return left
    for it in items:
        if left <= 0:
            break
        if str(it.get("id", "")) != id:
            continue
        var room := stack_max(id) - count_of(it)
        if room <= 0:
            continue
        var add := mini(room, left)
        it["count"] = count_of(it) + add
        left -= add
    if left != n:
        _rebuild_grid()
    return left

func _raw_mask(id: String) -> Array:
    if _raw_mask_cache.has(id):
        return _raw_mask_cache[id]
    var item = Loot.item(id)
    if item.has("mask"):
        _raw_mask_cache[id] = item.mask
        return item.mask
    var s: Array = item.grid
    var w := maxi(1, int(s[0]))
    var h := maxi(1, int(s[1]))
    var rows_out: Array = []
    for y in h:
        rows_out.append("#".repeat(w))
    _raw_mask_cache[id] = rows_out
    return rows_out

func mask_of(id: String, rot: int = 0) -> Array:
    var key := id + "#" + str(posmod(rot, 4))
    if _mask_rot_cache.has(key):
        return _mask_rot_cache[key]
    var out := _raw_mask(id)
    # 支持 0/90/180/270 四向旋转；每步顺时针 90°。
    for _step in range(posmod(rot, 4)):
        var h := out.size()
        var w := (out[0] as String).length()
        var turned: Array = []
        for ny in w:
            var row := ""
            for nx in h:
                row += (out[h - 1 - nx] as String)[ny]
            turned.append(row)
        out = turned
    _mask_rot_cache[key] = out
    return out

func shape_of(id: String) -> Vector2i:
    var m := _raw_mask(id)
    return Vector2i((m[0] as String).length(), m.size())

func size_of(it: Dictionary) -> Vector2i:
    var s := shape_of(str(it.get("id", "")))
    if posmod(int(it.get("rot", 0)), 2) == 1:
        return Vector2i(s.y, s.x)
    return s

func can_place(id: String, x: int, y: int, rot: int, ignore: int = -1) -> bool:
    var m := mask_of(id, rot)
    var h := m.size()
    var w := (m[0] as String).length()
    if x < 0 or y < 0 or x + w > cols or y + h > rows:
        return false
    # 直接查占用归属网格：O(mask 格数)，替代逐物品 mask_of 的 O(n) 扫描。
    for yy in h:
        var row: String = m[yy]
        for xx in w:
            if row[xx] != "#":
                continue
            var owner := int(_grid_owner[y + yy][x + xx])
            if owner >= 0 and owner != ignore:
                return false
    return true

func _count_snapshot() -> Array:
    var out: Array = []
    for it in items:
        out.append(count_of(it))
    return out

func _restore_counts(snap: Array) -> void:
    for i in mini(items.size(), snap.size()):
        items[i]["count"] = maxi(1, int(snap[i]))
    _rebuild_grid()

func place(id: String, x: int, y: int, rot: int = 0, n: int = 1) -> bool:
    var before := _count_snapshot()
    var left := maxi(1, n)
    left = _add_count(id, left)
    if left <= 0:
        return true
    if left > stack_max(id) or not can_place(id, x, y, rot):
        # 先合并后失败必须回滚，否则调用方会认为没放进，但堆叠已经凭空增加。
        _restore_counts(before)
        return false
    items.append({"id": id, "x": x, "y": y, "rot": rot, "count": left})
    _rebuild_grid()
    return true

## 优先并入已有同物堆叠（不占新格），返回未堆入的余量（0=全部并入）
func try_stack(id: String, n: int) -> int:
    return _add_count(id, n)

## 页面上某 id 的实际件数总和（含堆叠 count）
func count_id_total(id: String) -> int:
    var n := 0
    for it in items:
        if str(it.get("id", "")) == id:
            n += count_of(it)
    return n

func auto_place(id: String, preferred_rot: int = 0, n: int = 1) -> bool:
    var before := _count_snapshot()
    var left := maxi(1, n)
    left = _add_count(id, left)
    if left <= 0:
        return true
    if left > stack_max(id):
        _restore_counts(before)
        return false
    var order: Array = []
    for rot in [preferred_rot, 0, 1, 2, 3]:
        if not order.has(rot):
            order.append(rot)
    for rot in order:
        for y in rows:
            for x in cols:
                if can_place(id, x, y, int(rot)):
                    items.append({"id": id, "x": x, "y": y, "rot": int(rot), "count": left})
                    _rebuild_grid()
                    return true
    _restore_counts(before)
    return false

func auto_sort() -> bool:
    var old: Array = items.duplicate(true)
    var sorted: Array = items.duplicate(true)
    sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        var sa := shape_of(str(a.get("id", "")))
        var sb := shape_of(str(b.get("id", "")))
        return sa.x * sa.y > sb.x * sb.y
    )
    clear()
    for it in sorted:
        var id := str(it.get("id", ""))
        var rot := int(it.get("rot", 0))
        var placed := false
        for r in [rot, 0, 1, 2, 3]:
            for y in rows:
                for x in cols:
                    if can_place(id, x, y, int(r)):
                        it["x"] = x
                        it["y"] = y
                        it["rot"] = int(r)
                        items.append(it)
                        _rebuild_grid()
                        placed = true
                        break
                if placed:
                    break
            if placed:
                break
        if not placed:
            clear()
            items = old
            _rebuild_grid()
            return false
    return true

func move(index: int, x: int, y: int, rot: int) -> bool:
    if index < 0 or index >= items.size():
        return false
    var it: Dictionary = items[index]
    var id: String = it.get("id", "")
    if not can_place(id, x, y, rot, index):
        return false
    it["x"] = x
    it["y"] = y
    it["rot"] = rot
    _rebuild_grid()
    return true

func remove_at(index: int, amount: int = 0) -> Dictionary:
    if index < 0 or index >= items.size():
        return {}
    var it: Dictionary = items[index]
    var cnt := count_of(it)
    if amount > 0 and amount < cnt:
        it["count"] = cnt - amount
        _rebuild_grid()
        return {"id": str(it.get("id", "")), "count": amount}
    items.remove_at(index)
    _rebuild_grid()
    it["count"] = cnt
    return it

func _rebuild_grid() -> void:
    for y in rows:
        for x in cols:
            _grid[y][x] = false
            _grid_owner[y][x] = -1
    for i in items.size():
        var it: Dictionary = items[i]
        var m := mask_of(str(it.get("id", "")), int(it.get("rot", 0)))
        var ox := int(it.get("x", 0))
        var oy := int(it.get("y", 0))
        for yy in m.size():
            var row: String = m[yy]
            for xx in (row as String).length():
                if row[xx] != "#":
                    continue
                var gx := ox + xx
                var gy := oy + yy
                if gx >= 0 and gy >= 0 and gx < cols and gy < rows:
                    _grid[gy][gx] = true
                    _grid_owner[gy][gx] = i

func occupied() -> Array:
    return _grid


func index_at(cell: Vector2i) -> int:
    if cell.x<0 or cell.y<0 or cell.x>=cols or cell.y>=rows: return -1
    return _grid_owner[cell.y][cell.x]

func used() -> int:
    var n=0
    for row in _grid: n+=row.count(true)
    return n

func contents() -> Dictionary:
    var counts={}
    for it in items: counts[it.id]=counts.get(it.id,0)+count_of(it)
    return counts

# GreyHarbor InventoryUI._move_loot_into_bag: allow partial stacks on a full bag.
func transfer(index,dest):
    if index<0 or index>=items.size() or dest==self: return 0
    var it=items[index]
    var n=count_of(it)
    if not dest.auto_place(it.id,it.rot,n):
        n-=dest.try_stack(it.id,n)
    if n>0: remove_at(index,n)
    return n

func take_all(source):
    var n=0
    var index=0
    while index<source.items.size():
        var count=count_of(source.items[index])
        var moved=source.transfer(index,self)
        n+=moved
        if moved<count: index+=1
    return n
