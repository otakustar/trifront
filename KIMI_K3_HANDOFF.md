# TriFront / Roblox Hall — Kimi K3 交接

## 任务目标

继续完成 Battlefield 风格三军团 Roblox FPS。当前正式可试玩构建为 `artifacts/TriFront-live-v42.rbxlx`。

## 已完成

- 三军团、三基地、占领基地胜利循环。
- 步兵、枪械、坦克、战斗机与载具乘坐框架。
- `V` 切换第一/第三人称；`Shift` 奔跑。
- 职业、经济、商店、击杀/挂机奖励、HUD、天气、存档架构。
- 所有者 UserId `2235071306` 获得游戏内最高 `COMMANDER_INSIGNIA` 权限。
- v42 基地布局已完成：指挥区、检查站、后勤弹药仓库、坦克维修机库。
- 16 个原创音频母带与上传包已准备，但尚未上传到 Roblox。

## 当前已验证状态

- 正式构建：`artifacts/TriFront-live-v42.rbxlx`
- BaseSectorLayout：v18，344 parts，73 collidable。
- BattlefieldLayout：v17。
- v42 已通过源码检查和 Rojo 构建。
- Roblox Studio 最近一次 RuntimeSmoke 实测是 v39：PASS=1 / FAIL=0。
- v40–v42 尚未完成 Studio 内真实试玩验收，因此不能声称它们已通过运行时验收。
- 不得覆盖或修改根目录受保护的 `TriFront.rbxlx`。

## 从这里继续：单一小任务

制作 v43 坦克履带行走机构细节：

1. 保留现有 `LeftTrack` / `RightTrack` 连续履带主体，不创建重复履带。
2. 在上下履带回程面增加 12 个左右镜像的低成本履带垫块。
3. 不改变坦克座椅、炮口、驾驶、射击、碰撞和网络逻辑。
4. 更新对应视觉规范版本及最小测试。
5. 运行聚焦测试、Rojo 构建，并生成修改前后预览。
6. 新构建使用新文件名，禁止覆盖 v42。

## v43 验收标准

- 左右履带垫块镜像、无明显悬空或穿模。
- 不重复创建已有履带主体。
- 坦克关键隐藏对象与功能对象数量保持不变。
- 聚焦测试和 Rojo 构建通过。
- 生成 `TriFront-live-v43.rbxlx` 及一张能看清履带的对比预览。
- 如果无法在 Studio 中安全实测，明确写“仅源码/构建验证”，不得推断为运行时通过。

## 后续仍未完成

- v42/v43 Studio 真实试玩：碰撞、材质、灯光、性能、载具。
- 上传并配置 16 个 Roblox 音频资产。
- 创建并填入 2 个 Game Pass ID、3 个 Developer Product ID；完成真实 Robux 收据测试。
- 发布环境 DataStore、手机/手柄、多客户端、网络延迟测试。
- 至少 20 场多人平衡数据。
- 全地图地形、道路和模型的最终视觉验收。

## 安全边界

- 做最小、可回滚改动；不要全仓重构。
- 不修改 VPN/FlClash、账户、支付或隐私设置。
- 不自动点击 Kimi/Studio 的支付、登录或权限弹窗。
- Kimi 窗口曾抢占 Roblox Studio 焦点；进行 Studio 自动化前必须确认目标窗口和焦点。
- 不启动大量并行代理或长期高负荷脚本。
