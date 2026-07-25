# Studio Playtest

## Release-balance source contract

Run the pure contract first:

```powershell
.\.tools\luau\luau.exe scripts\test_release_balance_spec.luau
```

The expected result is `RELEASE_BALANCE_SOURCE_CONTRACT_OK hard=true ready=false defenders=6 infantry=18 vehicle=4 findings=9 live_matches=20`. `ready=false` is intentional: v1 is source-only and cannot be promoted by supplied Evidence.

Run `.\\.tools\\luau\\luau.exe .\\scripts\\test_production_environment_spec.luau` before any published-service test. It must report `PRODUCTION_ENVIRONMENT_SPEC_OK version=1 default=fail_closed mismatch=fail_closed exact=ready`. Set `Config.ProductionEnvironment.ExpectedUniverseId` and its exact `AllowedPlaceIds` only after the private experience is known; until then, production persistence remains `SessionOnly` and Marketplace paths remain disabled. This source gate does not prove DataStore/MemoryStore permissions, cross-server locks, or real Robux receipts.

Run the focused economy matrix before Studio:

```powershell
.\.tools\luau\luau.exe scripts\test_economy_progression_spec.luau
```

The expected result is `ECONOMY_PROGRESSION_SPEC_OK rows=8 first=360s permanent=1080s all=1440s kills=6 central=4 wins=2 rates=150/24 reserve_cap=6`. Runtime and MultiplayerSmoke must also expose `EconomyProgressionReady=true`, eight rows, a 360-second first upgrade, a 1,440-second maximum, six maximum eliminations, and C6 reserve-round income. This is a deterministic source/catalog gate only; it does not prove how quickly real players earn or spend Credits.

The next real full three-client run must include these balance-related markers:

```text
release_contract=source_only faction_loadout_catalog=3x3_pass shop_price_catalog=27/27 robux_cosmetic=studio_ownership_isolation marketplace_receipt_ingress=studio_fail_closed_pass credit_receipt=idempotent_pass infantry_vehicle_ttk=source_assault_hit_pass vehicle_reward_share=half_license_pass final_base_win_payout=weapon_boundary_pass dmr_skill_reward=body3_head2_pass armor_vehicle_balance=mg5_6_tank_survive5_pass tank_reinforced_center=assault10_pass vehicle_deployment_budget=2_per_type_pass round_limit=20m_clock_pass infantry_falloff=pass world_muzzle_fx=identity_pass world_weapon_motion=recoil_reload_pass world_weapon_support_pose=reload_release_restore_pass
```

The focused `MonetizationOnly` scope must include the first five markers; it stops before the vehicle-deployment stage.

They prove that all three factions rendered the same three-class catalog, all 27 faction/item shop cards matched server cost/loadout/vehicle type, the source scenario enforced the two-deployment vehicle budget, Studio-simulated cosmetic ownership left the expanded combat/economy snapshot unchanged, one memory-backed Credits receipt survived save and replay without a second grant, and the deterministic rifle stage observed server-owned near/far damage. They do not prove class balance, economy balance, real Pass/Product ownership, published DataStore behavior, or production readiness. Review the 9 current findings in `BALANCE.md` before changing production numbers.

## Infantry-to-vehicle TTK three-client gate

Success now also requires `infantry_vehicle_ttk=source_assault_hit_pass`. Source/runtime must load exact AR/MG/DMR vehicle multipliers `0.25/0.24/0.28` and exact full-damage sustained Tank/Jet results: AR `93/60` shots and `16.42/8.59` seconds, MG `124/80` and `17.87/10.51`, DMR `50/32` and `40.60/27.00`. The real three-client stage fires one AR round into an empty enemy Tank and requires exactly 7 damage, one spent round, `TargetKind=VEHICLE`, no kill, no Credits/score/trusted-activity change, and successful vehicle restoration. Restoring the 22-damage MG multiplier to `0.25` must independently restore `INFANTRY_TANK_TTK_LOW`; the `0.26/0.26` and prior `0.45/0.32` mutations keep the wider automatic-rifle boundaries covered. This proves one production damage path plus the source TTK math, not sustained real-world accuracy, team focus fire, repair pressure, latency, or final vehicle survivability.

## DMR skill-reward three-client gate

Success now also requires `dmr_skill_reward=body3_head2_pass`. Source/runtime must load exact DMR values `47 damage / 1.6x headshot / 0.60s interval`, yielding three body shots in 1.20 seconds and two headshots in 0.60 seconds against all six full-damage standard/reinforced profiles. The real marksman stage must observe one 47-damage body hit, one 75.2-damage real Head-part hit, and far-distance 35.25 body damage through the production CombatService path, each with one round, one ShotFX, one HitConfirm, no kill, and monotonically advancing falloff telemetry. A 48-damage mutation must restore `HEADSHOT_NO_STK_GAIN` plus `ARMOR_TTK_SPIKE`; a 0.61-second mutation must independently restore `REINFORCED_TTK_HIGH`. Source/build evidence does not prove sight recovery, real head geometry, aim precision, latency, or device feel until the Studio and real-device gates run.

## Reinforced-armor and tank-center-damage three-client gate

Success now also requires both `armor_vehicle_balance=mg5_6_tank_survive5_pass` and `tank_reinforced_center=assault10_pass`. Source/runtime must load exact MG values `22 damage / 1.5x / 0.09s / 0.24 vehicle multiplier`, exact reinforced armor `+25 HP / 0.92x walk speed`, and exact Tank infantry damage `115`. The full-damage body matrix must be five shots against every standard profile and six against every reinforced profile; the minimum reinforced profile is 120 HP and must retain 5 HP after a center-damage calculation. Production stages require authoritative 22-damage MG hits, an actual 120-HP reinforced Marksman spawn, and Tank player-blast damage with occlusion/falloff. The new direct stage must also respawn the persisted third-faction player as a real reinforced Assault, place its root at the ray impact, fire one real Tank shot through `VehicleFire`, and observe exactly `125 → 10 HP`, one ShotFX, one HitConfirm, no kill, unchanged armor/loadout identity, and no K/D, Credits, score, or reward mutation. A 21-damage MG mutation must restore `ARMOR_BODY_STK_SPIKE`, a `0.25` MG vehicle multiplier must restore `INFANTRY_TANK_TTK_LOW`, and 120 Tank damage must restore `TANK_REINFORCED_ONE_SHOT`.

The scenario is source-complete but must not be called passed until a signed-in three-client Studio run emits both markers and the server reports the six `TankReinforcedCenter*` attributes. The actual direct target is the 125-HP reinforced Assault; the minimum 120-HP reinforced Marksman `→ 5 HP` remains a combined source/runtime and real-spawn assertion, not a second direct shot. Neither path replaces real tests of blast geometry, latency, readability, MG suppression feel, armor purchase value, or 5-HP recovery.

## Vehicle-deployment-budget three-client gate

Success now also requires `vehicle_deployment_budget=2_per_type_pass`. The full test proves that an unlicensed seat attempt consumes nothing; the first new tank consumes one deployment; exiting and later re-entering the same live tank consumes nothing; a second fresh tank consumes the final deployment; and a third fresh tank ejects the player with `DEPLOYMENT_LIMIT_REACHED`. It also verifies Tank/Jet and player isolation, same-server reconnect retention, no `ShopRevision`/DataStore pollution, shop-card remaining counts, and a zeroed budget at the next round before repurchase restores `2/2`. This scenario is source-complete but must not be called passed until a real three-client Studio run emits the marker.

## Reserve-stipend three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

Success now requires `reserve_stipend=pass`. The full test keeps active salary paused, accelerates only the reserve timer, requires all three living stationary clients to receive exactly three `RESERVE_STIPEND` events, verifies C6 total without score/K/D changes, waits beyond another interval to prove the fourth grant is blocked, and confirms the count resets to zero next round. Production timing remains 300 seconds per C2 with a three-grant round cap; there is no disconnected/offline earning. Manually verify the compact wallet text and that death, Victory, Resetting, reconnect, and long rounds cannot bypass the cap.

## Trusted-salary three-client gate

Success now also requires `salary_trust=pass`. The full test primes all three active-salary timers, drives the tank for a complete command window, and requires zero `ACTIVE_STIPEND` grants with the trusted source still `NONE` and no victory-reward eligibility. It then records one server-validated damage contribution and requires exactly one driver stipend, source `DAMAGE`, one activity-serial increment, victory-reward eligibility, and no change for the other two clients. Production movement, vehicle entry, vehicle travel, and vehicle ability input must never refresh the trusted salary window or independently qualify a player for the C10 victory reward.

## Opponent-contribution three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

Success now also requires `opponent_contribution=pair_pass`. The server resets two pair budgets through an exact-protocol Studio-only hook, accepts 250 trusted damage and rejects the next point without refreshing activity, then records three fresh-character eliminations against the same enemy. The first two must award exactly two `ELIMINATION` events; the third must add K/D, death, and a kill-feed entry for all three clients while adding no Credits, score, reward serial, directive progress, trusted activity, victory eligibility, spot assist, or occupied-vehicle reward. Reusing the third character must remain de-duplicated. A fourth elimination against the other enemy must receive a normal reward, proving pair isolation. Normal lethal damage, vehicle-occupant deaths, and downed finishes all pass the same reward eligibility into spot resolution, so a suppressed repeat still clears the marker but cannot pay an assist. Production uses a 120-second window, two rewarded eliminations, and 250 trusted damage per attacker-victim pair; respawn and reconnect do not reset it, while a new round does. This stage is source-complete but must not be called passed until the Studio run actually emits its stage marker.

## Vehicle-reward-share three-client gate

Success now also requires `vehicle_reward_share=half_license_pass`. The full test must destroy one occupied enemy tank through the real vehicle weapon path and grant exactly one C10 `ELIMINATION` plus one C10 `TANK_DESTROY`: C20 total, exactly half of the C40 tank license. The victim and third client must receive no reward, replay must grant nothing, K/D and the tank-destroy counter must advance once, and the existing attacker-victim suppression budget must still block stacked rewards when exhausted. The C11 mutation must restore `VEHICLE_REWARD_OVER_LICENSE_SHARE`. Source/build evidence does not prove the runtime grants until the full three-client Studio run emits the marker.

## Final-base win-payout three-client gate

Success now also requires `final_base_win_payout=weapon_boundary_pass`. The existing real victory path must award the final occupier exactly one C25 `BASE_CAPTURE` plus one C10 `ROUND_WIN`, for C35 total—exactly the C35 permanent MG-60 license—while the losing and third clients receive neither reward and the duplicate guard grants nothing. The winner must already have trusted contribution; movement, vehicle entry, driving, or ability input alone cannot qualify. The C11 round-win mutation must restore `FINAL_BASE_WIN_PAYOUT_TOO_HIGH`. Source/build evidence does not prove the combined production grants until the full three-client Studio run emits the marker.

## Weapon-unlock three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

Success now requires `weapon_unlocks=pass`. The full test first sends a forged direct `SUPPORT` loadout request and requires the server to keep AR-27 active with `LOCKED`; it then funds exactly C80, purchases MG-60 and DMR-52 through the real shop remote, verifies exact credit spending and permanent ownership, queues MG-60, and confirms that the weapon changes only after respawn. `ViewmodelOnly` also purchases both licenses before profile switching. Manually verify locked-button readability, horizontal/vertical shop scrolling, reconnect persistence, and that neither weapon appears on the Robux page.

The current automated Studio path remains blocked before project code by the Roblox login dialog/TLS failure recorded in `.codex/PROJECT_STATE.md`. Source tests and buildability do not replace this engine gate.

## Kill-feed three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

Success now requires `kill_feed=pass`. The focused lethal support-rifle stage checks that all three clients receive the same server serial, attacker, victim, and `SUPPORT` source exactly once, with no more than five right-edge rows, fitted text, and no center overlap. Manually repeat with an M67 frag, occupied tank destruction, and a jet cannon kill; then verify six-second expiry, round-reset cleanup, long display names, and portrait/landscape phone layouts. Source/build checks do not prove live replication or readability.

## Audio-only three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1 -Scope AudioOnly
```

Success requires `STUDIO_MULTIPLAYER_OK` with `audio_graph`, `audio_vehicle_loops`, `audio_spatial_graph`, `audio_fallback`, `audio_mix`, and `audio_mute_isolation` all marked `pass`. The vehicle-loop stage verifies six bounded spatial emitters, parked silence, occupied-tank activation, fade target shutdown, and per-client mute isolation. This proves the modern graph contract and silent fallback, not asset licensing or audible playback. Final audio still requires a published private-experience permission check and human listening; see `AUDIO_ASSETS.md`.

## Monetization-only three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1 -Scope MonetizationOnly
```

成功标准是 `credits_product_ui=disabled_safe marketplace_receipt_ingress=studio_fail_closed_pass credit_receipt=idempotent_pass monetization_ui_isolation=pass studio_purchase_block=pass premium_badge_priority=pass`。它先通过已安装的真实 `ProcessReceipt` 回调提交一个正数未知 Product ID，要求 Studio 耐久性安全门在商品解析前返回 `NotProcessedYet`，且钱包、回执账本、发货序号和存档均不变；随后再证明当前两项空 Pass ID/三项空 Product ID 的客户端隔离、禁用卡片、`MarketplacePassCatalogAuditCode=CATALOG_AUDIT_UNCONFIGURED`、`MarketplaceProductCatalogAuditCode=CATALOG_AUDIT_UNCONFIGURED`、Developer Product Universe 绑定为 false、`COMMANDER` 优先/`SUPPORTER` 回退，以及一笔 C50 显式内存回执的发放—保存—重复投递不二次加款。它不会发起真实 Robux 交易，也不能证明平台所有权或正式 DataStore。正式启用步骤见 `MONETIZATION.md`。

### Production DataStore / MemoryStore / Robux gate

1. Only configure real Pass/Product IDs in a private published test experience whose Universe/Place allowlist matches exactly. Do not enable Studio API access against the production profile store.
2. Join a fresh published server from the Roblox client. After the first valid profile loads, require `PersistenceCloudHealthReady=true`, `PersistenceCloudHealthCode=PERSISTENCE_CLOUD_READY`, and all three lock/read/write Verified attributes to be true.
3. Require `PersistenceCloudProbeRunCount <= 1`, `PersistenceCloudProbeRequestCount` between 1 and 3 when the probe was needed, and `PersistenceCloudVerified=true` on the purchasing player. Rejoin and compare Credits, equipment, and receipt-ledger state.
4. Open the same account from a second server and verify only one live lease can save or purchase. Release the first session, then prove the next session can load and own the lease.
5. During a final DataStore or MemoryStore failure, require health degradation, `DeveloperProductsEnabled=false`, zero new client price/prompt calls, and `NotProcessedYet` for paid pending receipts.
6. After service recovery and fresh lock/read/write evidence, use Roblox's low-cost Developer Product test flow. One PurchaseId must add Credits exactly once and remain present after disconnect/rejoin.

Local Luau tests, a Rojo build, and the Studio memory adapter do not prove these checks. Preserve published-server attributes, both-client logs, before/after balances, rejoin evidence, and the actual receipt result.

## Combat-integrity three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

成功标准包含 `combat_integrity=pass`。完整多人测试会验证贴近薄墙时步枪不能从墙后起射、倒地玩家不能标记或消耗战术装备、Victory 阶段射击不扣弹且不产生伤害/反馈。纯 Luau 测试只证明阶段判定、起点夹取和数值边界规则，不能替代真实角色、物理射线和网络复制验收。

## Remote-guard three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

成功标准包含 `remote_guard=pass`。完整多人测试会让一个客户端快速发送 20 次安全的换弹请求，验证超额请求被独立令牌桶拒绝、武器状态不变、另一名玩家不受影响，并在令牌补充后恢复放行。当前模式只做节流和合并遥测，不会自动踢出或封禁玩家；纯 Luau 测试不能替代真实网络复制与正式服负载验收。

RemoteGuard v2 must report both `remote_guard=pass` and `remote_guard_aggregate=pass`. The stage preserves the existing single-policy reload flood/isolation/recovery check, then rotates one player's requests across at least eight independently valid policies until the 48/s, burst-32 aggregate bucket rejects excess traffic. It also requires unchanged counters for another player and a successful request after refill. The mode remains throttle-only: no kick, ban, damage, death, Credits, or persistence mutation is permitted.

This scripted stage proves the production server limiter and replicated telemetry only after it executes in signed-in Studio. It does not prove mobile/high-latency false-positive safety or production capacity. Repeat normal touch/controller play at 100/200/350 ms plus packet loss and confirm zero aggregate rejects, then load-test concurrent players before release.

## Infantry damage-falloff source and three-client gate

First run the pure distance-damage contract:

```powershell
.\.tools\luau\luau.exe scripts\test_infantry_damage_falloff_spec.luau
```

Expected output:

```text
INFANTRY_DAMAGE_FALLOFF_SPEC_OK cases=542 version=1 profiles=3 assault=120-600/65% support=100-500/70% marksman=250-1000/75%
```

The full three-client run must also emit `infantry_falloff=pass`. For AR-27 and DMR-52, the server stage first fires inside the full-damage boundary, then beyond the falloff end distance. Health loss, replicated hit distance, multiplier, resolved damage, target kind, and revision must match the server Raycast result; the far shot must reach the exact configured minimum multiplier. MG-60 has an authoritative near-distance production hit plus pure exact 15.4/23.1 far body/head checks; its far live shot still requires manual verification. Repeat the three weapons manually against both players and enemy vehicles at boundary distances. The client request must contain no distance or multiplier field.

## Infantry-shot-request and lag-compensation shadow gate

Each rifle shot must send an infantry shot request v1 containing `Version`, `Sequence`, `ClientServerTime`, and `Direction`. Verify that `RemoteGuard` runs first; requests at 100, 200, and 350 ms simulated latency remain within the 500 ms age limit; more than 100 ms of future skew is rejected; and duplicate, out-of-order, stale, future, or malformed requests do not fire a shot. Repeat with packet loss while both shooter and target move.

Success also requires `lag_comp=shadow_pass`. The server must expose v1 `SHADOW_ONLY`, sample at 20 Hz, retain 750 ms/18 snapshots, and cap evaluation at 500 ms. The deterministic stage keeps the shooter still, records an exact server history sample while the enemy is on the ray, moves that enemy 18 studs sideways, and sends one real structured shot as soon as the sample reaches 320 ms, with a 460 ms stale-risk guard. The current-authority ray must miss; `ShotFX` and ammo must advance exactly once; `HitConfirm`, health, `LastDamageAt`, K/D, Credits, score, rewards, and the other two players' lag telemetry must remain unchanged. Only the shooter may record one `SHADOW_HIT`, the moved enemy UserId, `CurrentUserId=0`, and `Applied=false`.

The client timestamp remains non-authoritative. The service receives only the server-validated request age, uses pure historical proxies plus a separate static-world obstruction ray, and cannot return a damage decision to combat. Run the deterministic automated stage without artificial network emulation: its server-selected old sample is a source-contract fixture, not the manual latency workflow. A source/build pass is not this gate, and the automated marker alone is not high-latency acceptance. Manual 100/200/350 ms plus packet-loss tests must use a client-captured local shot time while covering moving shooter/target, friendlies crossing the ray, cover edges, destruction, respawn, vehicle enter/exit, and round reset. Historical damage must stay disabled until those results are reviewed.

Network acceptance v2 records both the protocol result and whether every accepted envelope reached real server firing during an explicit Studio capture. Run the pure policy first:

```powershell
.\.tools\luau\luau.exe scripts\test_network_acceptance_spec.luau
```

Expected output begins with `NETWORK_ACCEPTANCE_SPEC_OK cases=51 version=2 scenarios=4 samples=20 acceptance=95 target=80 gameplay=95 spacing=0.03`.

Then run four separate engine scenarios in order: `LATENCY_100`, `LATENCY_200`, `LATENCY_350`, and `PACKET_LOSS`. The latency names refer to server-observed client-to-server request age, not round-trip ping. In Studio Settings → Network, `OutboundNetworkMinDelayMs` affects this request age; inbound delay affects the opposite direction. Preserve the exact Studio settings and Performance Stats/MicroProfiler evidence with every result.

For each scenario, the server must begin a capture before the client sends exactly 20 or more natural-timestamp requests, then finalize it after delivery. Begin fails unless the round is Active and the player is alive infantry, outside a vehicle, not reloading, outside fire cooldown, on a stable loadout, and holding at least the expected request count in the current magazine. The DMR-52 ten-round magazine therefore cannot run the minimum 20-shot scenario; use a freshly loaded AR-27 or MG-60. `NetworkAcceptanceBeginCode` reports the exact gate result.

The probe action is `FireNetworkAcceptanceBurst`. It enforces spacing of at least the active weapon fire interval plus 30 ms, so normal `RemoteGuard`, fire cadence, ammo consumption, movement-action validation, and `ShotFX` remain in scope. A scenario passes only with complete expected delivery, zero sequence gaps or violations, at least 95% accepted envelopes, at least 80% ages inside its band (50–150 ms, 150–275 ms, or 275–425 ms), a gameplay outcome for every accepted envelope, zero gameplay-outcome violations, and at least 95% `APPLIED`. `APPLIED` is recorded only after ammo is consumed and the server reaches the real `ShotFX` path. Rate, reload, empty ammo, action/pose, loadout change, or other gameplay rejection must lower the application ratio. The packet-loss scenario additionally requires a server-declared external loss context and keeps all accepted ages at or below 500 ms. Re-run a failed scenario instead of editing its result.

The interactive Server Command Bar entry point is:

```luau
local module = require(game.ServerScriptService.Server.Services.CombatService)
local service = assert(module.GetStudioTestInstance())
local player = assert(game.Players:GetPlayers()[1])

service:ResetNetworkAcceptance(player)
-- Use a fresh AR-27/MG-60 magazine with at least 20 rounds and wait for fire cooldown.
assert(service:BeginNetworkAcceptanceScenario(player, "LATENCY_100", 20, 0))
-- Fire exactly 20 normal rifle requests from this client, then:
print(service:FinalizeNetworkAcceptanceScenario(player))
print(service:GetNetworkAcceptanceSnapshot(player))
```

Reload to at least 20 rounds and let the fire cooldown clear before every subsequent begin. Repeat `BeginNetworkAcceptanceScenario`/`FinalizeNetworkAcceptanceScenario` for `LATENCY_200`, `LATENCY_350`, and finally `PACKET_LOSS`. For the last call, replace the final `0` with the exact non-zero packet-loss percentage configured in Studio. Do not reset between the four scenarios; reset only before a new full suite.

`NetworkAcceptancePassed=true` is fail-closed until all four finalized scenario results pass. `NetworkAcceptance*` player attributes and `ReadNetworkAcceptance` expose expected/observed/received/accepted/rejected counts, target ratio, average/P95/max age, gaps, violations, loadout/ammo/fire-interval context, gameplay observed/applied/rejected/missing counts, application percentage, last gameplay code, loss context, and suite revision. These attributes prove what the server received and applied; they cannot prove that Studio packet loss was enabled or that `ShotFX` reached a client. A screenshot or exported test log of `OutboundNetworkLossPercent`/`InboundNetworkLossPercent` plus client visual evidence is therefore mandatory, and real cellular or constrained-Wi-Fi testing remains mandatory after Studio.

## Movement-integrity three-client gate

Run the pure policy first:

```powershell
.\.tools\luau\luau.exe scripts\test_movement_integrity_spec.luau
```

Expected output begins with `MOVEMENT_INTEGRITY_SPEC_OK cases=271 version=19` and includes `root=v1/anchored_repair`, `traversal=environment`, `mixed=4/1.25s`, `intermittent=3/1.25s+gap`, `velocity=v1/soft3`, `budget=v1/token4/soft3`, `downward=v1/fall_coherence+correction_v1`, `action=6/immediate_hard`, `correction=hard_plus_sustained_soft_plus_same_wall_plus_mixed_plus_intermittent_plus_velocity_plus_budget_plus_downward`, `vehicle=server_identity+unauthorized_exit_correct`, `burst_lock=hard5/30s`, and `ownership=v1/server_lease`.

```powershell
.\scripts\studio-multiplayer-test.ps1
```

V19 success additionally requires `MovementIntegrityRootPhysicsReady=true`, root-physics policy version `1`, numeric anchored detection/repair/failure totals, and `movement_root_physics=anchored_repair_pass`. After trusted grace has ended, the dedicated client root is anchored once; `FIRE_WEAPON` must reject, the server must unanchor and restore its fresh safe anchor, only that player's exact root/action/incident/correction counters may advance, gameplay values must remain unchanged, and recovery must publish `ROOT_OK`. The suite retains v18 `MovementIntegrityDownwardCorrectionReady=true`, grounded downward-teleport correction, and all earlier fall, budget, lifecycle, ownership, and vehicle-transition coverage.

V19 fixture rule supersedes any older re-anchoring wording below: mixed-channel, intermittent, horizontal-velocity, horizontal-budget, and hard-downward fixtures keep the character root unanchored, use temporary server network ownership for deterministic motion, disconnect their stabilizer on every outcome, and restore automatic ownership. Only the dedicated anchored-root repair stage intentionally anchors a gameplay-eligible root.

The v16 budget stage runs after the v14 velocity stage. It assigns isolated client C's unanchored assembly to the server, forces `AssemblyLinearVelocity=0`, and oscillates CFrame below the legacy per-sample displacement allowance while exceeding sustained refill. The first two budget-only suspicious samples must remain observations; the third must publish `HORIZONTAL_BUDGET/HORIZONTAL`, use the existing soft correction, preserve the hard window, and leave A/B, health, K/D, Credits, and ammo unchanged. Runtime must expose ready policy `1`, mode `TOKEN_BUCKET_SOFT3`, and capacity `4`; exact per-player/aggregate counters, replication, player isolation, fixture cleanup, and automatic-ownership recovery must pass.

Success requires `movement_integrity=hard_correction_pass`, `movement_downward=hard_correction_pass`, `movement_network_ownership=server_lease_restore_pass`, `sustained_movement=correction_pass`, `mixed_movement=correction_pass`, `intermittent_movement=correction_pass`, `movement_velocity=soft3_correction_pass`, `movement_action_guard=pass`, `movement_burst_lock=hard5_pass`, `movement_correction_lifecycle=respawn_hard_retain_pass`, `vehicle_transition=trusted_pass`, `vertical_integrity=hard_correction_pass`, `wall_integrity=same_obstacle_correction_pass`, `movement_penalty=none`, and `repeat_correction=3_pass`. The full test establishes a clean safe anchor for all three clients, leaves client A's root unanchored with automatic ownership, then requires an isolated 80-stud horizontal discontinuity to restore only A to that anchor, advance its correction serial once, switch the root to server ownership (`GetNetworkOwnershipAuto()==false`, `GetNetworkOwner()==nil`), increment the claim counter without a failure, and leave B/C unchanged. Recovery must restore automatic ownership, increment the release counter without a failure, and preserve the other clients. The test then re-anchors A for its deterministic legacy stages. It repeats the contract vertically: the ungraced client must be restored, while the client with exact Studio-only staging authorization must remain at the expected endpoint. The new downward stage then moves only dedicated client B down by 80 studs: it must publish exactly one `HARD_DOWNWARD_TELEPORT/VERTICAL` incident, restore B to its fresh safe anchor, advance both correction windows once, leave A/C incident and correction serials unchanged, preserve health, ammo, K/D, and Credits, and replicate the exact correction code/channel. B is used so C's existing sustained/mixed/intermittent correction sequence and escalation timing remain unchanged. The sustained stage moves isolated client C by 24 studs on three consecutive samples; the first two must remain soft observations, while the third must publish `SPEED/HORIZONTAL`, restore the original safe anchor, and leave A/B, health, K/D, and Credits unchanged. The mixed stage then alternates soft horizontal/vertical displacement over four consecutive samples; the first three must not create an incident, while the fourth must publish `MIXED_MOVEMENT/MIXED`, restore the original safe anchor, advance only the isolated player's mixed/correction serials, keep the hard-correction counter unchanged, and leave A/B, health, K/D, and Credits unchanged. The intermittent stage drives `SPEED, OK, SPEED, OK, SPEED`: both clean gaps must preserve the original safe-anchor timestamp and keep gameplay ineligible, while the third suspicious sample must publish `INTERMITTENT_MOVEMENT/INTERMITTENT`, become C's exact third correction with `CorrectionWindowCount=EscalatedCorrectionCount`, publish `ESCALATED_CORRECT`, increment the aggregate escalation counter once, restore that anchor, advance only C's intermittent/correction serials, preserve the hard-correction count, and leave A/B, health, K/D, and Credits unchanged. The wall stage crosses wall A once, then wall B once and requires no incident because different Instances cannot combine; an immediate reverse crossing through the same wall B must publish `WALL_CROSSING_CORROBORATED`, restore the original safe anchor, and leave the other two players unchanged. The third hard correction inside 30 seconds must publish `ESCALATED_CORRECT`; the fourth remains escalated; the fifth hard correction must publish `HARD_LOCK_CORRECT`, restore the safe anchor, replicate `HardLocked=true` and `BurstLocked=true`, reject gameplay, and leave B/C, Credits, kills, deaths, and health unchanged. A second displacement while locked must be pinned back without advancing incident, correction, escalation, or lock totals. The future stage then reloads that character: the ordinary correction window and burst lock must clear, the fifth-hard count and original hard-window timestamp must remain, `CHARACTER_RESET_HARD_RETAINED` must replicate, and automatic ownership/gameplay eligibility must recover without affecting B/C.

The v14 velocity stage runs after the legacy vehicle-transition recovery. It unanchors isolated client C, assigns its assembly to the server for the deterministic fixture, and repeatedly applies `EffectiveWalkSpeed × 1.75 + 4 + 6 studs/s`; at the 0.25-second sample interval this remains below the displacement allowance while exceeding the new velocity allowance. `FIRE_WEAPON` must be rejected immediately as soft `HORIZONTAL_VELOCITY/HORIZONTAL` without an incident, correction, hard reject, ammo change, or punishment. Samples one and two must only advance the player's velocity-observation count; sample three must publish the exact velocity incident, restore the original anchor, advance the soft correction window once without advancing the hard window, and leave A/B plus health, K/D, Credits, and ammo unchanged. The aggregate velocity counters must advance by exactly 3 observations and 1 incident, client attributes must replicate, and recovery must restore automatic network ownership with no failure. The test fixture disconnects its heartbeat and restores anchoring even on failure.

The action stage then displaces an isolated player 80 studs and synchronously invokes the production `FIRE_WEAPON` action validator before the next sample. It must reject the action, restore the exact safe anchor, advance action-reject, hard-reject, incident, and correction counters exactly once, replicate `FIRE_WEAPON/HARD_SPEED/HORIZONTAL`, and leave ammo, health, K/D, Credits, and `PenaltyMode=NONE` unchanged. An unknown action ID must fail without entering trusted telemetry. The v16 suite retains the v15 correction lifecycle and v12 vehicle-transition stage, then forces the same player into an unmanaged `VehicleSeat`: entry must remain unauthorized, the safe anchor and correction state must survive, and exit must publish `UNAUTHORIZED_VEHICLE_TRANSITION` and restore only that player to the anchor without changing health, K/D, Credits, trusted targets, or `PenaltyMode=NONE`. This deterministic service test proves immediate server correction and isolation, but it does not prove client-to-server timing for every remote.

Before release, use the real remotes to repeat teleport→fire/reload/throw/spot/enter-seat/revive-start→return at 100/200/350 ms and packet loss; each must be rejected before gameplay state changes. Also prove that a detached or displaced Head cannot alter an action origin; simultaneous or already-active soft vertical/wall evidence cannot suppress a hard correction; one/two borderline soft samples never correct but pending intermittent evidence cannot update the safe anchor or permit actions; three `SPEED/OK`-interleaved suspicious samples inside 1.25 seconds correct while an expired single observation releases without punishment; three genuine consecutive `SPEED`, `VERTICAL_RISE`, `HOVER`, `HORIZONTAL_VELOCITY`, or `HORIZONTAL_BUDGET` samples remain owned by their existing channel policy; four consecutive alternating horizontal/vertical suspicious samples remain owned by `MIXED_MOVEMENT`; four hard corrections remain recoverable; the fifth hard correction locks while an equivalent fifth soft correction does not; trusted respawn must clear the ordinary correction window/current burst lock while retaining the severe count and original hard-window timestamp, and `RoundNumber` change must clear both windows; squad deploy, revive, and valid vehicle transitions recover only to their saved server targets; moved or previously locked targets cannot launder position through those transitions; managed Tank/Jet seats authorize only with matching server identity; and unmanaged, mismatched, or out-of-runtime seats never clear the safe anchor or correction quarantine. Cover normal jump/fall/apex, slopes, stairs, doorways, corner cutting, player collisions, explosion/vehicle impulses, destructible or moving geometry, frame stalls, reconnect, and lifecycle resets, and prove legitimate short impulses refill or consume the shared budget without becoming three consecutive budget/velocity incidents. For traversal specifically, force `Climbing` and `Swimming` without nearby supporting geometry and require replicated `CLIMBING_UNCORROBORATED`/`SWIMMING_UNCORROBORATED` with no exemption; then repeat on a real `TrussPart` or server-marked `MovementIntegrityClimbable=true` part and inside occupied Terrain water, requiring `CLIMBING_CORROBORATED`/`SWIMMING_CORROBORATED`. Remove the fixture or water and prove the exemption clears while the other clients remain unchanged. Include normal traversal and hard vertical jumps in every environment. Observe the ownership visualizer during correction and recovery and require `MovementIntegrityNetworkOwnershipClaims`, `MovementIntegrityNetworkOwnershipReleases`, and `MovementIntegrityNetworkOwnershipFailures` to match the expected one-claim/one-release/no-failure transition. Version 18 must never kick, ban, damage, kill, or deduct rewards. A source/build pass is not this gate.

Current release rule is version 19: it retains the no-punishment requirement and additionally must prove anchored-root action rejection, immediate unanchor, safe-anchor restoration, exact telemetry isolation, and clean recovery under real Studio replication. Source/build success is still not this gate.

## Frontline-directive three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

成功标准包含 `frontline_directive=pass`。完整模式会为一名玩家强制分配 `OBJECTIVE` 指令，通过两次已验证的 `CENTRAL_CAPTURE` 奖励推进 HUD 从 `0/2` 到完成，并核对只额外增加 100 本轮/会话功勋、指令 Credits 为 0、普通占点反馈保持不变。测试还会确认另一名玩家的经济与指令状态完全隔离，以及完成后的第三次占点只发放普通奖励，不再增加指令进度、修订号或完成次数。

## Cross-platform-input three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

成功标准包含 `cross_platform_input=pass movement=pass input_interruption=release_pass`。完整模式会读取三台客户端各自的输入遥测，只在其中一台依次模拟 `KEYBOARD_MOUSE`、`TOUCH`、`GAMEPAD` 和原始模式，核对 17 个动作、8 个触屏候选、步兵最多 6 个可见按钮、最小 44px 热区、无重叠、无越界、文字适配和客户端隔离。三种模式都必须完成一次 ADS 按住/松开；键鼠和手柄必须完成按住/松开冲刺，触屏必须持续前推自动进入并在松开摇杆后退出。手柄模式还必须在 ADS 按住时模拟 `Gamepad1` 断开并释放 ADS，再在冲刺按住时模拟窗口失焦并释放冲刺；中断序号/代码必须精确前进且另一客户端完全不变。服务器必须按当前职业/装甲基础速度应用 1.30 倍速度，并验证射击、换弹、畸形载荷和洪泛隔离。最终仍必须使用 Studio Device Emulator、Controller Emulator 和至少一台真实移动设备检查真实事件、手势与摇杆手感。

ADS 纯测试必须得到 `INFANTRY_AIM_SPEC_OK version=1 hip_fov=70 aim_fov=55 response=13 profiles=3`，输入纯测试必须得到 `INPUT_ACTION_SPEC_OK actions=17 modes=3 interruptions=2 contexts=5 layouts=12 touch_max=6 release=focus+disconnect`，移动纯测试必须得到 `INFANTRY_MOVEMENT_SPEC_OK version=1 multiplier=1.30 forward=0.55 touch=0.92/0.72`。Runtime 还必须报告 `InputActionVersion=4`、`InputInterruptionReady=true`、`InfantryAimReady=true` 与 `InfantryMovementReady=true`。纯测试不证明操作系统真的派发断开/失焦事件、实际瞄具像素级对齐、冲刺镜头舒适度、网络所有权抗作弊边界或真实移动设备摇杆手感。

### Controller combat haptics v1

先运行 `.\.tools\luau\luau.exe .\scripts\test_haptic_feedback_spec.luau`，必须得到 `HAPTIC_FEEDBACK_SPEC_OK version=1 events=10 mode=GAMEPAD_HAPTIC_EFFECT_V1 api=HapticEffect cap=4`。Runtime 必须报告 `HapticFeedbackReady=true`、版本 `1`、API 类 `HapticEffect`、事件数 `10` 和活动上限 `4`。

登录 Studio 后运行 `.\scripts\studio-multiplayer-test.ps1`，完整模式必须输出 `haptic_feedback=api_isolation_pass`。受控阶段只把目标客户端切到 `GAMEPAD`：第一次 `BASE_CAPTURE` 必须成功播放 `UINotification`，紧接着的同事件必须只增加冷却/抑制计数且不能再次播放；键鼠隔离客户端的 `LOCAL_RIFLE_SHOT` 必须得到 `MODE_DISABLED`，第三客户端全部计数和最后事件必须不变，最后恢复各自原始输入模式。该合同只验证 API 成功路径、冷却和客户端隔离，不证明实体设备振动。

实体手柄验收必须分别覆盖步枪/坦克/战机射击、普通命中、击杀、四方向受伤、近/中/远破片爆炸、载具爆炸、救援与基地占领。确认键鼠/触屏完全无振动；持续射击不会变成长时间连续震动；220/420 studs 空间反馈在半径外消失；断开和重连手柄不会卡住效果。至少用一只 Xbox 或 PlayStation 手柄复核强度、持续时间、疲劳与无障碍舒适度，并记录控制器型号和平台。Controller Emulator 或三客户端自动化通过都不能替代这一步。

### Real combat-input acceptance v1

先运行纯规格测试，必须得到：

```powershell
.\.tools\luau\luau.exe .\scripts\test_combat_input_acceptance_spec.luau
```

```text
COMBAT_INPUT_ACCEPTANCE_SPEC_OK cases=133 version=1 scenarios=6 touch=3 gamepad=3 target=44 visible=6
```

真实采集只在自动输入模式、Active 回合、有效步兵/坦克/战机上下文和稳定视口下启动。它拒绝 Studio `SetInputMode` 强制模式以及 `DispatchDirect(..., nil)`；动作必须由处理器接受真实 `Touch` 或 `Gamepad*` InputObject。移动和视角各自还必须同时看到原始左触摸/左摇杆或右触摸/右摇杆，以及人物/载具实际响应。模式、上下文、布局或视口中途改变会结束并判失败当前场景。

在一个客户端会话中依次完成 `TOUCH_INFANTRY`、`TOUCH_TANK`、`TOUCH_JET`、`GAMEPAD_INFANTRY`、`GAMEPAD_TANK`、`GAMEPAD_JET`。步兵需要完成射击按住/松开、瞄准按住/松开、换弹、标记、战术动作和前向移动；手柄步兵还需冲刺按住/松开。坦克与战机需要完成射击按住/松开、标记、载具能力、左侧机动、右侧视角和离开载具；离开动作必须真实切回步兵。

Studio 客户端命令栏可重置并读取当前结果：

```lua
local hud = game.Players.LocalPlayer.PlayerGui.TriFrontHUD
hud.CombatInputAcceptanceControl:Invoke("Reset")
print(hud.CombatInputAcceptanceControl:Invoke("Read"))
```

最终必须同时满足 `Ready=true`、`Passed=true`、`Code=PASS`、`CompletedScenarios=6`、`RequiredScenarios=6`、`Active=false`。每次结果还要保存平台、PreferredInput、视口、布局修订号、事件数和输入源不匹配数。先在 Studio Device Emulator 与 Controller Emulator 完成一轮，再分别用真实触屏设备和真实手柄复核相关三个场景。额外中断门槛必须在按住 `RT/LT/L3` 时真实拔出或关闭手柄，并在触屏按住射击/瞄准时切后台再返回；所有按住状态和摇杆值必须归零，`InputInterruptionSerial` 必须增加，代码必须是 `GAMEPAD_DISCONNECT_ACTIVE/PASSIVE` 或 `FOCUS_RELEASE_ALL`。断开未在使用的第二只手柄不得终止键鼠/触屏按住动作。采集器、模拟中断与探针源码完成不等于设备验收通过；菜单焦点、按钮可读性、ADS/FOV 舒适度和载具主观手感仍需人工记录。

## Adaptive-quality three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

Success requires `performance_quality=pass vehicle_visual_lod=profile_distance_pass`. The controlled stage freezes the two isolation clients at their current local profiles, enters DUST_FRONT, and forces only the target through `LOW` then `HIGH`. LOW must report dust rate `40.25`, six remote weapon models/120 parts maximum, 160-stud distance, the slower visibility refresh, and a replicated continuous-effect fixture at `40/100`; HIGH must restore dust rate `115`, sixteen models/320 parts, 260 studs, and the fixture at `100/100`. Neither isolated client revision, consumer profile, nor fixture rate may change. Tagged continuous effects must preserve their authored base rates while applying `LOW/BALANCED/HIGH = 0.40/0.70/1.00`: smoke grenade `120 -> 48/84/120`, five-emitter tank smoke `30 -> 12/21/30`, and critical vehicle damage `30 -> 12/21/30`. The stage restores CLEAR weather and `AUTO` on all three clients. Pure tests must also prove three one-second low-FPS samples are required to step down, twelve healthy samples are required to step up, and the eight-second cooldown blocks oscillation.

Before the three-client gate, Runtime must report `VehicleVisualLodReady=true`, `VehicleVisualLodVersion=1`, `VehicleVisualLodTaggedPartCount=738`, and `Core/Secondary/DetailPartCount=399/120/219` for the six starting vehicles. The multiplayer stage adds a distant three-part vehicle fixture: the target client must read `LocalTransparencyModifier=0/1/1` for core/secondary/detail under LOW and `0/0/0` under HIGH, while the two frozen clients retain their own profile and modifiers. Drive each real tank and jet across 70/90/110, 180/200/220, and 300/320/340 studs to check the 20-stud hysteresis, then repeat while locally seated to prove every part stays visible. Also inspect faction silhouette, shadows, damage effects, Streaming out-and-back recovery, and visible popping. This gate proves selection behavior only; it does not prove a frame-time or memory improvement because instances, replication and physics remain present.

Real-device performance acceptance must use `ReadPerformanceQuality` after at least 60 uninterrupted one-second samples in one exact input/profile/viewport context. Require `AcceptanceReady=true`, `AcceptancePassed=true`, `AcceptanceCode=PASS`, `AcceptanceSampleCount=60`, average FPS at least 42, and P10 FPS at least 30; record `AcceptanceMinimumFps`, input mode, viewport, profile, and context with the result. Switching touch/gamepad/keyboard mode, orientation/resolution, AUTO/forced state, or quality profile must reset the count to zero. Active frame time is not clamped for acceptance; a gap above one second clears the entire window as a pause/background transition. Run this separately on low/mid/high mobile hardware, controller, 640×360 and 360×640, DUST_FRONT, 16+ visible players, simultaneous smoke grenades/tank smoke/critical vehicles, combat, and Streaming travel. This telemetry makes sustained performance fail closed, but still does not replace MicroProfiler captures, thermal observation, touch readability, or physical controller testing.

## Infantry-damage-feedback gate

纯测试必须得到 `INFANTRY_DAMAGE_FEEDBACK_SPEC_OK ... version=2 ... signal=v1/SERVER_TO_TARGET_ONLY ... flash=0.9s low=30% edges=4`。Runtime 必须报告 `InfantryDamageFeedbackReady=true`、`InfantryDamageFeedbackDirectionReady=true`、反馈版本 `2`、信号版本 `1`、信号模式 `SERVER_TO_TARGET_ONLY`、边缘数 `4`、闪烁时长 `0.9` 和低血量阈值 `0.3`。

完整三客户端战斗阶段必须同时输出 `damage_feedback=replicated_hit_pass` 和 `damage_direction=server_target_pass`。测试先记录三端健康/方向信号基线，并让受击端并发等待，再由另一阵营的 MG-60 通过真实射击链命中一次。受击端 `EventSerial`、`DirectionSignalSerial`、接受数和应用数必须各只增加 1，`DirectionEventSerial` 必须等于该次健康事件，`LastDamageAmount/LastDirectionalDamage` 必须都是 22，来源必须是 MG-60、攻击者 UserId 必须属于射手、来源位置必须在射手头部 3 studs 内。四个边缘和四个 `UIGradient` 必须存在，最大透明度、方向透明度差和方向比例必须非零且比例最大值为 1；射手和第三名客户端的全部健康/方向信号计数及最后来源不得改变。

人工检查还必须从前、后、左、右和四个对角分别承受步枪、坦克爆心、战机射击与破片手雷伤害，在 0.9 秒闪烁期间旋转镜头并确认方向随相机更新；快速连续受击必须采用最新且匹配的服务器信号，迟到/无信号伤害必须回退为四边一致。继续覆盖 1% 小伤、45% 以上重伤、治疗不闪烁、30% 边界、29% 以下脉冲、倒地、正式死亡、救援和重生。分别在 640×360、360×640、常规桌面和超宽屏检查边缘不遮挡准星、交互提示、商店、罗盘、击杀信息或触屏按钮；在明亮/低亮度、CLEAR/OVERCAST/DUST_FRONT 下检查红色辨识和舒适度。v2 只使用水平来源方向，且尚无独立强度/脉冲开关，因此不能把源码或自动合同当作无障碍验收通过。

战术罗盘纯测试必须得到 `TACTICAL_COMPASS_SPEC_OK version=1 fov=120 tick=15 update_hz=20 headings=8`。完整三客户端启动合同要求每台客户端都报告 `TacticalCompassReady=true`，存在航向、刻度条、中心准线和 ALPHA/BRAVO/CHARLIE 三个标记，且标记所有者与复制的基地状态一致。纯测试只证明角度环绕、八向标签、方位投影、视野外左右钳制和刻度排序；最终仍需在 640×360、手机横竖屏、超宽屏、步兵/坦克/战机镜头和三基地易主后人工检查遮挡、重叠、距离可读性及颜色辨识。

## Vehicle-ability three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

成功标准包含 `vehicle_abilities=pass`。完整模式会让真实驾驶员连续请求两次能力，确认服务器只接受一次：坦克生成恰好 5 个无碰撞、无触摸、无查询、无阴影的烟幕发射点，烟幕到期自动清理；战机加力期间极速上限恰好为基础值的 1.28 倍，粒子尾焰进入加力状态，并在离开驾驶座时立即取消。客户端只发送无参数“使用能力”请求，不能指定烟幕/加力、倍率、持续时间或冷却。自动化使用缩短的 Studio 时序验证生命周期；正式 8/24 秒与 5/18 秒手感仍需人工 Play。

## Vehicle-damage-state three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

成功标准包含 `vehicle_damage_states=pass`。坦克和战机初始必须为 `HEALTHY`，且三个受损粒子发射器全部关闭；生命降到 65% 时进入 `DAMAGED`，速度/转向倍率为 `0.90/0.92` 并启用烟雾与火花；生命降到 30% 时进入 `CRITICAL`，倍率为 `0.72/0.78` 并启用烟雾、火花与火焰。客户端 HUD 的状态、比率、倍率、Revision 和文字适配必须与服务端一致。战机危急状态下加力上限必须按 `基础极速 × 0.72 × 1.28` 组合，不能绕过损伤；中央维修恢复到健康阈值后必须关闭全部受损效果。最终仍需人工检查低画质粒子成本、烟火位置、颜色辨识和残血操控手感。

## Jet control-surface Runtime and three-client gate

Run the pure source test first:

```powershell
.\.tools\luau\luau.exe .\scripts\test_jet_visual_spec.luau
```

It must report `JET_VISUAL_SPEC_OK ... surfaces=v1/2 ...`. The signed-in Runtime test must then report `jet_surfaces=v1/6`, `JetControlSurfaceReady=true`, `JetControlSurfacePolicyVersion=1`, `JetControlSurfaceVehicleCount=3`, and `JetControlSurfacePartCount=6`. Each starting jet must expose exactly `LeftElevon/RightElevon`, policy mode `SERVER_INPUT_SMOOTHED_FAIL_NEUTRAL`, zero startup deflection, a forward-edge hinge, and no collision, touch, query, shadow, or `Light`.

The complete three-client run must include `jet_control_surfaces=server_input_neutral_pass`. Its real team-2 pilot sends combined positive pitch/right-roll input while stationary; the observing client must receive positive left and negative right deflection, see both anchored parts actually rotate by more than 1°, remain inside ±18°, and return both attributes and replicated transforms to within 0.5°/1° after input expiry. The test also requires two safe control-surface parts and no new instance or collision budget.

Manual acceptance is still required. Inspect takeoff, climb, dive, left/right bank, simultaneous pitch/roll, input interruption, driver exit, damage smoke, afterburner, LOW/HIGH vehicle LOD, all three faction palettes, 60/144/240 Hz, Streaming departure/return, and high-latency simulation. Reject reversed or asymmetric motion, detached hinges, visible snapping, accumulated drift, clipping into the wing, a surface hidden on the locally driven jet, or any sustained server/frame-time regression. Source and automated contracts cannot prove final animation feel or device performance.

## Round-debrief three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1
```

成功标准包含 `round_limit=20m_clock_pass` 与 `round_debrief=pass`。每回合必须复制同一份 20 分钟服务器截止时间，客户端倒计时不得自行决定结果。最终基地被占领后，服务端必须先发放胜利奖励，再一次性发布结算快照，最后进入 `Victory`；若时间耗尽且无人控制全部三座基地，必须进入 `Draw`、不发胜利奖励，并显示平局结算。三台客户端分别显示正确的胜利/战败/平局结果，并一致看到全部玩家、稳定排名和前三名；个人功勋、排名、会话 K/D、Credits、获胜状态必须匹配服务端属性。面板文字必须适配当前视口，倒计时不得为负，Victory/Draw/Resetting 期间商店与战斗输入上下文必须关闭。新回合开始后快照、前三名、倒计时和面板必须全部清空/隐藏，并获得新的完整截止时间。自动化只能证明复制和 UI 合同；20 分钟超时路径、最终字体、超长显示名、手机横竖屏和本地化可读性仍需人工/引擎验收。

## Faction visual-identity gate

```powershell
.\scripts\studio-runtime-test.ps1
```

Runtime 成功时必须得到 `FactionVisualReady=true` 和 `FactionVisualVersion=5`。人工检查三座基地和载具时，赤焰坦克/战机应呈高饱和橙红/深红结构，苍穹应呈亮青蓝/深钴结构，荒原应呈亮黄绿/深林结构；坦克分段裙板端片、炮塔 ERA 和光学护栏必须在 20–160 studs 保持阵营色可读。默认结构色的 RGB 色度不得低于 80、最大通道不得低于 180，三个军团同域默认色之间的 RGB 距离不得低于 50。基地易主后建筑结构主题必须保持不变，但旗帜、占领标记和出生高亮必须切换；坦克和战机归属改变时，结构色与霓虹阵营条纹必须一起切换。纯 Luau 测试只证明 3 个军团、3 个视觉域和每军团 36 个颜色键完整、色阶、亮度、饱和度与高亮对比满足数值约束，不能证明最终观感、材质响应或色弱可读性。

基地屋顶轮廓必须在中远距离可区分：Vanguard 是带支撑和馈源的雷达盘，Aegis 是双塔通信阵列，Nomad 是斜塔之间的完整菱形信标。三套均应恰好包含 8 个 `CanCollide=false / CanQuery=false` 构件；加上通用维护吊架、12 件室内细节、20 件建筑细节和 14 件空勤通路高亮后，每座基地总构件数必须为 211，碰撞件为 60、动态灯仍为 6。20 件建筑细节必须包含 13 个真实 Wedge、六片成对斜屋顶、五个通风件、三个军团色雨棚、四个指挥 bunker 扶壁和两根瞭望塔交叉支撑。检查 10、40、100、250、400 studs、最低与最高画质、白天/阴天/沙尘天气，确认斜屋顶、雨棚、贯通门和路线箭头有清晰层次，没有穿模、闪烁、遮挡出生点或把阵营高亮误当作占领状态。基地易主后天际线身份保持初始军团主题，只有现有动态所有权高亮换色。

每座基地坦克区必须包含 `TankServiceGantryLeftPost`、`TankServiceGantryRightPost` 和 `TankServiceGantryBeam`，三件均为 `TankServiceGantry`，并保持 `CanCollide=false / CanQuery=false / CastShadow=false`。在 20、80、160 studs 和最低/最高画质检查吊架层次、落地、穿插与闪烁；驾驶坦克前进、倒车、转向并旋转/抬升炮塔，确认横梁高于全部车体细节、立柱不侵入前进通道，镜头和射线也不受影响。

基地室内、建筑和空勤通路源码门先运行 `.\.tools\luau\luau.exe scripts\test_base_sector_layout.luau` 与 `.\.tools\luau\luau.exe scripts\test_jet_access_route.luau`，必须分别输出 `BASE_SECTOR_LAYOUT_OK version=4 parts=211 ... jet_access=14/6 ...` 和 `JET_ACCESS_ROUTE_OK policy=1 bases=3 points=6 length=56.6 ... endpoint=0.000`。Runtime 必须报告 `BaseSectorLayoutVersion=4`、`BaseSectorPartCount=211`、`BaseJetAccessGuidePartCount=14`、`BaseJetAccessRoutePointCount=6`、`JetAccessWorldRouteReady=true`，以及原有室内/建筑细节通过。逐座从 `OwnedSpawn` 沿高亮箭头穿过补给楼两道 8-stud 门到 `BoardingStep`，不得绕楼、跳跃、蹲伏或被墙体/窗户卡住；再反向返回并在三军团基地重复。源码与重叠采样仍不能替代真实 Humanoid、Streaming、网络和低端设备验收。

中央战场布局版本必须为 v9、总计 364 个部件。三座中继塔保留七件维护细节并各增加 12 件 `RelayArchitectureDetail`：椭圆 Cylinder 天线背板、四段亮色边框、双 Wedge 屋顶、亮色 Wedge 雨棚、通风件、桅杆环与双支撑；全图必须为 36 件/9 个 Wedge。每条进攻路线保留 v8 的箭头、轮辙、战损件，并在左右两侧各增加七件 `RoadsideSceneryDetail`：两块斜面岩石、树干、三段断枝和树根；全图必须为 42 件/18 个 Wedge 或 CornerWedge。所有新增件以及原有 48 件 `BattleDamageDetail` 必须 `CanCollide=false / CanTouch=false / CanQuery=false / CastShadow=false` 且不得创建动态灯。在 10/50/150/300 studs、最低/最高画质和三种天气下，从天线正面与背面检查圆盘、边框、馈源、屋顶和雨棚，再步行/驾车检查岩石、树根与断枝无闪烁、悬空、穿插或通道遮挡。

## Battlefield relay, approach, wreck, and forward-position visual gate

Run `scripts/test_battlefield_layout.luau`, then the signed-in Runtime test. Source acceptance requires `BATTLEFIELD_LAYOUT_OK version=10 parts=448 collidable=97 query=112 shadows=91 lights=3 relay_details=21 relay_architecture=36 relay_wedges=9 ... battle_damage=48 damage_wedges=24 roadside_scenery=42 scenery_wedges=18 frontline_scenery=84 ...`; Runtime must include `battlefield=v10/448/18 approach_accents=9`, `CentralFrontlineSceneryCount=84`, `BattlefieldFrontlineSceneryReady=true`, and all v9 readiness. Every approach must expose both mirrored 14-piece frontline kits: field-radio table/console/screen/antenna/tip/cable, two wire posts and two strands, plus signal pole/crossbar/fabric banner/lamp. All 84 parts must remain anchored, cosmetic-only, free of `Light` descendants, and outside the 52-stud tank lane. Inspect the electronics, banner silhouette, wire spacing and visual density at 10/50/150/300 studs in all three faction orientations.

Inspect every road-wear pair, wreck, and forward position at 10, 50, 150, and 300 studs under CLEAR, OVERCAST, and DUST_FRONT at LOW and HIGH quality. Reject the art if road wear z-fights, produces distracting moiré, floats, disappears too early, or reads as raised geometry; also reject if wreck tracks float or bury, the barrel detaches from the turret, duckboards float above the trench floor, revetments leave the trench walls, benches or panels leave their bunkers, mirrored positions lose symmetry, silhouettes flicker, or any gameplay collider enters the 52-stud tank lane. Walk and drive through every approach and fire raycasts across the markings to prove the cosmetic parts do not block movement, camera, weapons, or vehicles; then stream away and return. Source/runtime structure does not prove final composition, lighting, streaming recovery, or device performance.

## Weapon-viewmodel three-client gate

```powershell
.\scripts\studio-multiplayer-test.ps1 -Scope ViewmodelOnly
```

Studio 无法启动时，可先生成不依赖引擎的轮廓预览：

```powershell
& "$env:USERPROFILE\.cache\codex-runtimes\codex-primary-runtime\dependencies\python\python.exe" .\scripts\render_viewmodel_preview.py
```

输出为 `artifacts/viewmodel-preview.png`。渲染器直接读取 `RifleViewmodelSpec.luau`，用于检查三套武器的比例、轮廓和配件辨识度；它不能替代 Studio 中的 FOV、动画、遮挡、手感和性能验收。

成功标准是 `weapon_viewmodels=3 world_weapons=3 world_weapon_support_pose=pass profile_switch=pass client_isolation=pass`。该短测试通过真实兵种选择与重生依次验证 AR-27、MG-60、DMR-52 的第一人称模型身份、部件预算、枪口/弹匣/手臂动画角色；同时由另外两个观察客户端读取目标角色的第三人称世界武器，确认排队换装不会立即换枪、重生后才切换、每个远端角色只有一把、目标自己的客户端没有重复枪模，且三套各 20 个世界枪部件均无锚定、碰撞、触摸、查询或阴影。每把世界枪必须精确包含 18 个固定焊接、一个握把 Motor6D、一个独立弹匣 Motor6D、一个枪口发射器、一个灯光、一个 `SupportGripAttachment`，以及 Humanoid 下恰好一个指向该 Attachment 的 `TriFrontWorldWeaponSupportIK`；R15 链必须为 `LeftUpperArm → LeftHand`，R6 链必须为 `Torso → Left Arm`。该短测试不实际开火或换弹，因此不能产生 `world_muzzle_fx=identity_pass`、`world_weapon_motion=recoil_reload_pass` 或完整的支撑手松开/恢复证据。

第三人称世界武器的完整多人门标记是 `world_weapons=pass world_muzzle_fx=identity_pass world_weapon_motion=recoil_reload_pass world_weapon_support_pose=reload_release_restore_pass`。完整三客户端测试会把三名玩家放在 260 studs 可见范围内并交叉观察，检查 R15 `RightHand` 或 R6 `Right Arm` 挂点、握把与弹匣两个 Motor6D、18 个固定焊接、枪口与支撑手 Attachment、枪口发射器/灯光、对应骨架的唯一 IKControl、部件/关节/IK 上限和客户端隔离。战斗阶段还必须证明一次服务端接受的步枪射击只递增观察客户端上对应射手模型的枪口和后坐序号，显式射手 UserId 与兵种都匹配，枪口距服务端射线起点不超过 12 studs，曳光采用该枪口且观察端看到非零后坐；第二次真实射击后，服务器 `Reloading=true` 时观察端必须看到枪体动作和弹匣下沉至少 50%，同时 `SupportPoseWeight` 必须低于握持基准并与 IKControl 权重一致，结束后枪体/弹匣 Alpha 在 0.01 内归零且支撑权重恢复基准。本地玩家无重复世界枪或 IK，错误身份、错误兵种和载具事件不得绑定步兵枪口。三客户端每端只有两个远端目标，不能实际压测第 17 把枪、320 个装配部件或 16 条同时活动的 IK；高人数 cap、260 studs 跨界、实际握姿、肘部弯曲、动作观感与 Streaming 恢复仍需专门人工/引擎测试，包含 R15/R6 的站立、跑跳、死亡重生、倒地/救援、坦克/战机乘坐和远离再返回。

自动验证只能证明项目结构和 Luau 语法可构建；以下行为必须在 Roblox Studio 中验证。

先运行服务器级 Studio 冒烟测试：

```powershell
.\scripts\studio-runtime-test.ps1
```

成功标准是 `STUDIO_RUNTIME_OK`。详细引擎输出写入 `artifacts/studio-runtime.log`；人工 Play 时也可在 `ReplicatedStorage.RuntimeSelfTest.Status` 查看 `PASS` 或 `FAIL`。

三客户端核心闭环测试：

```powershell
.\scripts\studio-multiplayer-test.ps1
```

成功标准是 `STUDIO_MULTIPLAYER_OK`。该测试启动三个真实 Play 客户端，验证三队分配、动态天气三端视觉切换、版本化档案迁移/内存保存、会话锁竞争拒绝与续租、存档警告显示/恢复、换装 HUD、第一/第三人称武器模型、经济 HUD、前线指令 HUD/奖励/玩家隔离、跨平台输入模式/HUD/客户端隔离、Credits 与 Robux 外观商店隔离、倒地救援与玩家提示、战地补给箱友军治疗/补弹与贡献奖励、动态步枪参数、坦克/战机购买与控制、中央补给、基地并列冻结、临时换队构造的 `2v1` 人数优势推进，以及胜利后的回合重置。经济契约会精确核对单纯移动/驾驶不授权活跃军饷、服务器确认的真实贡献才刷新工资窗口、静止玩家零活跃收入、击杀/占点/救援/胜利奖励、有乘员载具奖励去重，以及新回合只清本轮功勋。商店契约验证默认收起、输入门、卡片状态、服务器价格、载具许可、UI 装备和重生效果；充值契约验证 Studio 不调用 Marketplace、两档外观所有权不改变任何战斗/经济字段、外观优先级正确，且徽章只向正确玩家启用。证据写入 `artifacts/studio-multiplayer.log`。

新增的标记契约会验证墙体遮挡拒绝、同队可见/敌方不可见、冷却、步兵与载具目标，以及真实击杀后的 `SPOT_ASSIST` 奖励。

## 最小测试配置

1. 用 Studio 打开 `TriFront.rbxlx`。
2. 在 `Test` 中选择 `Server & Clients`，启动 3 个客户端。
3. 确认三个玩家分别进入红、蓝、绿三个军团，出生在不同基地。

## 核心闭环

- 换装：初始为突击兵；活着选择支援兵或精确射手时只更新“下次出生”，不补弹、不换枪；新角色出生后才应用生命、移动和武器配置。
- 安全：未知字符串、数字或伪造配置表不能改变当前/待部署配置；三套战斗配置全部免费。
- 武器：突击兵均衡，支援兵拥有大弹匣与较慢机动，精确射手为高伤半自动；伤害、射速、换弹和备弹必须匹配各自配置。
- 第一人称枪模：三种兵种必须分别显示紧凑突击枪、箱式弹仓轻机枪和带瞄准镜精确步枪；每套恰好 24 个无碰撞本地部件。AR-27 的导气箍/护木侧轨与 MG-60 的导气调节器不得扩大既有枪体包围盒，在实际 70→55° ADS 插值、三种宽高比和三种运动姿态下不得进入准星保护区。换弹时只移动对应弹匣和左手角色。
- 第三人称世界武器：只为远端角色生成，三个兵种均使用 20 个枪体部件；本地角色不得出现重复世界枪或 IK。只读 `ActiveLoadoutId/LoadoutSpawnSerial`，排队选择 `PendingLoadoutId` 时模型不得改变，新角色提交后才切换。死亡、倒地、载具乘坐、超出 260 studs 或未进入最近 16 名时应连同支撑手 IK 一起移除；回到可见范围后必须恰好重建一把枪和一条 IK。全部部件必须 `Anchored=false`、`Massless=true` 且关闭碰撞、触摸、查询和阴影；检查 18 个焊接、握把/弹匣两个 Motor6D、唯一支撑握点和正确 R15/R6 左手链，并目视确认获准射击后坐、换弹期间弹匣下沉/归位及左手松开/恢复方向自然，无脱枪、反肘或穿手。
- 步枪：左键连续射击、弹匣归零、`R` 换弹；友军不受伤，敌军受伤并记录击杀/阵亡。
- 占领：各军团按基地圈内有效人数比较；最高人数并列时显示“争夺中”并冻结，唯一领先军团继续推进或回防。
- 人数优势：`2v1` 显示 `+1` 并按基础速度推进；`2v0` 显示 `+2` 并获得受控加速；换领先军团时必须先清退旧进度，不能瞬间改旗。
- 撤离：所有军团离开未完成的基地后，HUD 显示“衰减”，进度按空场衰减时间回退；不得继续显示“占领”。
- 出生：基地易主后，阵营出生点和基地颜色同步改变；没有基地的军团使用后方增援点。
- 胜负：让同一军团占领三座基地，出现胜利提示；10 秒后基地、载具、玩家和弹药重置。另需验证每回合从 20:00 倒数；时间耗尽时，三基地全控仍按胜利处理，任何混合所有权（包括 2:1:0）都必须平局且不发 `ROUND_WIN`。
- 经济：HUD 显示本轮功勋、K/D、Credits、军饷状态及可信活动来源；角色位移、上下载具、单纯驾驶和载具技能按键不得恢复活跃军饷。只有服务器确认的伤害、击杀、载具摧毁、占点推进/完成、救援、有效侦察助攻或实际友军补给可以刷新窗口；无可信贡献时显示 `AFK`，挂机仅按储备金规则获得低额封顶收入。
- 奖励：敌方击杀、中央/基地占领、胜利，以及摧毁有敌方乘员的坦克/战机按服务器配置精确发放；空载具不得发奖励，也不得刷新活跃军饷或胜利资格。
- 前线指令：每名玩家每回合只分配一项任务，并在突击、目标、侦察、支援四类间按玩家与回合稳定轮换。只有已通过普通经济账本验证的事件可以推进；重复事件键不得重复计数。完成后精确增加 100 本轮/会话功勋、0 Credits 和一次完成计数，完成状态必须锁定；新回合重置进度并轮换任务。
- 跨平台输入：键鼠、手柄和触屏必须触发同一组客户端动作并继续使用现有服务器 Remote。模式、菜单、倒地或载具上下文变化时，持续射击/瞄准必须停止，进行中的救援必须发送取消。窗口/应用失焦必须释放所有按住动作、触控引用与摇杆；手柄断开只释放该 `Gamepad*` 来源并清零它持有的摇杆，不得误停其他设备。触屏步兵最多显示 6 个动作按钮，瞄准独占一槽，救援与部署共享情境槽；坦克/战机隐藏步兵瞄准并只保留适用按钮。手柄保留 `A` 给默认跳跃/确认，`LT` 瞄准、`RT` 射击、双摇杆操控，载具提示使用 `Y`，触屏载具提示必须可点击。
- 步兵 ADS：分别用右键、`LT` 和触屏“瞄准”长按三套兵种。FOV 必须平滑从 70° 到 55°，AR-27 全息镜、MG-60 上导轨和 DMR-52 瞄准镜中心不得偏离准星保护区，准星必须缩小但仍可辨识；射击保持可用。开始换弹、打开商店、倒地、死亡、进入载具或离开 Active 回合时必须退出 ADS，松开后回到 70°，不得改变服务器伤害、射速、散布或射线方向。
- 战术罗盘：面向北/东/南/西以及跨越 359°→0° 时，标题、15° 刻度和八向标签必须连续且无跳边；三座基地标记按当前所有者着色并显示平面距离，视野外标记钳制到正确边缘。步行、倒地、重生、驾驶坦克、起降战机、基地易主和胜利/重置阶段都不得留下错误标记；紧凑布局必须把右侧击杀信息下移，不能遮挡罗盘。
- 回合：开新局后 `RoundScore` 清零，坦克/战机征用许可清除；`SessionScore`、K/D 和事件计数只在当前服务器会话内保留。Credits、永久商品和已选 Armor/Tactical 应由正式 DataStore 跨会话恢复。
- 存档：Studio 测试中 `PersistenceMode` 必须为 `Memory`，档案版本为 v2；旧 v0/v1 字段必须迁移，旧目录中的载具许可、未知商品和未来版本不能污染当前档案。保存内容只包含 Credits、永久商品、已选 Armor/Tactical 和服务器处理过的 Developer Product 回执 ID。
- 会话锁与警告：Studio 测试中 `PersistenceLockMode` 必须为 `Memory`，活动锁必须拒绝其他所有者并允许当前服务器续租；`SESSION_ONLY`、`INCOMPATIBLE`、`SAVE_RETRY` 或 `LOCK_LOST` 必须显示可读警告，恢复 `READY` 后必须隐藏。
- 天气：初始状态必须为 `CLEAR`；测试依次强制 `DUST_FRONT`、`OVERCAST`、`CLEAR`，三台客户端的 Atmosphere 密度/雾霾、Clouds 覆盖/密度、色彩饱和度、沙尘粒子开关/速率、HUD 文本和视觉修订号必须与服务器配置一致。
- 商店安全：商品价格只能来自服务器目录；伪造客户端价格不能少扣 Credits，未知商品和未拥有装备必须被拒绝，重复购买不能重复扣款。
- 强化装甲：购买后不会让当前角色瞬间回血；装备在下一次出生生效，生命上限增加 25，移动速度按目录倍率降低，职业武器弹药必须仍与当前职业一致。
- 商店 UI：按 `B` 或右下按钮打开；面板打开时准星隐藏且持续射击停止。九张 Credits 商品卡必须完整显示价格、状态和操作；装备类购买后切换为“装备”，载具许可购买后必须动态显示 `DEPLOY 剩余/2`，耗尽后显示 `ROUND LIMIT`。
- Robux 支持页：不得混入九张战斗装备卡或把平台所有权写入玩家存档。当前 `Enabled=false` 且两个 `PassId=0` 时，两张外观卡都必须显示“尚未上架”，产品信息查询、所有权查询和购买提示调用数都必须为 0；模拟支援者或指挥官权益只能改变对应 HUD/世界军牌/身份展示，同时拥有时必须显示 `COMMANDER`，移除后回退 `SUPPORTER`，不得改变 Credits、商店修订、生命、移速、弹药、装备或载具权限。
- Robux Credits：同一支持页必须完整显示 C50/C150/C400 三张充值卡。当前 `ProductsEnabled=false` 且三个 `ProductId=0` 时，三张卡都必须显示“尚未上架”，产品信息查询和购买提示调用数必须为 0；两类目录审计代码必须保持 `CATALOG_AUDIT_UNCONFIGURED`，Developer Product Universe 绑定必须为 false。Studio 即使触发三张卡也只能返回 `PRODUCT_UNCONFIGURED`。模拟 `CREDITS_FIELD` 必须只增加 C50，并把唯一 `PurchaseId` 与新余额写入同一内存档案；重复处理同一回执不得再次增加 Credits、发货序号或收据计数。真实启用时，新销售按钮必须在两类审计均为 `CATALOG_AUDIT_READY` 且 Developer Product Universe 绑定为 true 后才出现；还必须验证实时平台价格、Creator Hub Universe 绑定、C150/C400、余额上限、存档非 `READY` 时禁购、离开重进、服务故障重试和跨服务器重复投递。
- 破片手雷：购买并选择后每次出生获得 1 枚；按 `G` 投掷。近距敌人受到距离衰减伤害，投掷者/友军不受伤，完整三点掩体必须阻挡全部伤害，消耗后只有重生才补充。
- 烟雾弹：购买并选择后每次出生获得 2 枚；按 `G` 投掷。烟幕必须扩张到配置半径、不可碰撞/不可阻挡子弹、不造成生命伤害，并在配置持续时间后消散；快速连续投掷受服务器冷却限制。
- 战地补给箱：价格 C30，每次出生获得 1 个；按 `G` 部署。主体可提供小型掩体，范围环不可碰撞/查询；仅同阵营步行玩家可获得治疗和步枪备弹，敌军不得改变弹药或补给接收序号。部署者每个补给箱对每名实际受益友军最多获得一次 `FIELD_SUPPLY` 奖励，自用和重复脉冲不得刷奖。

- 战场标记：按 `Q` 后，服务器必须从角色头部沿瞄准方向重新验证目标、距离和阵营；墙后目标、友军、超距目标及冷却内重复请求不得产生标记。成功标记仅向同阵营客户端发送，持续 6 秒；标记者自己完成击杀不得获得助攻，队友完成击杀应精确获得一次 `SPOT_ASSIST`。
- 倒地救援：步兵受到致死伤害时，只有 36 studs 内存在存活步行盟友才进入 12 秒倒地；载具乘员仍直接阵亡。同阵营客户端必须出现带距离和服务器同步倒计时的世界标记，敌军不得看到，救援完成后必须清除。救援者须在 9 studs 内无遮挡持续按住 `E` 2.75 秒，标记同步显示进度；完成后目标至少恢复 45 HP，并精确奖励一次 `REVIVE`。远距离请求、敌军请求、松手中断、倒地者再次受击及超时路径必须由服务器裁决。
- 小队系统：同一军团按 UserId 稳定排序，每 4 人组成一个小队，槽位 1 为小队长；换队或离开后必须自动重编。顶部 HUD 必须显示当前 `SquadKey`、槽位和队长状态。存活小队友在 240 studs 内显示距离和生命比例标记；普通同军团成员及敌军不得获得该标记，倒地时由救援标记接管。
- 小队部署：按 `T` 在存活小队友与 `BASE` 之间循环选择下一出生点。服务器必须在选择时和实际重生时双重验证：同小队、存活、非倒地、非载具、最近 6 秒未受伤、42 studs 内无敌军且候选位置无碰撞。安全目标应在其侧后方部署；任一条件变化或找不到空位必须清除目标并回退本军团基地。
- 可破坏掩体：中央三条进攻轴各有 4 组路障，共 12 组、84 个锚定部件，必须完全位于坦克通道外。坦克炮直击应摧毁并关闭全部碰撞/查询；单枚破片手雷按距离衰减削血但不直接摧毁。同一次爆炸先按完整掩体计算人物/载具遮挡，再结算掩体损伤。破坏不得增加 K/D、功勋、Credits 或奖励序号；已毁掩体重复受伤不得增加 Revision。胜利阶段保持战损，新回合开始时恢复原姿态、满血、碰撞与查询。

## 载具

- 模型外观：每辆 detail-rev3 坦克应有 120 个 BasePart/118 个可见规格件，其中 11 个关键装甲件必须实际创建为 `WedgePart`；必须包含 12 块分段裙板、4 个诱导轮/主动轮、4 段拖缆、4 件储物、2 片挡泥板、4 块炮塔 ERA、5 件遥控武器站、2 件第二天线和 1 件光学护栏。`CoaxialHousing/CoaxialBarrel` 随炮管俯仰并保持不可碰撞、不可查询；除唯一透明碰撞代理外，新增细节也必须不可碰撞、不可查询，并按 `67/18/33` 分入 CORE/SECONDARY/DETAIL LOD。每架战机应有 130 个 BasePart，其中 26 个关键轮廓件必须实际创建为 `WedgePart/CornerWedgePart`；另有 8 件登机系统、21 件军团识别面、8 件发动机近景细节、6 条蒙皮面板线/细节和 4 扇轮舱门，近景细节按 `66/22/40` 分入 LOD。分别在 10/20/80/160/320 studs、最低/最高画质、三军团配色、起降/副翼/损伤烟火状态下检查轮廓、穿模、闪烁和细节可读性。
- 离线视觉预审：运行 Codex 自带 Python 执行 `scripts/render_vehicle_preview.py`，必须输出 `VEHICLE_PREVIEW_OK factions=3 tank_parts=118 jet_parts=128 wedges=37 routes=5` 并生成 `artifacts/vehicle-visual-review.png`；再执行 `scripts/render_jet_detail_preview.py`，必须输出 `JET_DETAIL_PREVIEW_OK budget=130 exported_parts=128 ... boarding=v3` 并生成 `artifacts/jet-detail-review.png`。逐栏检查坦克橙红/亮青蓝/亮黄绿主装甲、裙板端片、炮塔 ERA、遥控机枪、双天线和储物层次，再检查战机座舱边缘灯、登机梯架、翼尖/垂尾识别、导弹色带、喷口瓣和面板线；五条彩色路线必须全部绕开橙色停放代理，青色完整飞行包围盒必须继续包住全机。这些图不使用 Roblox 渲染、材质、Streaming、Humanoid 或物理，不能作为 Studio PASS。
- 战机登机：Runtime 必须报告 `JetBoardingRouteReady=true`、`JetBoardingPolicyVersion=3`、`JetBoardingRoutePolicyVersion=2`、`JetBoardingRouteCount=5` 和基地侧 `JetAccessWorldRouteReady=true`。停放实体代理 `ParkedCollisionProxy` 必须为 6.2×3.6×24，不能再复用 36×10.4×44 飞行扫掠包围盒。步行角色必须从出生点沿 56.6-stud 高亮路线穿过补给楼双门，再从跑道外侧、机头、机尾、左翼和右翼接近加长 `BoardingStep`；外侧点须留有 2.3-stud 额外侧向余量，并在 12 studs 提示范围内触发 `EnterVehicle`。坐入后战机保持静止直至真实驾驶输入，离座后可再次靠近；飞行撞击测试仍必须覆盖完整扫掠包围盒，不能因登机修复而穿墙。
- 战机副翼：`LeftElevon/RightElevon` 必须继续计入当前 130 部件预算；转向时反向偏转、俯仰时同向偏转、组合输入不超过 ±18°，停止输入或离座后平滑回中。两件均不得碰撞、触摸、查询、投影或创建灯光，铰点不得随长时间飞行漂移。
- 征用：主战坦克许可价格 C40，战斗机许可价格 C60；两者使用击杀、占点、胜利和活跃军饷产生的同一 Credits 余额购买。
- 服务器权限：未购买对应许可时，提示交互和直接强行坐入都必须被服务器拒绝；客户端伪造价格、余额或载具类型不能绕过真实目录价格。
- 回合许可：许可购买后无需装备，可立即驾驶己方对应载具；每名玩家每种载具每回合最多部署 2 个新实例，同一存活实例退出重进不重复消耗，失败坐入不消耗。回合重置时必须清除许可与使用次数，并允许新回合再次购买。许可和部署次数都不得进入 `OwnedItemIds` 云存档；同一服务器内断线重连应由回合内缓存恢复。
- 坦克：按 `E` 进入，`WASD` 移动/转向，鼠标瞄准，左键主炮，`X` 离开。
- 战斗机：按 `E` 进入，鼠标指向改变航向，`W/S` 调节速度，左键机炮，`X` 离开。
- 战术能力：键鼠 `G`、手柄 `LB` 或触屏“战术”键。坦克烟幕只遮挡玩家视野，不改变射线、伤害或经济；战机加力只能把服务端速度提高到配置上限，重复请求、非驾驶员、倒地/死亡或非 Active 回合必须失败。离开/摧毁战机立即取消加力，烟幕和全部临时效果必须在到期或回合重置时清除。
- 权限：敌方玩家不能进入载具；基地易主后，现有载具改归新军团并弹出旧驾驶员。
- 伤害：步枪可缓慢损伤载具；坦克炮和机炮可摧毁敌方载具，25 秒后在当前基地阵营下重生。

## 已知验证风险

- 载具采用锚定模型加服务器 `PivotTo` 的街机原型；必须实测座椅焊接、输入复制和多人视角是否稳定。
- 移动端/手柄已有输入 v4、统一 dispatcher、触屏按钮、底角避让、来源感知的按住状态和断开/失焦释放合同，但尚未完成 Device/Controller Emulator 与实体设备验收；特别需要确认蓝牙/有线手柄拔插、移动端切后台、`VehicleSeat` 模拟轴、右摇杆纵向方向、触摸拖动、ADS 长按冲突、三枪型瞄具/FOV 舒适度、ProximityPrompt、商店焦点和 640×360 横屏可读性。获授权的可听音乐/音效资产、完整角色动画和真实履带/气动仍缺失。第三人称兵种世界枪 v5 已有枪体后坐、独立弹匣换弹动作及 R15/R6 支撑手 IK 的源码与多人合同，但右手挂接、左手目标、肘部弯曲和动作方向尚未经过 R15/R6、Streaming、跑跳、倒地与载具姿态的引擎检查，也没有角色上身瞄准/换弹动画资产或材质贴图。服务器已具备第一层战斗完整性门、移动完整性 v13 的服务器所有权租约、v14 的水平装配速度防护、v15 的重生/回合纠正生命周期和按玩家隔离的统一远程洪泛预算，但所有权/速度/重生 API 的真实成功路径、合法物理冲量误判、正式服行为分析与处罚策略仍未完成，因此不能称为完整生产级反作弊。
- 天气视觉由客户端创建并平滑过渡，不直接修改武器、载具或占点数值；仍需在低端设备、低画质、窄屏及真实多人网络下检查粒子成本、能见度和 HUD 可读性。
- 军团结构调色不增加部件、灯光、碰撞或粒子成本，但当前只有源码/纯测试证据；仍需在 Studio 的晴朗、阴云、沙尘和不同画质下检查三套结构色、阵营高亮与色弱可读性。
- 装甲、武器解锁、破片手雷、烟雾弹和战地补给箱已接入版本化存档与 90 秒短租约会话锁；载具征用许可只属于当前回合，旧档中的许可必须迁移清除。本地自动化只验证隔离内存适配、迁移、序列化、竞争拒绝、续租和警告 UI，真实 DataStore/MemoryStore 的权限、预算和跨服务器时序仍需在已发布私有体验中验证。
- 云存档或会话锁不可用、读取失败、续租失败或遇到未知未来版本时，必须禁止不安全云写入并显示玩家警告；当前实现尚未经过真实服务中断、Teleport 重叠或服务器崩溃恢复验证。
- 三套第一人称枪模和第三人称世界枪体已经独立；第三人称枪体已有程序化后坐、弹匣动作和两种骨架的支撑手 IK 源码，但 R15/R6 实际握姿、材质贴图与完整检视/切枪/角色上身瞄准换弹动画仍待 Studio 调校和专门动画资产切片完成。
- 第三人称世界枪 v5 已为 `ShotFX` 保留服务端射手 UserId，并在身份、兵种与模型所有者精确一致时触发枪口粒子/灯光和对应枪型后坐；枪口距服务端验证射线起点不超过 12 studs 时，远端曳光才改从 `MuzzleAttachment` 开始，否则回退服务端 origin。服务器复制的 `Reloading` 驱动枪体、独立弹匣 Motor6D 和支撑手权重，结束后分别归零或恢复握持基准。不得按距离猜射手。纯测试和三客户端合同已接入，但真实 R15/R6、Streaming、高延迟、低画质与多人同时开火仍待 Studio/实体设备验收。
- 基地人数优势已有纯数学与三客户端换队烟雾契约，但仍需在真实 4 人以上 Play 中确认大规模进出圈、窄屏文字和网络延迟下的可读性。
- 前线指令已有纯规格、经济账本、HUD 布局和三客户端源码契约；仍需在 Studio 实跑三客户端，确认回合中途加入玩家的分配时序、真实属性复制，以及窄屏上的两行状态文字可读性。
