# QIN.EXE 征服世界 · 完整实施规格

**版本**：SPEC v1.0  
**基准提交**：`fb99bd2`（conquest-core 分支）  
**引擎**：Godot 4.5.1 (`/root/.local/bin/godot`)  
**目标平台**：Windows Desktop 主发、Web 试玩渠道  
**设计基线**：`.webdcc/uploads/01M8PQBAC84C1KNMCNNKV41GQE-QIN_EXE_征服世界_完整设计与实施规格_V1.pdf`

---

## 阅读须知

### 执行原则
1. **先读后动**：每个任务开始前读本文件对应节，确认依赖任务的 `DONE` 标记存在。
2. **最小改动**：只改任务范围内的文件，不顺手重构其他模块。
3. **验收是门槛**：每个任务有明确的验收方法。验收未通过不能标记 `DONE`，不能进入下一任务。
4. **视觉验收必须用 subagent**：所有截图对比、UI 布局检查必须启动独立 subagent 完成，原因是截图会使主 agent 请求体超出大小限制导致报错。主 agent 只处理文本日志和数值断言。
5. **失败证据保留**：测试失败时保留日志，不通过修改断言或降低难度来让测试变绿。

### 仓库结构（已存在）
```
scripts/conquest/        ← 规则层（P02已完成：7个核心模块）
  sim_clock.gd
  camp_economy.gd
  logistics.gd
  army_roster.gd
  battle_sim.gd
  conquest_map.gd
  conquest_core.gd
scripts/ui/conquest_hud.gd   ← HUD（P07基础框架已完成）
scenes/conquest/conquest_main.tscn
data/conquest/conquest_data.json  ← 仅含Q01、Q02两战

scripts/terrain/             ← 旧模式已有3D地形（可复用）
  terrain_board.gd
  logistics_actors.gd        ← 粮车动画（可复用）
  field_assets.gd

scripts/ui/imperial_transformation.gd  ← 旧模式标题页已加"征服世界"按钮
```

### 已知风险
- `ConquestHUD._get_data_dict()` 每次调用读文件，高频刷新会卡。任务 S0 修复。
- `GameConnection` autoload 在新场景里会调 `configure_seven`，征服场景不能调用它。任务 S0 确认。
- `LogisticsActors` 依赖旧 `TransformationOperation` 的 state 格式，需要写适配层才能复用粮车动画。任务 V1 处理。
- 所有数值（HP、攻击、伤害公式）未经真实战斗验证，以韩章首次真人试玩后的数据为准调整。

---

## 阶段划分

| 阶段 | 名称 | 交付物 | 前置 |
|------|------|--------|------|
| **S0** | 能跑起来 | F5 可启动，不崩溃，显示主菜单 | 无 |
| **S1** | 营地可操作 | 建材场、训练部队、粮车动起来 | S0 |
| **S2** | 韩章可打 | Q01→Q02 完整一局，存读档 | S1 |
| **S3** | 疯狂水世界感 | 3D 粮车动画接入，生产链有物理感 | S2 |
| **S4** | 韩赵燕前哨五场 | 真人试玩可走通五场 | S3 |
| **S5** | 六国十二场 | 完整第一幕，称帝演出 | S4 |
| **S6** | 世界十八场 | 完整战役，远洋试航解锁 W6 | S5 |
| **S7** | Windows/Web 发行包 | 两平台候选包，性能达标 | S6 |

---

## S0：让它能跑起来

**目标**：在 Godot headless 和编辑器里启动 `conquest_main.tscn` 不报错，主菜单正常显示。

### S0-T1：修复 ConquestHUD 每帧读文件

**问题**：`_get_data()` 和 `_get_data_dict()` 在每次 `_refresh()` 调用时打开文件，`_refresh()` 在每个 tick 触发。

**修改**：`scripts/ui/conquest_hud.gd`

在 `_ready()` 里加载一次数据并缓存：
```gdscript
var _data_cache: Dictionary = {}

func _ready() -> void:
    var text := FileAccess.get_file_as_string("res://data/conquest/conquest_data.json")
    _data_cache = JSON.parse_string(text) if not text.is_empty() else {}
    # ... 其余 _ready 代码不变 ...
```

把 `_get_data()` 和 `_get_data_dict()` 改为读缓存：
```gdscript
func _get_data(key: String) -> Array:
    return _data_cache.get(key, [])

func _get_data_dict(key: String) -> Dictionary:
    return _data_cache.get(key, {})
```

### S0-T2：确认 GameConnection 不干扰征服场景

**检查**：`GameConnection` 是 autoload，在所有场景里存在。确认 `conquest_hud.gd` 和 `conquest_core.gd` 里没有调用 `get_node("/root/GameConnection").configure_seven()` 或任何 GameConnection 方法。

**如果有**：删除调用，征服模式不需要联网。

### S0-T3：修复 `_process` 双重触发

**问题**：`ConquestHUD` 的 `_ready()` 里执行 `add_child(core)`，ConquestCore extends Node，它自己有 `_process`。同时 ConquestHUD 也在监听 `state_changed` 信号刷 UI。确认 `_emit()` 不在每个 tick 都触发完整 UI 重建。

**修改**：`conquest_core.gd` 的 `_on_tick()` 末尾：
- 把 `_emit()` 移出 tick 循环，改为只在**相位变化**或**玩家命令完成**时发信号
- 战斗期间 HUD 只更新血量数字，不重建整个面板

具体做法：在 `_on_tick()` 里记录上一帧的 `_prev_phase`，只有 phase 变化时才调 `_emit()`；另加一个 `battle_tick_signal` 信号只传 attacker/defender HP 数组，战斗 HUD 只订阅这个轻信号。

### S0-T4：Headless 语法检查

**执行**：
```bash
cd /root/QIN.EXE-agency
godot --headless --check-only res://scenes/conquest/conquest_main.tscn 2>&1
```

**验收**：输出不包含 `ERROR` 或 `Parse Error`。允许 `WARNING`。

### S0-T5：视觉验收（subagent 执行）

> **⚠️ 必须用 subagent**：截图操作会使主 agent 请求体超限。

**主 agent 动作**：
```bash
godot --headless --path /root/QIN.EXE-agency \
  --scene res://scenes/conquest/conquest_main.tscn \
  --quit-after 180 \
  --screenshot /tmp/conquest_s0_title.png 2>&1 | tail -20
```

**启动 subagent 任务**：传入截图路径 `/tmp/conquest_s0_title.png`，要求检查：
1. 截图中是否有中文文字（证明字体加载成功）
2. 是否有"新征程"或"QIN.EXE"字样
3. 是否有崩溃提示或黑屏

**验收标准**：subagent 返回"字体正常、有菜单文字、无崩溃"。

---

## S1：营地可操作

**目标**：从新档开始，玩家可以完成"第一车粮运入仓"，建材场，训练第三支部队，启动军需坊手动生产一批军资。

### S1-T1：修复 CampEconomy.set_workers 返回值

**检查**：`army_roster.gd` 的 `set_workers` 和 `start_train` 返回 `Dictionary`，但调用方 `_dispatch()` 在 `assign_workers` 分支直接 return，需要确认返回值格式一致（都是 `{ok: bool, reason: String?}`）。

### S1-T2：补全 ConquestCore 中缺失的命令

**检查以下命令是否在 `_dispatch()` 中实现**，缺失的补上：

| 命令 | Payload | 说明 |
|------|---------|------|
| `manual_collect` | `{facility_id, shipment_id}` | 手动点"运回"按钮 |
| `start_production` | `{facility_id}` | 军需坊手动启动单批 |
| `cancel_production` | `{facility_id}` | 中断当前周期 |
| `upgrade` | `{facility_id}` | 升级建筑 |

### S1-T3：补全生产计时和停机显示

`camp_economy.gd` 的 `tick_production()` 已有逻辑，但 HUD 里没有显示每个设施的"X 秒后产出"倒计时。

**修改**：在 `snapshot()` 里为每个设施加入 `ticks_until_output`（`output_ticks - job_ticks`）和 `blocked_reason`（空字符串或"缺料/仓满/无工组"之一）。HUD 读取并显示。

### S1-T4：补全数据——Q01 解锁触发

`conquest_data.json` 里 Q01 的 `unlock_on_win` 包含 `"workshop_unlock"`，但 `ConquestCore._on_facility_built()` 里只有 `lumber` 和 `workshop` 两种类型触发 unlock。

**检查**：`workshop_unlock` 这个 key 是否被 `camp_economy._unlocks` 正确记录，`workshop` 设施的 `unlock_after` 字段是否能被 `can_build()` 检查到。

### S1-T5：编写并运行规则测试

**新建**：`tests/run_conquest_economy_tests.gd`

测试用例（Godot headless 无图形运行）：

```
T-ECO-01：重复提交同一 shipment_id，库存只变化一次
T-ECO-02：仓容恰好满时，dispatch 返回 ok:false，reason 包含"仓库"
T-ECO-03：手动和自动在同一 tick 争抢最后一批库存，来源不出现负数
T-ECO-04：worker 分配超过 max_workers，返回 ok:false
T-ECO-05：施工中的工组不能同时接生产岗位
```

**执行**：
```bash
godot --headless --path /root/QIN.EXE-agency \
  --script tests/run_conquest_economy_tests.gd 2>&1
```

**验收**：所有用例输出 `PASS`，无 `FAIL`。

### S1-T6：视觉验收（subagent 执行）

**主 agent 动作**：启动游戏，点"新征程"，等待营地界面出现，截图 `/tmp/conquest_s1_camp.png`。

**启动 subagent**，传入截图，检查：
1. 顶部资源栏显示粮/材/钱/军资四个数字
2. 左侧有设施列表，包含"农庄"
3. 右侧有部队列表，包含"步阵"
4. 中部有"⚔ 进入天下（征战）"按钮

**验收**：subagent 确认以上四项均可见。

---

## S2：韩章可打——Q01→Q02 完整一局

**目标**：从新档，经营营地，出征前哨（Q01），赢回材料和内史腾，建军需坊，训练足够部队，打新郑（Q02），接入韩地，可存档和读档。

### S2-T1：补全 Q02 节点数据

`conquest_data.json` 目前只有 Q01 和 Q02 的 `enemy` 阵容，缺少以下字段，补全：

```json
"Q02": {
  ...
  "has_gate": false,
  "terrain": [],
  "enable_orders": true,
  "region_income": {"resource": "food", "amount": 20},
  "open_slots_after_win": ["FR"],
  "first_win_tutorial": {
    "order_q_hint_tick": 80,
    "order_e_hint_tick": 180
  }
}
```

### S2-T2：韩章保护逻辑测试

**新建测试用例**（加入 `run_conquest_economy_tests.gd`）：

```
T-HAN-01：Q01 第一次失败，退还出征费（粮20+军资8），参战队整备恢复100
T-HAN-02：Q01 第二次失败，仍退还，计数变为2
T-HAN-03：Q01 第三次失败，不退还，输出"保护已用尽"
T-HAN-04：撤退不消耗保护次数，不退还费用
T-HAN-05：同一 battle_id 失败两次（模拟重试），保护只结算一次
```

**执行并验收**：同 S1-T5。

### S2-T3：战斗决定性验证

**新建**：`tests/run_conquest_battle_tests.gd`

```
T-BTL-01：Q01 标准阵（FL步/FC步/BC弩）vs 敌阵，结果为 won，耗时 ≤ 300 tick
T-BTL-02：弩队放 FL，结果仍可能 won 但弩队损耗 > 50%（验证前排保护机制）
T-BTL-03：同一初始状态＋同一命令序列，运行两次，结果完全相同（确定性）
T-BTL-04：双方同时最后一单位死亡，结果为 lost（非 won）
T-BTL-05：达到 1800 tick 仍未结束，结果为 lost
T-BTL-06：Q 集火重复同一目标，第二次拒绝且不扣指挥点
T-BTL-07：E 坚守生效时受到伤害乘以 0.75（误差 ≤ 1 点）
```

**执行并验收**：同 S1-T5。

### S2-T4：存读档往返测试

**新建**：`tests/run_conquest_save_tests.gd`

```
T-SAV-01：营地状态序列化后反序列化，所有字段值完全相同
T-SAV-02：战斗进行中存档，恢复后从同一 tick 继续，结果与未中断相同
T-SAV-03：首胜奖励已领取标记存入档，读档后不重复发放
T-SAV-04：存档截断（文件写一半），读档返回 ok:false，旧档不被覆盖
T-SAV-05：schema_version 不匹配，读档返回 ok:false 并保留旧档
```

### S2-T5：首次完整手动试玩

> **这一步由执行者亲自操作，不能用脚本替代。**

在 Godot 编辑器里：
1. 新档开始
2. 把第一车粮运入仓
3. 建材场，分配工组
4. 建军营，训练第三支部队
5. 进入天下，出征 Q01
6. 编队：FL步/FC步/BC弩，确认出征
7. 观察自动战斗，记录耗时
8. 查看战果，确认材料+30钱+20到账
9. 回营，建军需坊，启动军资生产
10. 等待入仓，出征 Q02
11. 新郑首战，记录是否用上军令
12. 胜利，接入韩地
13. 存档，退出，重启，读档，确认韩地接入状态保留

**记录**：截图路径 `/tmp/conquest_s2_hanzhang.png`（战果页）。

### S2-T6：视觉验收（subagent 执行）

**启动 subagent**，传入 `/tmp/conquest_s2_hanzhang.png`，检查：
1. 显示"🏆 胜利"或绿色结算文字
2. 显示节点名"新郑"
3. 显示奖励数字（粮/材/钱/军资）
4. 有"回营"按钮

---

## S3：疯狂水世界感——3D 粮车动画

**目标**：玩家看见粮车从农庄出发、移动、抵达仓库，数字在抵达时增加，不是瞬间跳变。这是整个游戏"经营有物理感"的核心帧。

### S3-T1：创建 ConquestLogisticsView

**新建**：`scripts/conquest/conquest_logistics_view.gd`

这个类负责把 `Logistics.shipments` 数组映射到 3D 场景里的粮车动画。**不修改 Logistics 账本逻辑**，只读 shipments 数组驱动表现层。

关键接口：
```gdscript
class_name ConquestLogisticsView
extends Node3D

func setup(terrain_board: TerrainBoard) -> void
func sync(shipments: Array, facilities: Array) -> void  # 每帧由 HUD 调用
```

实现思路：
- 复用 `LogisticsActors` 里的 wagon/sack MultiMesh 资产
- 每个 shipment 对应一辆粮车，位置 = `lerp(facility_pos, warehouse_pos, 1.0 - ticks_left/total_ticks)`
- 粮车抵达（ticks_left == 0）时播放一个 0.3 秒的"卸货"动画（sack 模型消失），同时 HUD 资源数字变化

### S3-T2：在 ConquestHUD 里接入 3D 视图

**修改**：`conquest_hud.gd`

在营地和战前阶段，HUD 中部区域改为嵌入一个 `SubViewport`，里面放 `TerrainBoard`（复用旧代码里的营地地形）和 `ConquestLogisticsView`。

纯文字列表退化为右侧面板的辅助信息，不再是中部主视图。

注意：`TerrainBoard` 目前依赖旧 `TransformationOperation` 的 `site_name()` 等方法——写一个薄适配层 `scripts/conquest/terrain_adapter.gd`，只提供 TerrainBoard 需要的节点坐标字典，不引入旧业务逻辑。

### S3-T3：战场 3D 视图

**修改**：战斗阶段的 HUD 中部区域改为嵌入战场 3D 视图。

复用 `TerrainBoard` 的地形生成，把编队格位映射到 3D 位置：
- 前排：z = -3，左中右 x = -4/0/+4
- 后排：z = +3，左中右 x = -4/0/+4

每个逻辑部队用一个 `MultiMeshInstance3D`（4-8 个模型）表示，从 `FieldAssets` 里取 `soldier/archer/cavalry` mesh。

血量低于 30% 时单位模型发红色光晕（ShaderMaterial uniform）。

### S3-T4：视觉验收（subagent 执行）

**主 agent** 在游戏里触发一次收储，等待 2 秒，截图 `/tmp/conquest_s3_convoy.png`。

**启动 subagent**，检查：
1. 截图中是否有粮车/货物在地形上（非空地形，有 3D 模型）
2. 是否有运动轨迹或不在起点的粮车位置

---

## S4：韩赵燕前哨五场

**目标**：补全 Q03~Q05 三场，加入骑兵、驿站、自动军令建议，真人试玩可走通五场。

### S4-T1：补全节点数据 Q03~Q05

**修改**：`data/conquest/conquest_data.json`

每个节点必填字段：
```json
{
  "id": "Q03",
  "name": "山口先遣",
  "chapter": "赵",
  "year": "前229",
  "prereqs": ["Q02"],
  "expedition_cost": {"food": 35, "supplies": 14},
  "min_units": 3,
  "open_slots": ["FL","FC","FR","BL","BC","BR"],
  "enable_orders": true,
  "terrain": [{"slot": "FC", "effect": "forest"}],
  "enemy": [...],
  "first_win_reward": {"material": 20, "material": 35, "money": 45, "supplies": 8},
  "unlock_on_win": ["cavalry_unlock", "waystation_unlock"],
  "time_budget": [350, 700],
  "region_income": {"resource": "material", "amount": 15}
}
```

Q03 敌阵包含骑兵（验证骑兵克制弩队）。
Q04 包含高地地形（高地加弩队攻击）。
Q05 不宣告燕灭，只有前哨战斗。

### S4-T2：骑兵特殊逻辑测试

**新增测试用例**：
```
T-BTL-08：骑兵在 forest 地形，伤害乘 0.8，flank 失效
T-BTL-09：骑兵列同列前排为空，骑兵突击后排弩队
T-BTL-10：骑兵列同列前排有人，骑兵按普通目标顺序攻击
```

### S4-T3：自动军令逻辑

**修改**：`conquest_core.gd`

在 `_on_tick()` 的战斗分支里加入自动军令逻辑（赵章后解锁）：
- 前排某队耐久 < 本场初始值 35% 且 E 可用 → 自动发 E
- 否则 CP == 3 且有合法集火目标 → 自动发 Q，取最低 HP 的敌方单位
- **手动命令同一步骤存在时，不执行自动命令**

加入开关 `auto_orders_enabled: bool`，命令 `toggle_auto_orders`。

### S4-T4：五场完整战役测试脚本

**新建**：`tests/run_conquest_five_battle_test.gd`

用脚本模拟从新档到 Q05 的完整经济和战斗序列（不需要图形，纯规则层），验证：
- 每场战斗有足够资源出征
- 每场胜利后解锁正确
- 五场结束后整备恢复路径成立

### S4-T5：首次真人五场试玩

> **必须亲自操作，不能用脚本替代。**

邀请一名没看过设计稿的玩家（或模拟新手视角），观察：
- 30 秒内能指出第一件要做的事
- 第一次战斗前能指出前排和后排
- 失败后能说出一个可以改变的变量
- 韩章完成时间（目标 12-15 分钟）

**记录**：
- 实际耗时
- 卡住的操作
- 截图 `/tmp/conquest_s4_fivebattle.png`（Q05 战果页）

### S4-T6：视觉验收（subagent 执行）

**启动 subagent**，传入截图，检查：
1. 显示 Q05 节点名"蓟地追击"
2. 显示胜利状态
3. 是否有骑兵相关的解锁提示（李信或骑兵格位）

---

## S5：六国十二场

**目标**：完成 Q06~Q12，加入攻城队、护运目标、工学馆科技，统一后称帝演出，开放世界篇入口。

### S5-T1：补全节点数据 Q06~Q12

**修改**：`conquest_data.json`

每场必含：敌阵（含适当兵种）、地形、出征费、首胜奖励、解锁。
Q06/Q07：有城门目标，`has_gate: true`，`gate_hp: 1200`。
Q08：`terrain: [{slot: "FC", effect: "forest"}]`，含两条路线择一（通过 advisor scheme 实现）。
Q09：护运目标，`has_escort_target: true`，`escort_hp: 800`。
Q10：楚都决战，敌方最多 6 队。
Q11：远征，出征费比普通高 1.5 倍。
Q12：齐，敌方弱阵（历史接收），限制胜利需要达到。

### S5-T2：补全科技数据

**新建**：`data/conquest/tech_data.json`

按 PDF 附录 37-42 页的科技树，录入 24 项科技：M1-M6、E1-E6、L1-L6、G1-G6。
每项字段：
```json
{
  "id": "M4",
  "name": "军制整合",
  "tier": 1,
  "cost": {"material": 30, "money": 30},
  "research_ticks": 200,
  "unlock_after": "node_Q06",
  "requires_facility": "academy",
  "effect": {"unit_hp_mult": 1.2, "unit_attack_mult": 1.2}
}
```

**修改**：`conquest_core.gd` 加入 `research_queue` 和 `command("research", {tech_id})`。

### S5-T3：称帝演出

**新建**：`scripts/ui/conquest_unification_screen.gd`

Q12 胜利后播放 30-45 秒可跳过的演出：
- 六国旗帜收束动画（每面旗帜渐出）
- 地图上秦的领土全部变色
- 文字：称帝，年号，世界地图出现

这个演出页不能阻塞存档，演出结束后写盘，演出中任意时刻 Esc 可跳过。

### S5-T4：六国完整流程自动化测试

**新建**：`tests/run_conquest_six_nations_test.gd`

用规则层脚本模拟从新档到 Q12 的完整序列，验证：
- 十二场经济链不断路（每场出征前资源充足）
- 章节解锁序列正确
- 称帝事件只触发一次

### S5-T5：视觉验收（subagent 执行）

**主 agent** 触发到称帝演出页，截图 `/tmp/conquest_s5_emperor.png`。

**启动 subagent**，检查：
1. 是否有"皇帝"或"秦始皇帝"字样
2. 是否有世界地图或扩展地图的视觉元素
3. 是否有"跳过"按钮

---

## S6：世界十八场

**目标**：补全 W1-W6 六个战区共十八场，接入地方人才、副军委派、船坞/海外仓、远洋试航。

### S6-T1：补全世界节点数据

**修改**：`conquest_data.json`

W1-W6 每个战区各有两个前置节点 + 一个核心据点：

经济初值公式（直接录入，不用运行时计算）：
- 前置节点出征费：`food = 60 + 10*w, supplies = 24 + 4*w`（w = 战区序号 1-6）
- 核心节点出征费：前置 × 1.25，向上取整
- 前置首胜奖励：`food=30+5w, material=50+10w, money=60+15w, supplies=12+2w`
- 核心首胜奖励：前置 × 1.5，向上取整

每个核心据点解锁一项设施或科技（按 PDF 第 38-39 页）。

### S6-T2：远洋试航事件 S12

**新建**：`data/conquest/events_data.json`，包含 12 个短事件（S01-S12）。

S12 是 W6 通路条件，特殊逻辑：
- 需要已建船坞 + 海外仓
- 需要 L6 研发完成
- 触发 40 秒模拟时间的"试航"
- **不用随机数决定成败**：满足条件必然成功（PDF 第 67 页）
- 成功后解锁 W6

**修改**：`conquest_core.gd` 加入 `command("trigger_event", {event_id})`。

### S6-T3：副军委派

**修改**：`conquest_core.gd`

副军任务逻辑（PDF 附录 D，第 68 页）：
- G5 解锁后出现
- 两种模板：粮道巡护（20粮5军资/60秒→30材20钱）、港路护运（25粮5军资/75秒→20材35钱）
- 最多 2 支副军并行，各用 3 支独立部队
- 每 15 秒更新已耗费用，不再动主库存
- 完成/召回：减整备 10（最低 20），不发熟练度
- 任务 ID 防重复结算

### S6-T4：世界篇完整流程测试

**新建**：`tests/run_conquest_world_test.gd`

规则层模拟 W1 核心据点全流程，验证：
- 两处前置可选顺序（先 W101 或先 W102）经济不断路
- 核心据点首胜奖励只发一次
- 副军委派资源守恒

### S6-T5：视觉验收（subagent 执行）

截图 W6 终章结算页 `/tmp/conquest_s6_world_end.png`。

**启动 subagent**，检查：
1. 是否有世界地图或全球版图元素
2. 是否有"帝国终章"或终局文字
3. 是否有成就或统计数字（战斗场数、游戏时长等）

---

## S7：Windows / Web 发行包

**目标**：从干净工作区重建，非开发 Windows 电脑可解压直接运行，Web 版在浏览器可玩，性能达标。

### S7-T1：更新构建脚本

**修改**：`tools/build_release.py`

把以下内容更新为征服模式实际值：
- `run/main_scene`：确认为 `scenes/imperial_transformation.tscn`（旧标题页入口，征服模式从标题页按钮进入）
- `include_filter`：加入 `data/conquest/*.json`
- 版本号和构建说明写入包内 `BUILD.json`，包含 commit hash、rules_version、content_version

### S7-T2：Windows 候选包验收清单

在**非开发 Windows 电脑**，从解压目录运行：

```
□ 断网启动：不报网络错误，不要求账号
□ 点"⚔ 征服世界"进入新模式
□ 新档能完成第一车粮运入仓
□ 存档，退出，重启，读档成功
□ 音乐正常（有背景音）
□ 1280×720 和 1920×1080 两种分辨率布局无遮挡
□ 中文路径安装目录（如"桌面/秦游戏/..."）不报路径错误
□ 满编双方交战时帧率 ≥ 30fps（记录帧时）
□ 六国 12 场 + 世界 18 场全部可进入
```

### S7-T3：Web 候选包验收清单

在 Chromium 浏览器（非 localhost）测试：

```
□ 加载完成（进度条跑完）
□ 声音需要用户交互解锁（点击后正常播放）
□ localStorage 存档：存档、刷新页面、读档成功
□ 移动端 Chrome 触屏：能点击按钮（不要求完整触屏适配）
□ 中文字体正常显示（不出现方块字）
```

### S7-T4：性能视觉验收（subagent 执行）

**主 agent** 在满编双方（12 个逻辑部队）战斗期间，使用 Godot debug overlay 截图 `/tmp/conquest_s7_perf.png`（显示 FPS）。

**启动 subagent**，检查：
1. 截图中 FPS 数字是否 ≥ 30
2. 是否有明显卡顿提示（如 Godot 的红色性能警告）

---

## 附录 A：测试文件对应表

| 文件 | 覆盖任务 | 运行命令 |
|------|---------|---------|
| `tests/run_conquest_economy_tests.gd` | S1-T5, S2-T2 | `godot --headless --script tests/run_conquest_economy_tests.gd` |
| `tests/run_conquest_battle_tests.gd` | S2-T3, S4-T2 | `godot --headless --script tests/run_conquest_battle_tests.gd` |
| `tests/run_conquest_save_tests.gd` | S2-T4 | `godot --headless --script tests/run_conquest_save_tests.gd` |
| `tests/run_conquest_five_battle_test.gd` | S4-T4 | `godot --headless --script tests/run_conquest_five_battle_test.gd` |
| `tests/run_conquest_six_nations_test.gd` | S5-T4 | `godot --headless --script tests/run_conquest_six_nations_test.gd` |
| `tests/run_conquest_world_test.gd` | S6-T4 | `godot --headless --script tests/run_conquest_world_test.gd` |

---

## 附录 B：视觉验收 subagent 标准提示词

每次启动视觉验收 subagent 时，主 agent 传入以下格式的 prompt：

```
你是视觉验收助手。我给你一张截图路径：<PATH>

请用 Read 工具读取该截图（如果工具支持），或用 bash 的 file 命令确认文件存在且大小 > 0。

然后用浏览器或 Playwright 打开该截图文件（file:// 路径），截取页面，回答以下问题：
<检查清单，每项 yes/no>

最终给出：PASS（所有项 yes）或 FAIL（有任意项 no，并说明哪项失败）。

注意：你是独立 subagent，不要把截图内容以 base64 或大量文本形式返回给主 agent，只返回 PASS/FAIL 和失败原因文字。
```

---

## 附录 C：数值调整流程

以下数值在 `conquest_data.json` 里，试玩后可调整，**不需要改代码**：

| 字段 | 位置 | 调整触发条件 |
|------|------|------------|
| 单位 HP/攻击/间隔 | `unit_defs[type]` | 韩章首胜耗时 < 15秒 或 > 120秒 |
| 设施产出量/间隔 | `facility_defs[type].output` | 玩家在韩章空等超过 30 秒 |
| 出征费用 | `nodes[id].expedition_cost` | 玩家在韩章无法凑够出征费 |
| 首胜奖励 | `nodes[id].first_win_reward` | 胜利后感觉"没什么可建的" |

调整任何数值后，必须重跑 `run_conquest_economy_tests.gd` 和 `run_conquest_battle_tests.gd`，确认测试仍然通过。

---

## 附录 D：禁止事项

以下行为在任何任务中都明确禁止：

- 修改 `scripts/core/transformation_campaign.gd` 或任何旧叙事模式代码（不破坏旧功能）
- 在 `conquest_core.gd` 外部直接修改 `economy.onhand` 或 `army.units`（必须走 command 接口）
- 把测试专用简化参数混入 `conquest_data.json`（测试读同一份生产数据）
- 在视觉验收里把截图 base64 传回主 agent（会超限）
- 以"构建成功"替代"实际运行验证"
- 以"模型能显示"替代"战斗规则通过测试"
