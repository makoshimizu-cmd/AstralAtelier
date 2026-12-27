# 星律人偶工坊 · 背包物资

46 件独立透明 PNG。每格 64 × 64 像素，宽高分别乘以占用的列数和行数。每张图已包含留白。背包底色和槽线仅用于预览。

![每格 48 像素的背包样张](../../preview/loot/bag_48.png)

[每格 64 像素](../../preview/loot/bag_64.png) · [每格 32 像素](../../preview/loot/bag_32.png) · [资源清单](items.json) · [原画提示词](prompts.md)

| 占格（列 × 行） | PNG 宽 × 高 | 件数 |
|---|---|---:|
| 1 × 1 | 64 × 64 | 28 |
| 1 × 2 | 64 × 128 | 9 |
| 2 × 1 | 128 × 64 | 8 |
| 2 × 2 | 128 × 128 | 1 |

`items.json` 的 `cell_px` 表示每格像素边长。每个条目含唯一标识 `id`、中文名 `name`、分类 `type`、占格 `grid`（列、行）及 Godot 资源路径 `path`。导出预设已包含该文件，建筑物资、分组和回收规则见 [raid/loot.gd](../../raid/loot.gd)。

选品参考《人偶师游戏设计方案》《分配搜打撤压力》及其分支、《构建世界观剧情》。废旧齿轮沿用一格，古代研究笔记沿用两格。研究书对应工坊三项技术，低温舱交接单和神经信号档案沿用工程内的名称。冷却介质和备用电池组可用于塑造部件。

## 常用工具（12）

| 图标 | 名称 | 占格 | 资源 |
|---|---|---|---|
| ![工具锤](tools/hammer.png) | 工具锤 | 1 × 2 | [hammer](tools/hammer.png) |
| ![一字螺丝刀](tools/screwdriver.png) | 一字螺丝刀 | 1 × 2 | [screwdriver](tools/screwdriver.png) |
| ![活动扳手](tools/wrench.png) | 活动扳手 | 1 × 2 | [wrench](tools/wrench.png) |
| ![尖嘴钳](tools/pliers.png) | 尖嘴钳 | 1 × 2 | [pliers](tools/pliers.png) |
| ![金属锉](tools/file.png) | 金属锉 | 1 × 2 | [file](tools/file.png) |
| ![游标卡尺](tools/caliper.png) | 游标卡尺 | 1 × 2 | [caliper](tools/caliper.png) |
| ![斜口钳](tools/cutters.png) | 斜口钳 | 1 × 2 | [cutters](tools/cutters.png) |
| ![电烙铁](tools/soldering_iron.png) | 电烙铁 | 1 × 2 | [soldering_iron](tools/soldering_iron.png) |
| ![工具箱](tools/toolbox.png) | 工具箱 | 2 × 1 | [toolbox](tools/toolbox.png) |
| ![手摇钻](tools/hand_drill.png) | 手摇钻 | 2 × 1 | [hand_drill](tools/hand_drill.png) |
| ![精修工具卷](tools/pick_roll.png) | 精修工具卷 | 2 × 1 | [pick_roll](tools/pick_roll.png) |
| ![钢锯](tools/hacksaw.png) | 钢锯 | 2 × 1 | [hacksaw](tools/hacksaw.png) |

## 研究资料（11）

| 图标 | 名称 | 占格 | 资源 |
|---|---|---|---|
| ![血肉再生论](research/regeneration.png) | 血肉再生论 | 1 × 1 | [regeneration](research/regeneration.png) |
| ![机械传导手册](research/transmission.png) | 机械传导手册 | 1 × 1 | [transmission](research/transmission.png) |
| ![塑造容器图录](research/vessels.png) | 塑造容器图录 | 1 × 1 | [vessels](research/vessels.png) |
| ![古代研究笔记](research/field_notes.png) | 古代研究笔记 | 1 × 2 | [field_notes](research/field_notes.png) |
| ![低温舱交接单](research/cryo_handover.png) | 低温舱交接单 | 1 × 1 | [cryo_handover](research/cryo_handover.png) |
| ![神经信号档案](research/neural_record.png) | 神经信号档案 | 1 × 1 | [neural_record](research/neural_record.png) |
| ![密封图纸](research/sealed_plans.png) | 密封图纸 | 1 × 1 | [sealed_plans](research/sealed_plans.png) |
| ![原型设计数据](research/prototype_data.png) | 原型设计数据 | 1 × 1 | [prototype_data](research/prototype_data.png) |
| ![旧文明研究档案](research/archives.png) | 旧文明研究档案 | 2 × 2 | [archives](research/archives.png) |
| ![传动结构蓝图](research/gear_print.png) | 传动结构蓝图 | 2 × 1 | [gear_print](research/gear_print.png) |
| ![异化植物图谱](research/botany.png) | 异化植物图谱 | 2 × 1 | [botany](research/botany.png) |

## 基础废料与维持物资（11）

| 图标 | 名称 | 占格 | 资源 |
|---|---|---|---|
| ![废金属](common/scrap_metal.png) | 废金属 | 1 × 1 | [scrap_metal](common/scrap_metal.png) |
| ![废旧齿轮](common/worn_gear.png) | 废旧齿轮 | 1 × 1 | [worn_gear](common/worn_gear.png) |
| ![螺栓螺母](common/fasteners.png) | 螺栓螺母 | 1 × 1 | [fasteners](common/fasteners.png) |
| ![铜线](common/copper_wire.png) | 铜线 | 1 × 1 | [copper_wire](common/copper_wire.png) |
| ![碎瓷片](common/china_shards.png) | 碎瓷片 | 1 × 1 | [china_shards](common/china_shards.png) |
| ![废布料](common/cloth.png) | 废布料 | 1 × 1 | [cloth](common/cloth.png) |
| ![橡胶软管](common/rubber_hose.png) | 橡胶软管 | 1 × 1 | [rubber_hose](common/rubber_hose.png) |
| ![废木料](common/lumber.png) | 废木料 | 1 × 1 | [lumber](common/lumber.png) |
| ![碎玻璃](common/glass.png) | 碎玻璃 | 1 × 1 | [glass](common/glass.png) |
| ![冷却介质](common/coolant.png) | 冷却介质 | 2 × 1 | [coolant](common/coolant.png) |
| ![备用电池组](common/battery.png) | 备用电池组 | 2 × 1 | [battery](common/battery.png) |

## 血肉系原料（4）

| 图标 | 名称 | 占格 | 资源 |
|---|---|---|---|
| ![活性组织](flesh/living_tissue.png) | 活性组织 | 1 × 1 | [living_tissue](flesh/living_tissue.png) |
| ![特殊腺体](flesh/gland.png) | 特殊腺体 | 1 × 1 | [gland](flesh/gland.png) |
| ![再生细胞](flesh/cells.png) | 再生细胞 | 1 × 1 | [cells](flesh/cells.png) |
| ![异化样本](flesh/mutant_sample.png) | 异化样本 | 1 × 1 | [mutant_sample](flesh/mutant_sample.png) |

## 机械系原料（4）

| 图标 | 名称 | 占格 | 资源 |
|---|---|---|---|
| ![合金锭](machine/alloy.png) | 合金锭 | 1 × 1 | [alloy](machine/alloy.png) |
| ![传动组件](machine/gearbox.png) | 传动组件 | 1 × 1 | [gearbox](machine/gearbox.png) |
| ![控制芯片](machine/control_chip.png) | 控制芯片 | 1 × 1 | [control_chip](machine/control_chip.png) |
| ![能源核心](machine/energy_core.png) | 能源核心 | 1 × 1 | [energy_core](machine/energy_core.png) |

## 塑造系原料（4）

| 图标 | 名称 | 占格 | 资源 |
|---|---|---|---|
| ![人工基质](sculpted/matrix.png) | 人工基质 | 1 × 1 | [matrix](sculpted/matrix.png) |
| ![精密关节](sculpted/precision_joint.png) | 精密关节 | 1 × 1 | [precision_joint](sculpted/precision_joint.png) |
| ![结构模板](sculpted/mold.png) | 结构模板 | 1 × 1 | [mold](sculpted/mold.png) |
| ![原型晶簇](sculpted/crystal.png) | 原型晶簇 | 1 × 1 | [crystal](sculpted/crystal.png) |

