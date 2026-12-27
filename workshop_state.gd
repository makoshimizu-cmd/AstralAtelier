extends RefCounted
## Expedition and workshop use separate save domains from the pose editor.
const FILE = "user://workshop.cfg"
const Loot=preload("res://raid/loot.gd")
const Body=preload("res://raid/condition.gd")
var stash={}
var pending=false
var returned=[]
var recovery=""
var backup_version=1
const JOBS = ["物资搬运","废料回收","工坊协助"]
const TECH = ["血肉再生","机械传导","塑造容器"]
const NAMES = ["绯棘","铜铃","青瓷"]
const STAGES = ["低温休眠","循环稳定","信号恢复","苏醒准备"]
var day=1
var stock=48
var reserve=3
var capacity=2
var roster=[]
var serial=0
var active=0
var archive=[]
var losses=[]
var research=[false,false,false]
var phase=0
var clues=[false,false]
var spare=[3,10,18]
var crafted=0
var recycled=0
var known=[]
var last_report="尚无出勤记录"
var writable=true
var needs_backup=false
var dirty=false
const FIELDS=["day","stock","reserve","capacity","roster","serial","active","archive","losses","research","phase","clues","spare","crafted","recycled","known","last_report"]

func start(record):
    var config=ConfigFile.new()
    if FileAccess.file_exists(FILE):
        if config.load(FILE)==OK and config.get_value("atelier","revision",0) in [1,2,3]:
            var valid=true
            var stored=config.get_value("atelier","stash",{} if config.get_value("atelier","revision")==1 else null)
            valid=stored is Dictionary
            if valid:
                Loot.load_catalog()
                for key in stored:
                    if not (stored[key] is int) or stored[key]<=0 or not Loot.catalog.has(key): valid=false
            for k in FIELDS:
                if typeof(config.get_value("atelier",k))!=typeof(get(k)): valid=false
            var loaded=config.get_value("atelier","roster",[])
            if valid:
                for d in loaded:
                    if not d is Dictionary or not d.get("record") is Dictionary or not Body.valid(Body.init(d.record)):
                        valid=false
                        break
            if valid:
                stash=stored
                for k in FIELDS: set(k,config.get_value("atelier",k))
                if active>=-1 and active<roster.size() and research.size()==3 and clues.size()==2:
                    backup_version=config.get_value("atelier","revision")
                    needs_backup=backup_version<3
                    for d in roster: Body.init(d.record)
                    returned=config.get_value("atelier","returned",[])
                    if config.get_value("atelier","pending",false):
                        recovery=fail_trip("探索中断")
                        save()
                    return
        writable=false
    add(record,false)
    for n in spare: discover(n)
    log_event("工坊重启，接入低温舱。")

func save():
    dirty=true
    if not writable: return false
    if needs_backup:
        var backup="user://workshop.v%d.cfg"%backup_version
        if not FileAccess.file_exists(backup) and DirAccess.copy_absolute(FILE,backup)!=OK: return false
        needs_backup=false
    var cfg=ConfigFile.new()
    cfg.set_value("atelier","revision",3)
    cfg.set_value("atelier","pending",pending)
    cfg.set_value("atelier","returned",returned)
    cfg.set_value("atelier","stash",stash)
    for k in FIELDS: cfg.set_value("atelier",k,get(k))
    var tmp=FILE+".tmp"
    if cfg.save(tmp)!=OK: return false
    dirty=DirAccess.rename_absolute(tmp,FILE)!=OK
    return not dirty

func log_event(s):
    archive.push_front("第 %02d 日    "%day+s)
    if archive.size()>100: archive.pop_back()

func discover(id):
    if not known.has(id): known.append(id)

func add(record,rough):
    Body.init(record)
    serial+=1
    var title=("粗制" if rough else NAMES[record.parts[0]])+" · %02d"%serial
    roster.append({"name":title,"record":record.duplicate(true),"job":-1,"rough":rough})
    if active<0: active=roster.size()-1
    collect(record)
    log_event(title+"  已入列")

func collect(record):
    if record.format!=2: return
    for i in 7:
        var part=record.parts[i]
        if i<3: discover(3*i+part)
        else:
            for mat in part: discover(3*i+mat)

func price():
    return 3 if research[2] else 4

func make(mat):
    if roster.size()>=capacity: return "陈列架已满，请先扩建"
    var rough=active<0
    if not rough:
        if stock<10: return "制造人偶需要 10 份通用废料"
        stock-=10
    if rough: mat=0
    var parts=[]
    for i in 7: parts.append(mat if i<3 else [mat,mat,mat])
    add({"format":1 if rough else 2,"plain":not rough,"parts":parts,"head":80,"weapon":0,"joint":0},rough)
    return "已制造  "+roster.back().name

func expand():
    if capacity>=4: return "陈列架已全部开放"
    if stock<8: return "扩建需要 8 份通用废料"
    stock-=8
    capacity+=1
    log_event("陈列架扩建至 %d 个槽位"%capacity)
    return "已增加一个持有槽位"

func lose():
    if active<0: return "没有出击人偶"
    var title=roster[active].name
    losses.push_front({"day":day,"name":title,"record":roster[active].record})
    log_event(title+"  登记遗失")
    roster.remove_at(active)
    active=roster.find_custom(func(d):return d.job<0)
    return "遗失已归档"

func hire(index,job):
    if index<0 or index>=roster.size() or index==active: return "请选择待命人偶"
    var d=roster[index]
    if d.job>=0:
        d.job=-1
        if active<0: active=index
        return d.name+"  已召回"
    if d.rough: return "粗制人偶仅供出击"
    if worker(job)>=0: return "此岗位已有人值勤"
    d.job=job
    return d.name+"  已派往"+JOBS[job]

func worker(job):
    return roster.find_custom(func(d):return d.job==job)

func consume(key):
    stash[key]-=1
    if stash[key]==0: stash.erase(key)

func salvage(key):
    if not stash.has(key) or key in Loot.CLUES: return "无法回收"
    var d=Loot.item(key)
    consume(key)
    stock+=d.value
    return d.name+"  ·  通用废料 +%d"%d.value

func recipe(mat):
    var tool=""
    var raw=""
    for key in Loot.TOOLS[mat]:
        if stash.has(key):
            tool=key
            break
    for group in Loot.PART_GROUPS[mat]:
        for key in Loot.GROUPS[group]:
            if stash.has(key) and (raw=="" or Loot.item(key).value<Loot.item(raw).value):
                raw=key
    return [tool,raw]

func manufacture(id,special=false):
    if special:
        var needs=recipe(id%3)
        if "" in needs: return "缺少对应工具或原料"
        consume(needs[1])
    else:
        if stock<price(): return "通用废料不足"
        stock-=price()
    crafted+=1
    spare.append(id)
    discover(id)
    return "制成一件部件，已放入库存"

func current():
    return roster[active].record if active>=0 else {}

func fail_trip(reason):
    pending=false
    var outcome="人偶回收"
    if active>=0 and Body.fatal(current().health):
        var d=roster[active]
        var old_name=d.name
        var cause="头部毁坏" if d.record.health[4].hp<=0 else "躯干毁坏"
        losses.push_front({"day":day,"name":old_name,"record":d.record.duplicate(true),"cause":cause})
        var copy=d.record.duplicate(true)
        copy.health=Body.init({})
        copy.lost=[false,false,false,false]
        serial+=1
        var new_name=old_name.get_slice(" · ",0)+" · %02d"%serial
        roster[active]={"name":new_name,"record":copy,"job":-1,"rough":d.rough}
        outcome="遗失，补发 "+new_name
        log_event(old_name+"  "+outcome)
    settle()
    var result=reason+"  ·  "+outcome+"，背包遗失，结算一日"
    log_event(result)
    return result

func repair(i,grade):
    if active<0: return "请先选择人偶"
    var p=current().health[i]
    var cost=Body.FEES[grade]
    if stock<cost: return "通用废料不足"
    if not Body.repair(p,grade): return "无法维修，请检查状态"
    stock-=cost
    current().lost=Body.flags(current().health)
    return "维修完成  ·  "+Body.NAMES[i]+"  %d / %d"%[p.hp,p.cap]

func install(id,used=-1):
    if active<0: return "请先制造出击人偶"
    if used<0 and not spare.has(id): return "库存不足，请先制造"
    if used>=returned.size() or (used>=0 and returned[used].id!=id): return "请重新选择旧件"
    var d=roster[active]
    var slot=id/3
    var mat=id%3
    var idx=Body.SLOTS.find(slot)
    var old=d.record.parts[slot]
    var prior=d.record.health[idx] if idx>=0 else Body.fresh()
    var incoming={"parts":mat if slot<3 else [mat,mat,mat],"health":Body.fresh()}
    if used>=0:
        if idx>=4 and returned[used].health.hp<=0: return "要害已毁坏，无法安装"
        incoming=returned.pop_at(used)
    else: spare.erase(id)
    if not prior.gone and not (d.rough and d.record.format==1):
        returned.append({"id":slot*3+(old if slot<3 else old[0]),"parts":old,"health":prior})
    d.record.format=2
    d.record.parts[slot]=incoming.parts
    if idx>=0: d.record.health[idx]=incoming.health
    d.record.lost=Body.flags(d.record.health)
    return "装配完成  ·  原有部件按实际状态入库"

func recycle(id):
    if not spare.has(id): return "没有可拆解的部件"
    spare.erase(id)
    recycled+=1
    var gain=2 if recycled>=3 else 1
    stock+=gain
    return "拆解完成，通用废料 +%d"%gain

func study(i):
    if research[i]: return "此项技术已掌握"
    if stash.has(Loot.BOOKS[i]): consume(Loot.BOOKS[i])
    elif stock>=6: stock-=6
    else: return "需要对应研究书或 6 份通用废料"
    research[i]=true
    log_event("完成研究  ·  "+TECH[i])
    return "永久生效  ·  "+TECH[i]

func advance():
    if phase==3: return "已完成本阶段研究"
    if research.count(true)<=phase: return "需要更多永久技术"
    if phase>0 and not clues[phase-1]: return "缺少关键档案，请从城区撤离带回"
    if stock<5: return "研究需要 5 份通用废料"
    stock-=5
    phase+=1
    log_event("生命维持舱  ·  "+STAGES[phase])
    return STAGES[phase]

func upkeep():
    return 5-int(research[0])-2*int(worker(2)>=0)

func income():
    var i=worker(0)
    if i<0: return 0
    var frame=roster[i].record.parts
    return 3+int(research[1])+int((frame[3][0]==1 and roster[i].record.health[0].hp>0) or (frame[4][0]==1 and roster[i].record.health[1].hp>0))

func settle(cargo={}):
    var count=0
    for key in cargo:
        count+=cargo[key]
        var clue=Loot.CLUES.find(key)
        if clue>=0:
            if not clues[clue]: log_event("档案入库  ·  "+Loot.item(key).name)
            clues[clue]=true
        else:
            stash[key]=stash.get(key,0)+cargo[key]
    var pay=income()
    var cost=upkeep()
    stock+=pay
    var extra=""
    if worker(1)>=0:
        var id=(day*5)%21
        spare.append(id)
        discover(id)
        extra="  部件 +1"
    if stock>=cost: stock-=cost
    elif reserve>0:
        reserve-=1
        extra+="  应急 -1"
    else:
        stock=0
        extra+="  维持告急"
    last_report="带回 %d 件   搬运 +%d   维持 %d"%[count,pay,cost]+extra
    log_event(last_report)
    day+=1
    return last_report
