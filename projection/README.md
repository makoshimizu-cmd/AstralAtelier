# 月白 · 实时投影试验台

双击 [Windows 试玩版](../build/AstralAtelier-Projection.exe)，或在 Godot 4.8 打开 [studio.tscn](studio.tscn) 按 F6。F5 仍从原工程大厅开始。试验台不执行工坊存档初始化、库存和战斗流程。

[12 秒动作演示](../preview/projection/demo.mp4) · [试验台](../preview/projection/bench.png) · [双手握杖](../preview/projection/staff.png) · [单腿支撑](../preview/projection/balance.png) · [大厅](../preview/projection/hall.png)

| 操作 | 效果 |
| --- | --- |
| 移动鼠标 | 试验台内水平转向、上下瞄准。大厅按鼠标相对人偶的位置转向 |
| 右键拖动 | 绕竖轴查看模型 |
| 1、2、3 | 替换左臂，拆装右腿，切换剑和法杖 |
| 4 或左键点击人偶 | 触发肩肘、头部和躯干的回弹 |
| 空格 | 原地行走或单腿跳步 |
| Tab | 进入模拟大厅或返回 |
| WASD、Shift | 在大厅行走、加速 |
| R、Esc | 恢复初始状态、返回试验台或退出 |

## 实现范围

- [model.gd](model.gd) 用基础几何体制作可替换的刚性部件。左右以人偶自身为准。为方便快速切换，两套左臂和两把武器预先挂在骨点上，按需显示。没有生成组合帧图。
- [actor.gd](actor.gd) 以 Skeleton3D 和 BoneAttachment3D 驱动零件，复用 motion.gd 的脚步曲线。肘膝采用两段式逆运动学。法杖的第二握点由武器轴向确定。受击是手动触发的动画，未连接正式战损。
- [studio.gd](studio.gd) 在独立的透明 1280 × 1024 SubViewport 内使用正交相机，两处 Sprite2D 共用同一个 ViewportTexture。缩小显示时使用 [reduce.gdshader](reduce.gdshader) 做九点采样。大厅复用 workshop.gd 的布景和通行范围。移动和瞄准独立，未做武器碰撞、双脚锁地和设施遮挡。
- 单人偶概念验证。多名独立角色若需要不同姿态，不能直接共享这一张实时贴图。批量投入使用前应另测视口分辨率、抗锯齿开销、同时更新数量和帧率。

## 复测

从项目根目录运行，使用带图形窗口的 Godot 4.8。默认模式会更新四张截图并验证输入、透明度、骨长、双手握点和视口范围。

```text
godot --path . --script res://tools/projection_check.gd
godot --path . --script res://tools/projection_check.gd -- --bench
godot --path . --script res://tools/projection_check.gd -- --movie
```

帧率测试每种场景先预热 60 帧，再统计 4 秒内的实际渲染帧数。视频模式按 30 帧每秒推进并输出 360 张 PNG 至 .godot/projection_frames。演示视频按此序列编码，不能用作帧率测量。

独立导出时，复制工程到临时目录，仅在副本里把 project.godot 的 run/main_scene 改成 res://projection/studio.tscn，使用现有 Windows Desktop 导出预设并指定独立文件名。
