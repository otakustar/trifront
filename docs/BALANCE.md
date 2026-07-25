# TriFront 发布平衡基线 v1

当前状态：`HardLimitsPassed=true`、`ProductionReady=false`、`Code=SOURCE_PASS_REVIEW_REQUIRED`。

`ReleaseBalanceSpec v1` 是 `SOURCE_CONTRACT_ONLY`。它用于阻止明显损坏的数值和目录进入运行时，并公开需要实测与调整的问题；它不会把纯测试、Rojo 构建或调用方传入的 Evidence 提升为“可以发布”。当前战机炮候选保持 0.16 秒射速，把对人/载具单发伤害调整为 20/24；这只是静态候选，不是实战平衡结论。

## 源码硬门

- 职业必须精确为 `ASSAULT / SUPPORT / MARKSMAN`，且付费职业与商店解锁双向一致。
- 覆盖 3 个职业 × 标准/强化装甲，共 6 种防御档和 18 个步兵交战组合。
- 所有生命、伤害、射速、弹匣、换弹、射程和载具伤害必须是有限正数。
- `GameConfig` 启动时会执行完整载具硬门：三份载具规格必须使用当前 v1 schema，并覆盖 `VehicleCombatSpec` 全部运行时玩法数值、四级受损状态及阈值/特效率、两项能力的身份与时长、严格数组/键集合、烟幕偏移/预算、受损机动单调性、对局 TTK、受损后最低飞行速度和加力组合。射线严格不超过 15,000 studs、`Explosion.BlastRadius` 不超过 100 studs、每段碰撞 sweep 不超过 1,024 studs；坦克与战机共用 0.1 秒模拟步长上限，派生加力速度也必须保持 sweep 安全。其余宽松安全上限只阻止溢出或等同失效的配置，不替代更严格的实战平衡区间。任一直接或派生非法值均触发 `VEHICLE_CONFIG_INVALID`。
- 主武器不能一枪爆头；身体击杀需求必须为 2–7 发；每个强化目标至少保留 3 个单弹匣理论击杀容量。
- 商店 `ItemOrder/Items` 必须双向一致，不允许隐藏可购买项目；价格必须为有限非负整数；武器与载具映射必须唯一。
- Robux Pass 只允许精确字段白名单、`BenefitKind=COSMETIC` 和 `GameplayImpact=NONE`；Developer Product 只允许 C50/C150/C400 的显式 Credits 商品字段、严格递增额度和唯一 ID。未知字段直接拒绝。
- 载具许可证不能免费；经济事件必须是有限非负整数且与 `EventOrder` 双向一致。

## 移动完整性发布边界

- `MovementIntegritySpec v15` 保留 v14 的水平装配速度门、v13 的服务器所有权规则和 v12 的全部阈值：服务器可纠正 `HARD_SPEED`、`HARD_VERTICAL_RISE`、无效根部状态、达到既有 incident 门槛的持续 `SPEED` / `VERTICAL_RISE` / `HOVER`、1.25 秒内连续四次且同时包含水平/垂直证据的 `MIXED_MOVEMENT`、1.25 秒内带干净间隔的三次水平/垂直可疑采样 `INTERMITTENT_MOVEMENT`，以及 1.5 秒内两次穿越同一静态墙体的 `WALL_CROSSING_CORROBORATED`。单次软异常不会纠正，但间歇窗口到期前不得更新安全锚点或恢复关键动作；到期后无处罚释放。单次穿墙证据继续只观察。载具进入只有在座椅位于 `TriFrontRuntime`、座椅/模型的 `VehicleId` 与 `VehicleType` 完全一致且类型为 Tank/Jet 时才受信；未授权座椅不会清空安全锚点、服务端迁移或纠正隔离，退出时必须恢复新鲜锚点，无锚点则继续硬锁。
- 射击、换弹、投掷、侦察、上车和开始救援采用服务端动作白名单并同步复核最新根部/头部姿态。软异常、过期姿态或头部装配异常只拒绝并记录；动作时出现硬水平/垂直位移或无效根部会立即恢复到新鲜安全锚点，不再等待下一次 4Hz 采样。
- 纠正只恢复同角色、同回合且不超过 2 秒的安全锚点，并清零装配速度；硬水平/垂直/根部异常缺少新鲜锚点时继续锁定关键动作，持续软异常缺少锚点时只观察且不提交纠正窗口；干净样本不能把已达到 incident 的异常终点洗成安全点。普通纠正窗口在 30 秒内第 3 次升级为 `ESCALATED_CORRECT`；另一个独立硬纠正窗口只统计硬异常，第 5 次硬纠正才成为 `HARD_LOCK_CORRECT`，随后持续重申已验证锚点且不重复增加 incident/纠正/硬锁计数，直到可信服务端迁移或重生。持续软异常不会增加硬纠正计数。
- v13 在纠正隔离、突发硬锁或强制硬锁期间，把未锚定角色根部的网络所有权租给服务器；隔离解除、可信服务端迁移、受信载具进入、死亡或角色移除时恢复 Roblox 自动网络所有权。该策略不改变移动、伤害、经济或载具数值，并公开 claim/release/failure 计数供 Runtime 验收。
- v14 新增服务器观测的水平装配速度门：允许值固定为 `EffectiveWalkSpeed × 1.75 + 4 studs/s`。单次超限只观察且 `Hard=false`，连续三次才沿用现有软纠正；射击等关键动作在实时速度超限时立即以 `HORIZONTAL_VELOCITY/HORIZONTAL` 软拒绝。它公开玩家级观测/允许速度、可疑采样与事件序号及全局总数，不改变位移阈值、硬纠正窗口、惩罚、伤害、经济或载具数值。
- v15 固化纠正生命周期：人物重生清空普通纠正/升级窗口并释放当前 burst lock，但保留严重纠正次数与原始 30 秒窗口，不能靠重置人物洗掉严重证据；`RoundNumber` 变化会同时清空普通与严重窗口及 burst lock，避免跨回合误伤。玩家属性公开 lifecycle serial/code，服务器公开 policy v1 readiness。
- `PenaltyMode=NONE`，硬锁是可恢复的服务端安全状态；本轮没有增加踢人/封禁，也没有修改生命、伤害、击杀、死亡、Credits、商店或载具经济数值。
- `ProductionReady=false` 不变。必须先在 Studio Runtime 与完整三客户端中确认真实未锚定装配的即时动作拒绝、三次软纠正、玩家隔离、`GetNetworkOwner()==nil`、`GetNetworkOwnershipAuto()==false` 及恢复后的自动所有权，再通过 100/200/350 ms、丢包和正常碰撞/爆炸冲量/斜坡/跳跃下的误判与生命周期验证，才能进入发布候选。

## 载具视觉 LOD 发布边界

- `VehicleVisualLodSpec v1` 只控制客户端展示。碰撞、查询、阵营色和未知角色全部强制为 `CORE`；本地驾驶员看到完整载具，非法属性按可见处理。
- 六辆初始载具的源码合同是 `432 = CORE 315 + SECONDARY 57 + DETAIL 60`。LOW 的 secondary/detail 距离为 `200/90` studs，BALANCED 为 `320/180`，HIGH 恢复地图内完整细节，边界迟滞为 20 studs。
- LOD 只写客户端 `LocalTransparencyModifier`，不删除实例，不减少网络复制、服务器模拟、碰撞或查询，也不改变生命、伤害、速度、射速、载具权限、经济或胜利规则。因此它不是平衡调整，也不能作为发布性能证据。
- `ProductionReady=false` 不变。必须取得 Studio Runtime 的标签总数、三客户端 `vehicle_visual_lod=profile_distance_pass`、LOW/HIGH 视觉对比、Streaming 往返恢复，以及低/中/高设备 MicroProfiler、帧率、温度和内存记录，才能判断是否保留该候选。

## 当前步兵矩阵

TTK 从第一发命中按 `t=0` 计算，不包含网络延迟、命中率、掩体、散布或移动。

| 武器 | 标准 95/100/105 HP 身体 | 强化 120/125/130 HP 身体 | 关键爆头结果 |
|---|---|---|---|
| AR-27 | 4 发 / 0.33 秒 | 5 发 / 0.44 秒 | 对标准 Marksman 2 发，其余标准 3 发；强化均 3 发 |
| MG-60 | 均为 5 发 / 0.36 秒 | 均为 6 发 / 0.45 秒 | 标准 Marksman 3 发 / 0.18 秒，其余标准及全部强化均为 4 发 / 0.27 秒 |
| DMR-52 | 3 发 / 1.20 秒 | 3 发 / 1.20 秒 | 标准和强化均 2 发 / 0.60 秒 |

最低基础生命为 95。MG-60 采用 22 伤害、1.5 倍爆头和 0.09 秒间隔，把标准/强化身体击杀稳定为 5/6 发并关闭 `ARMOR_BODY_STK_SPIKE`。DMR-52 采用 47 伤害、1.6 倍爆头和 0.60 秒间隔。满伤害爆头为 75.2，距一枪击杀仍有 19.8 HP 余量；六种标准/强化目标均从身体 3 发变为爆头 2 发，爆头节省一发和 0.60 秒。该候选关闭 `HEADSHOT_NO_STK_GAIN`、`ARMOR_TTK_SPIKE` 与 `REINFORCED_TTK_HIGH`，并继续关闭 `HEADSHOT_MARGIN_LOW`。

步枪距离伤害衰减 v1 使用服务端射线距离线性计算，并同样作用于人物和载具：AR-27 在 120 studs 内为 100%，600 studs 后最低 65%；MG-60 为 100→500 studs、最低 70%；DMR-52 为 250→1000 studs、最低 75%。上表只代表满伤害区的静态 TTK。

## 当前载具矩阵

| 攻击者 → 目标 | 命中数 | TTK |
|---|---:|---:|
| Tank → Tank | 4 | 6.60 秒 |
| Tank → Jet | 3 | 4.40 秒 |
| Jet → Tank | 28 | 4.32 秒 |
| Jet → Jet | 18 | 2.72 秒 |

战机对最低生命步兵为 5 发 / 0.64 秒。坦克中心对步兵伤害为 115：标准 95/100/105 HP 目标仍会被中心命中击杀，强化 Marksman 的 120 HP 会剩余 5 HP，因此关闭 `TANK_REINFORCED_ONE_SHOT`。坦克对载具的独立 180 伤害及上表四项载具 TTK 不变。载具统一 25 秒重生，达到源码审查下限；真实对局节奏仍需验证。

## 当前经济进度矩阵

矩阵使用实际目录：活跃工资 C5/120 秒、击杀 C10、中央点 C15、最终基地占领加胜利 C35、后备津贴 C2/300 秒且每回合最多 3 次。时间列是假设持续满足可信活跃条件的理论上限，不是挂机收入。

| 项目 | 价格 | 活跃工资 | 击杀 | 中央点 | 最终基地胜利 | 后备津贴次数 |
|---|---:|---:|---:|---:|---:|---:|
| M18 烟雾弹 | C15 | 3 次 / 6 分钟 | 2 | 1 | 1 | 8 |
| M67 破片手雷 | C20 | 4 次 / 8 分钟 | 2 | 2 | 1 | 10 |
| 强化突击装甲 | C25 | 5 次 / 10 分钟 | 3 | 2 | 1 | 13 |
| M3 战地补给箱 | C30 | 6 次 / 12 分钟 | 3 | 2 | 1 | 15 |
| MG-60 永久许可 | C35 | 7 次 / 14 分钟 | 4 | 3 | 1 | 18 |
| 坦克本回合许可 | C40 | 8 次 / 16 分钟 | 4 | 3 | 2 | 20 |
| DMR-52 永久许可 | C45 | 9 次 / 18 分钟 | 5 | 3 | 2 | 23 |
| 战机本回合许可 | C60 | 12 次 / 24 分钟 | 6 | 4 | 2 | 30 |

源码硬门要求：8 行且 Armor/Weapon/Tactical/Vehicle 分布为 1/2/3/2；首件不超过 360 秒、永久项目不超过 1080 秒、全部项目不超过 1440 秒；最贵项目不超过 6 次击杀、4 次中央点或 2 次最终基地胜利；活跃小时速率至少为后备理论小时速率的 6 倍；单回合后备 C6 不能购买任何项目。该矩阵只消除“目录之间没有统一速度审计”的缺口，真实玩家每局收入、首购时间、载具占用率和囤积行为仍必须用至少 20 局实战数据校准。

## 当前必须审查的问题

- 强化装甲移动代价保持 8%，达到现有源码审查下限并关闭 `ARMOR_SPEED_TRADEOFF_WEAK`；它仍增加约 24%–26% 生命。MG 的 22 伤害把三种标准/强化目标稳定为 5/6 发身体击杀，已关闭 `ARMOR_BODY_STK_SPIKE`，但其压制感、强化装甲购买价值与团队集火仍需真实对局验证。
- DMR 当前 47 伤害在满伤害区形成稳定的 3 身体/2 爆头技能差；1300 studs 原始最大射程仍需实战审查。250 studs 后开始衰减，1000 studs 后为 35.25 身体/56.4 爆头：标准目标为 3/2 发，强化目标为 4/3 发。
- Jet→Tank、Jet→Jet 和 Jet→最低生命步兵的静态 TTK 已进入候选区间；仍必须用实际命中率、转向交战、网络延迟和载具受损状态验证 20/24 单发伤害的手感。
- AR-27 / MG-60 / DMR-52 的载具倍率为 0.25 / 0.24 / 0.28。满伤害持续命中并计入换弹时，AR 摧毁 Tank/Jet 为 93/60 发、16.42/8.59 秒，MG 为 124/80 发、17.87/10.51 秒，DMR 为 50/32 发、40.60/27.00 秒；`INFANTRY_TANK_TTK_LOW` 与 `INFANTRY_JET_TTK_LOW` 已关闭，但协同集火、实际命中率和维修压力仍需真实对局验证。
- 坦克中心伤害 115 已关闭强化 Marksman 一炮击杀 finding，但中心命中、边缘衰减、掩体遮挡和 5 HP 残血体验仍需要实战调整；载具重生已从 12 秒提高到 25 秒并关闭 `VEHICLE_RESPAWN_TOO_FAST` 源码 finding。载具许可证现为每名玩家、每种载具、每回合最多 2 次新实例部署，重生节奏与部署上限仍需 Studio 和真实对局验证手感。
- 最终基地占领保持 C25，胜利奖励从 C30 调整为 C10；最终占点者同时获得两项时共 C35，精确等于最便宜的永久 MG-60 许可并关闭 `FINAL_BASE_WIN_PAYOUT_TOO_HIGH`。C11 胜利奖励会重新越过边界。坦克摧毁奖励保持 C10；连同乘员击杀 C10 共 C20，精确等于 C40 坦克许可证的一半并关闭 `VEHICLE_REWARD_OVER_LICENSE_SHARE`。两项候选仍需真实对局验证经济速度、团队参与感和反刷效果。
- 回合现由服务器强制 20 分钟上限；截止时只有控制全部三座基地才可胜，否则按平局结算。`ROUND_DURATION_CAP_MISSING`、`NO_FALLOFF_RANGE_EXCEEDS_BASELINE` 与载具许可证部署上限均不再属于当前 finding，但真实对局时长、平局率和远距离命中体验仍需观测。
- Robux 目录仍为 `Enabled=false`、`ProductsEnabled=false`，两个 `PassId=0`、三个 `ProductId=0`；当前只能证明纯外观约束与 Credits 回执幂等源码，不能证明真实购买。

## 自动验证

```powershell
.\.tools\luau\luau.exe scripts\test_economy_progression_spec.luau
.\.tools\luau\luau.exe scripts\test_release_balance_spec.luau
```

预期输出：

```text
ECONOMY_PROGRESSION_SPEC_OK rows=8 first=360s permanent=1080s all=1440s kills=6 central=4 wins=2 rates=150/24 reserve_cap=6
RELEASE_BALANCE_SOURCE_CONTRACT_OK hard=true ready=false defenders=6 infantry=18 vehicle=4 findings=9 live_matches=20
```

完整三客户端测试未来必须同时输出：

```text
release_contract=source_only faction_loadout_catalog=3x3_pass shop_price_catalog=27/27 robux_cosmetic=studio_ownership_isolation marketplace_receipt_ingress=studio_fail_closed_pass credit_receipt=idempotent_pass infantry_vehicle_ttk=source_assault_hit_pass vehicle_reward_share=half_license_pass final_base_win_payout=weapon_boundary_pass dmr_skill_reward=body3_head2_pass armor_vehicle_balance=mg5_6_tank_survive5_pass tank_reinforced_center=assault10_pass vehicle_deployment_budget=2_per_type_pass round_limit=20m_clock_pass infantry_falloff=pass world_muzzle_fx=identity_pass
```

`tank_reinforced_center=assault10_pass` 还要求真实第 3 阵营强化 Assault 在乘员死亡后以 125 HP 重生，再由第 1 阵营真实坦克沿客户端远程链路中心命中一次，精确承受 115 伤害并剩余 10 HP；必须同时保持未击杀、K/D、Credits、积分和奖励计数不变。最低强化 Marksman 的 `120 → 5 HP` 仍由同一运行时数值与实际强化出生阶段分别锁定。

这些标记只证明运行时加载了同一份源码目录，并在 Studio 模拟所有权时没有改变战斗/经济字段；它们不证明真实 Robux 交易或发布平衡。

## 发布前仍必须取得的证据

1. Studio Runtime 与完整三客户端 smoke 实际成功。
2. 键鼠、手机、手柄在 100/200/350 ms 延迟和丢包下完成步兵、载具、商店与补给验收。
3. 在已发布私有体验完成真实 DataStore/MemoryStore 加入、离开、重进、竞争锁与服务异常测试。
4. 配置真实 PassId/ProductId 后完成 Pass 所有权与 Developer Product 首次发货、重复回执、失败重试、余额上限和退款边界验证。
5. 至少 20 局真实对局，记录职业胜率、武器命中率、TTK、载具生存时间、经济获取速度和付费外观隔离，再调整上述 finding。
