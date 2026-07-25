# Monetization

## 当前状态

- `FRONTLINE_SUPPORTER` 是永久 Game Pass，只提供金色 HUD 主题、头顶 `SUPPORTER` 军牌和胜利展示。
- `COMMANDER_INSIGNIA` 是永久 Game Pass，只提供蓝钢 HUD 主题、头顶 `COMMANDER` 军牌和身份展示。
- 同时拥有两项时显示优先级更高的 `COMMANDER` 外观；移除该模拟所有权后会回退到 `SUPPORTER`，不会叠加战斗效果。
- 两项都不会提供 Credits、收入倍率、武器、装甲、载具权限、伤害、生命、移速、弹药、占点、冷却或重生优势。
- 当前权威配置位于 `src/shared/ProductionConfig.luau`：`GamePassesEnabled=false`，两个 `PassIds` 都是 `0`。游戏不会查询 Marketplace、读取价格或打开购买窗口。
- Game Pass 所有权来自 Roblox 平台，不写入 `PersistenceSchema`，也不进入 Credits 商品目录。

## Credits 开发者商品与收据 v5

- `CREDITS_FIELD`、`CREDITS_STRIKE`、`CREDITS_COMMAND` 分别发放 C50、C150、C400；当前 `ProductionConfig.ProductIds` 中三个 ID 都是 `0`，且 `DeveloperProductsEnabled=false`，不会发起真实付款。
- Robux 支持页现在包含三张 Credits 充值卡和两张永久外观卡。未完整配置时，充值卡显示“尚未上架”，不会读取平台价格；完整配置后才由客户端读取实时个性化价格。
- 客户端只有在非 Studio、服务端已发布 `DeveloperProductsEnabled=true`、`PersistenceCloudHealthReady=true`，且当前玩家为 `PersistenceCloudVerified=true` 时，才允许调用 `PromptProductPurchase`。购买窗口结束只清理界面等待状态，不代表购买成功。
- 发货只允许服务器 `MarketplaceService.ProcessReceipt` 入口。客户端购买完成事件不能发 Credits。
- 真实回执在解析 Product ID 之前必须通过入口策略 v2：不能处于 Studio，当前 Universe/Place 必须与生产白名单精确匹配，PersistenceService 必须已运行且处于真实 `DataStore` 模式，并且本服务器已经成功取得 MemoryStore 租约、读取玩家档案、完成一次已验证的 DataStore 写入；任一条件不满足都返回 `NotProcessedYet`，绝不把内存、仅会话或“只启动了服务”的结果确认给平台。
- 回执入口不读取 `ProductsEnabled` 或 `DeveloperProductsEnabled`。停止新销售后，已付款但尚未完成的历史回执仍必须继续处理；已经使用过的 Product ID 映射也不能在待处理回执清空前删除。
- Marketplace 目录审计策略 v1 把“ID 已填写”和“平台商品已验证”分开。非 Studio 且生产 Universe/Place 匹配后，服务器才会用当前的 `GetProductInfoAsync` 核实每项商品名称、在售状态、正整数 Robux 价格和创建者；Developer Product 还必须出现在 `GetDeveloperProductsAsync()` 返回的当前体验商品列表中。
- 目录审计最多重试三次，任何查询失败、创建者不符、商品下架、价格异常、商品不属于当前体验、分页结构异常或页数越界都会关闭该服务器的新销售。`MarketplacePassCatalogAuditCode`、`MarketplaceProductCatalogAuditCode`、验证/失败计数和最后失败项会复制到 `GameState`，商店面板也会镜像关键状态。
- 目录审计只控制新的购买提示，不参与历史回执入口判断。即使新销售因审计失败而关闭，已付款回执仍会在生产环境和真实 DataStore 门禁通过后继续处理。
- 生产云健康策略 v1 使用 `_health:<UniverseId>:<PlaceId>` 保留键做每服务器至多一次写探针；最终键不得超过 Roblox DataStore 的 50 字符限制。普通存档写入成功也能建立写证据；任何锁、读或写的最终失败都会立刻清除对应健康标记并关闭新充值。
- `PersistenceCloudHealthReady` 是服务器级锁/读/写证据，`PersistenceCloudVerified` 还要求该玩家档案已加载、可保存、租约仍持有且状态为 `READY`。两者缺一不可。
- `PersistenceSchema` v2 把 `ProcessedReceiptIds` 与 Credits 写进同一个玩家档案 `UpdateAsync`。同一 `PurchaseId` 重放只返回 `ALREADY_PROCESSED`，不重复发放。
- 回执写入期间发生的正常收入或消费会在本地余额对账时保留；异常对账会禁止该会话继续覆盖存档，要求重连从已持久化结果恢复。
- 每个档案最多记录 4096 个回执；超过 C2,000,000 钱包上限或账本容量时返回 `NotProcessedYet`，不得确认后丢失商品。

## 上架步骤

1. 先把 TriFront 发布为私有体验；未发布体验不能创建可用的 Pass。
2. 将私有体验的 Universe ID 和允许销售的 Place ID 写入 `src/shared/ProductionConfig.luau` 的 `ExpectedUniverseId` 与 `AllowedPlaceIds`；核对无误后才设置 `EnvironmentEnabled=true`。
3. 在 Creator Dashboard 为该体验分别创建永久 Pass“前线支援者”和“指挥官徽记”，权益描述必须保持纯外观。
4. 把两个真实正整数 ID 分别写入 `ProductionConfig.PassIds`；ID 必须唯一，不能只配置其中一个后启用目录。不要直接修改 `MonetizationSpec`，它由 `ProductionConfig.ApplyMonetization` 注入正式 ID 和开关。
5. 确认两个图标、名称、描述、价格和体验归属后，再将 `ProductionConfig.GamePassesEnabled` 改为 `true`。
6. 用拥有零项、单项和两项 Pass 的测试账号进入已发布的私有体验，验证动态价格、取消购买、成功购买、优先级回退、重进所有权和服务器故障降级。

Credits 商品还必须单独完成：在 Creator Dashboard 创建三项 Developer Product，把三个唯一正整数 ID 写入 `ProductionConfig.ProductIds`，核对平台实时价格和体验归属后才设置 `ProductionConfig.DeveloperProductsEnabled=true`；随后在已发布私有体验的低价测试模式验证首次发货、同一回执重放、离开后重进、服务中断重试、接近余额上限和跨服务器重复投递。未完成这些步骤时不得启用。

启用目录后先观察服务器的两项审计代码必须为 `CATALOG_AUDIT_READY`，Developer Product 的 `MarketplaceDeveloperProductUniverseCatalogVerified` 必须为 `true`，再进行购买测试。Game Pass 与当前 Universe 的最终绑定仍要在 Creator Hub/Open Cloud 清单中逐项核对，不能仅凭同一创建者推断。

价格必须由客户端在运行时通过 Marketplace 产品信息读取，不能写死 Robux 数字。Game Pass 购买完成事件只更新界面和平台所有权状态；Developer Product 购买完成事件也只更新界面，Credits 到账只认服务器收据处理后同步的发货序号与余额。

## 本地验证

```powershell
.\.tools\luau\luau.exe .\scripts\test_monetization_spec.luau
.\.tools\luau\luau.exe .\scripts\test_persistence_health_spec.luau
.\.tools\luau\luau.exe .\scripts\test_persistence_schema.luau
.\scripts\studio-runtime-test.ps1
.\scripts\studio-multiplayer-test.ps1 -Scope MonetizationOnly
```

Studio 必须保持 `STUDIO_DISABLED`，生产云状态必须为 `PersistenceCloudHealthReady=false`、`PersistenceCloudHealthCode=PERSISTENCE_CLOUD_STUDIO_BLOCKED`，真实 Marketplace 回执入口必须发布 `MarketplaceReceiptIngressReady=false`、`MarketplaceReceiptIngressCode=RECEIPT_STUDIO_BLOCKED`，且外部产品信息、所有权查询和购买提示调用数为 0。多人夹具会先调用已安装的真实回调并证明它在商品解析前返回 `NotProcessedYet`、不改钱包或回执账本；随后显式 Studio 模拟入口才允许证明内存适配器中的一次发货、持久化和重复回执幂等。两者都不能作为真实平台购买证据。

## 正式验收边界

- 每项成功购买后，服务器分别确认 `OwnsPass_FRONTLINE_SUPPORTER=true` 或 `OwnsPass_COMMANDER_INSIGNIA=true`，同一玩家重进仍由 Roblox 平台返回所有权。
- 未拥有账号、取消购买、查询失败和错误 ID 均不得授权。
- 单独拥有、同时拥有和优先外观回退前后，Credits、战斗属性、装备、载具权限和占点效率必须完全一致。
- 每个真实 Developer Product 回执必须只增加对应的 50/150/400 Credits；重复 `PurchaseId` 的 Credits、发货序号和收据计数均不得再次增加。
- 只有确认回执 ID 与新余额已在同一次档案原子更新中持久化后才能返回 `PurchaseGranted`；玩家不在线、档案未加载、会话锁丢失、余额超限、账本已满、未知 Product ID 或 DataStore 失败必须返回 `NotProcessedYet`。
- 真实交易测试只能在发布后的私有体验执行，并应使用 Roblox 提供的测试/小额安全流程。

参考：[Roblox Passes](https://create.roblox.com/docs/production/monetization/passes)、[Developer Products](https://create.roblox.com/docs/production/monetization/developer-products)、[MarketplaceService](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService)、[Monetization design](https://create.roblox.com/docs/production/monetization)。
