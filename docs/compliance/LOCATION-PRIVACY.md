# 位置信息隐私草案 / Location Privacy Draft (K03)

> 状态：**草案，供产品负责人与律师审阅**。标注「需律师确认」的内容为初步判断，不构成法律意见。
> Status: **DRAFT for the owner and counsel.** Items marked 需律师确认 are preliminary, not legal advice.
> 日期 / Date: 2026-12-18
> 代码依据 / Code basis: `XXsocietyee/chengyin` @ `ce4fdadd`（只读核对 / read-only review）。路径缩写 / Path prefixes: `S/` = `chengyinhub-system/src/main/java/com/chengyinhub/business/`, `A/` = `chengyinhub-admin/src/main/java/com/chengyinhub/web/`, `SQL/` = `chengyinhub-admin/sql/`.
> 注意：`sql/base_schema_20260818.sql` 是快照，后续迁移是否均已在生产执行**未核实**。

---

## 中文

### 1. 我们实际收集哪些位置信息（按后端代码）

| # | 场景 | 存储位置 | 精度 / 内容 | 代码依据 |
|---|---|---|---|---|
| L1 | **到点打卡（arrival fix）** —— 点「我已到达」读取一次定位 | `player_node_progress.longitude/latitude`（varchar） | **客户端原始坐标，未截断** | `A/service/play/PlayBasicCommandApplication.java:872-932`；`S/service/impl/ShopDayProofServiceImpl.java:96-121`；`sql/base_schema_20260818.sql:3816-3827` |
| L1b | 打卡判定日志 | `play_arrive_guard_log` | 站点坐标、定位精度 `accuracy_m`、判定结果；**不存玩家坐标** | `SQL/migration_play_arrive_guard_log_20261022.sql:5-29` |
| L1c | 官方活动到达核验 | `event_arrival_verification` | 仅距离 `distance_m` 与精度分档，无坐标 | base_schema:2176-2196 |
| L1d | 城市定向任务 | `orient_task_attempt` | 上报位置（WGS84，7 位小数）+ 距离 | `SQL/migration_orient_geo_ar_team_20261022.sql:52-77` |
| L2 | **漫游迷雾格（fog cells）** | `roam_fog_tile.geohash7` | **geohash 7 位（约 150 m × 150 m）**；服务端只接受 7 位 | `SQL/migration_roam.sql:25-35`；`A/controller/api/ApiRoamController.java:1119-1133` |
| L2b | 漫游轨迹 | `roam_session.track_json` | 最多 300 点，5 位小数（约 1 m） | `SQL/migration_20261031_roam_session_track.sql:11`；`S/.../RoamTrackSimplifier.java:13-19` |
| L2c | 漫游其他 | `roam_stamp`（geohash7 + lat/lng）、`roam_poi_reward_log.trigger_lat/lng`、`member_visited_poi`（lat/lng） | 6 位小数等 | base_schema:4572-4579, 4640-4648, 2711-2719 |
| L3 | **附近可见（presence）** | `roam_session.last_lat/last_lng/last_report_at` | **截断到 3 位小数（约 100 m）**；**5 分钟无心跳即视为离线**；一次最多返回 20 人、半径 ≤ 3 km；他人可见：昵称、头像、探索度、点亮店数、用时 | `ApiRoamController.java:684-725`；`SQL/migration_roam_presence_20260910.sql:21-25`；`RoamMapper.xml:275-301` |
| L4 | **队伍轨迹（team trail）** | 仅 Redis `team_trail:pts:{activityId}` | 4 位小数（约 11 m），≤ 240 点；TTL = min(活动结束 + 1 h, 最后写入 + 6 h)；默认关闭；仅同场已付费报名者在开赛后可见，10 分钟前的点隐藏 | `S/service/impl/TeamTrailServiceImpl.java:28-62, 123-207, 235-236` |
| L5 | 家乡城市 | consent scene `home_city_location` | 用于首页城市 | `A/controller/api/ApiComplianceController.java:35-51` |

**发送给第三方的位置：** 仅腾讯位置服务（`apis.map.qq.com`）——天气（坐标先取整到约 5.5 km 网格）`S/service/impl/MapWeatherServiceImpl.java:27-59`；逆/正地理编码与地点联想（**原样发送坐标**）`S/service/impl/MapGeocodeServiceImpl.java:28-30,153,205`。默认关闭 `CHENGYIN_TENCENT_MAP_ENABLED:false`（`application.yml:292-296`）。未发现高德、和风天气、推送或统计 SDK。

**iOS 客户端声明（`Resources/InfoPlist.xcstrings`）：** 仅在用户主动漫游/基于位置玩法/查找附近时使用；漫游与定向赛进行中**锁屏后台持续记录**；附近可见需在漫游中主动开启。

### 2. 目的（逐项对应，最小必要）

| 数据 | 目的 | 不用于 |
|---|---|---|
| 到点打卡 | 判定是否到达站点、发放进度/奖励、反作弊 | 广告、画像、出售 |
| 迷雾格 | 展示已探索区域、计算探索度 | 同上 |
| 轨迹 | 结束后展示路线、计算距离 | 同上 |
| 附近可见 | 用户主动开启后，让附近玩家看到其大致位置 | 同上 |
| 队伍轨迹 | 同场活动的队伍互相看到位置（安全与玩法） | 同上 |

### 3. 单独同意文本

#### 3.1 中国（PIPL）—— 行踪轨迹属于敏感个人信息

依据：《个人信息保护法》第二十八条（行踪轨迹为敏感个人信息；只有在具有特定目的和充分必要性并采取严格保护措施时方可处理）、第二十九条（应取得**单独同意**）、第三十条（告知必要性及对个人权益的影响）、第三十一条（不满十四周岁未成年人的个人信息为敏感个人信息，应取得父母或其他监护人同意，并制定专门处理规则）。

**草案文本 A（漫游定位，scene `roam_location`）：**
> **开启漫游定位**
> 漫游时，城隐需要读取你的精确位置，用于：点亮你走过的街区（以约 150 米的方格记录）、记录本次漫游路线、判断是否到达店铺或地点。
> - 你的行踪轨迹属于**敏感个人信息**。我们仅在你开始漫游后读取；漫游进行中锁屏后仍会记录，系统会显示定位指示；暂停、结束漫游或在「隐私」中关闭后立即停止。
> - 漫游结束 **30 天后**，路线和方格坐标会被删除，只保留探索度、距离与徽章等统计结果。
> - 我们不会出售或向第三方提供你的位置，也不会用于广告。
> - 不同意不影响使用其他功能；你可以改用扫码或答题方式完成打卡。
> [同意并开启]　[暂不开启]

**草案文本 B（附近可见，version `roam-presence-v1`）：**
> **让附近的玩家看到你？**
> 开启后，3 公里内同时在漫游的玩家可以看到你的**大致位置（约 100 米范围）**、昵称、头像和探索进度。
> - 你暂停、离开漫游或 5 分钟没有更新位置时，自动对他人隐藏。
> - 随时可在漫游页关闭。
> [开启附近可见]　[不开启]

**草案文本 C（队伍轨迹）：**
> **与同场队伍共享位置**
> 活动进行中，同场已报名的其他队伍可看到你所在队伍的位置（约 11 米精度，仅显示最近 10 分钟）。活动结束 1 小时后或你关闭共享时立即删除。
> [共享]　[不共享]

**草案文本 D（到点打卡，一次性）：**
> 点击「我已到达」将读取一次你的位置，用于确认你在该地点附近。坐标会与本次打卡记录一起保存（保存期限见隐私政策）。

> 是否需要对每一场景分别单独同意，还是一次「位置」单独同意覆盖 A/C/D——**需律师确认**。现有后端将 `roam_location` 与 `home_city_location` 设为 `privacy_policy` 下的 scene，**无独立的「敏感个人信息」doc_type**（`ApiComplianceController.java:35-51`）——建议新增 `sensitive_location_processing` doc_type 以证明「单独同意」。

#### 3.2 美国 —— 精确地理位置（precise geolocation）

- 联邦：FTC 在 *X-Mode/Outlogic*（2024 终局令）、*InMarket*（2024 终局令）、*Kochava*（2026 规定令，待法院登记确认）中将精确位置数据视为敏感数据，要求**肯定性明示同意**、敏感地点排除计划、不出售。
- 州法：加州 CCPA/CPRA 将 1,850 英尺（约 564 m）半径内的「精确地理位置」列为敏感个人信息，用户可要求「限制使用」（Cal. Civ. Code §1798.140(w), §1798.121）；华盛顿 *My Health My Data Act* 对健康相关地点设限；部分州（如 Maryland Online Data Privacy Act）禁止出售敏感数据——**需律师按州确认**。

**Draft text (US):**
> **Turn on Roam location?**
> While you roam, Chein uses your **precise location** to light up the blocks you walk (stored as ~150 m squares), record your route, and confirm when you reach a place. Location keeps recording with the screen locked until you pause or finish; iOS shows the location indicator.
> Routes and squares are deleted **30 days** after a roam ends. We **never sell or share** your location and don't use it for ads. California residents can limit use of sensitive personal information in Settings › Privacy.
> You can skip this and check in by QR code or answer instead.
> [Allow] [Not now]

### 4. 保存期限表

| 数据 | **现状（代码）** | **建议期限** | 差距 |
|---|---|---|---|
| 到点打卡原始坐标 `player_node_progress.lat/lng` | **永久保存，无清理任务**（未发现） | 打卡成功后**立即降精度**到 geohash7 或只存距离；原始坐标 ≤ 30 天 | ⚠️ 需开发 |
| `orient_task_attempt` 上报位置 | 无清理（未发现） | 比赛结束 + 30 天 | ⚠️ |
| 迷雾格 `roam_fog_tile.geohash7` | 漫游结束 30 天后置空并以 HMAC 指纹替代（`S/service/impl/RoamLocationRetentionService.java:48-77`；`S/support/RoamLocationRetention.java:11`；每日 03:30 `S/task/DataRetentionCleanupTask.java`） | 30 天 | ✅ |
| 轨迹 `roam_session.track_json`、`last_lat/lng` | 同上 30 天置空 | 30 天 | ✅ |
| `roam_stamp` lat/lng、`member_visited_poi` | 无清理（未发现） | 30 天或降精度 | ⚠️ |
| 附近可见位置 | 5 分钟无心跳即不展示（`PRESENCE_TTL_MIN=5`），但 `last_lat/lng` 列保留至 30 天清理 | 展示 5 分钟；存储列在漫游结束时置空 | 建议改进 |
| 队伍轨迹（Redis） | min(活动结束 + 1 h, 最后写入 + 6 h)；关闭共享/结束即删 | 同 | ✅ |
| 打卡判定日志 `play_arrive_guard_log` | 无清理（不含玩家坐标） | 180 天 | 建议 |
| 同意记录 `consent_record` | 无清理 | 账户存续 + 3 年（举证） | 需律师确认 |
| 腾讯天气缓存 | Redis 12 分钟（约 5.5 km 网格） | 同 | ✅ |

### 5. 删除路径

1. **关闭漫游定位**（隐私页撤回 `roam_location`）：立即停止采集，同一事务关闭附近可见（`S/service/impl/RoamLocationConsentService.java:57-59`），撤回记录写入 `consent_record`（失败由每分钟任务重试 `RoamPresenceRevokeAuditTask`）。建议同时**提供「立即删除我的漫游轨迹」按钮**（目前只有 30 天自动清理）。
2. **关闭队伍共享 / 活动结束**：Redis 立即删除。
3. **注销账号**：7 天冷静期后执行（`S/service/impl/AccountDeregistrationServiceImpl.java:40,150,324-357`）。⚠️ **现状：注销只匿名化会员资料、订单、报名、帖子，不删除漫游、位置、同意、进度数据；`birthday` 也不在清除字段中。** 依《个人信息保护法》第四十七条（用户注销账号的应主动删除），需补充删除/匿名化：`player_node_progress` 坐标、`roam_*`、`orient_task_attempt`、`member_visited_poi`、`birthday`——**需开发 + 律师确认**同意记录的留存例外。
4. 个人信息查阅、复制、删除请求：客服渠道 15 个工作日内处理（建议）。

### 6. 不出售、不共享

- 不出售位置；不用于广告或画像；不向数据经纪商提供。
- 唯一第三方：腾讯位置服务（受托处理，用于天气与地址解析，默认关闭）。启用前需：在隐私政策「第三方共享清单」列明；评估逆地理编码是否应先降精度（目前原样发送）——**需律师确认**是属「委托处理」还是「向其他处理者提供」（第二十一条 vs 第二十三条）。

### 7. 敏感地点屏蔽清单

**现状：后端未发现敏感地点清单或排除围栏**（仅 `orient_safety_rule` 的夜间窗口和天气开关）。iOS 客户端有用户自定义「隐藏地点」（`Core/PersonalLocationSharePolicy.swift`，测试 `WP02SensitivePlaceHideTests`），只用于个人位置分享。

建议（参考 FTC *X-Mode* 令中的敏感地点定义）：
- **站点不得放置**、**迷雾格与轨迹不记录**、**附近可见自动隐藏**的地点类别：医疗机构（含生殖健康、精神健康、戒毒）、宗教场所、学校与幼儿园、儿童福利/庇护机构、家暴庇护所、监狱看守所、军事管理区、政府涉密单位、殡葬场所、劳动力/移民服务机构。
- 用户可自设「家」「公司」隐私圈（默认 300 m），圈内轨迹不上传。
- 数据来源：腾讯地图 POI 类别 + 人工维护清单；每季度更新。

### 8. 无定位模式

后端已具备：节点 `visit_check` 0=GPS / 1=扫码 / 2=线上（`SQL/migration_20261118_fe_story_visit_gate.sql:12-30`）；商户一次性二维码（60 秒有效、签名、一次性，`S/service/impl/PlayCheckinCodeServiceImpl.java:20-50`）；节点静态 `checkin_code`；定向赛替代任务 SCAN/PHOTO/QUIZ（开关 `orient.alt_task.enabled` 默认关闭）；到达兜底模式默认 NONE（`S/service/support/ArrivalPolicy.java:58-66`）。

建议：拒绝位置权限的用户应能用**扫码或文字/答题**完成所有非漫游玩法——将 `orient.alt_task.enabled` 与到达兜底默认值改为开启，并在拒绝授权后提示「改用扫码打卡」。PIPL 第十六条：不得以个人不同意处理其个人信息为由拒绝提供产品或服务（处理为提供服务所必需的除外）——漫游本身依赖位置可视为必需，其他玩法应可替代（**需律师确认**）。

### 9. 未成年人规则

**现状：** 年龄只来自用户自填 `ums_member.birthday`（`S/service/minor/AgeBand.java:18-29`，分档：<8、8–15、16–17、成年、未知）；监护人授权表 `minor_guardian_authorization`（`SQL/migration_20261022_f7_minor_guardian.sql`）；`MinorPolicy`：白天 08:00–18:00 窗口。⚠️ 开关 `minorMode`、`minorOrienteeringGate` **默认关闭**，`checkPurchase`/`checkInfoProcessing` **无生产调用方**；**未发现针对不满 14 周岁的专门处理**。

**建议规则：**
- **中国不满 14 周岁**（PIPL 第三十一条；《儿童个人信息网络保护规定》；《未成年人网络保护条例》）：任何位置功能须**监护人单独同意**；附近可见、队伍轨迹对 14 岁以下**强制关闭**；轨迹保留缩短为 7 天；制定《儿童个人信息保护规则》并单独展示。注意 `AgeBand` 的 8–15 分档跨越 14 岁界线，**需拆分为 <14 与 14–17**。
- **14–17 周岁**：附近可见默认关闭且不可开启（建议）；仅白天时段参与线下定向（已有 `MinorPolicy`）。
- **美国不满 13 周岁（COPPA，16 CFR Part 312，2025 修订，2026-04-22 起合规）**：精确到街道名+城市的地理位置属于「个人信息」，收集前须**可验证的父母同意**。建议美国 v1 对 13 岁以下**不提供**位置功能（年龄门槛：中性年龄询问，不预设默认值）。
- 年龄门槛对两地均应在首次使用定位功能前触发，而非仅注册时。

---

## English

### 1. What location data we actually collect (backend facts)

| # | Feature | Storage | Precision | Code |
|---|---|---|---|---|
| L1 | **Arrival fix** ("I'm here", one-shot) | `player_node_progress.lat/lng` | **raw client coordinates, not truncated; no purge job found** | `PlayBasicCommandApplication.java:872-932`, `ShopDayProofServiceImpl.java:96-121` |
| L1b–d | Arrival guard log / event arrival / orienteering | `play_arrive_guard_log` (no player fix), `event_arrival_verification` (distance only), `orient_task_attempt` (WGS84 7 dp) | see Chinese table |
| L2 | **Roam fog cells** | `roam_fog_tile.geohash7` | **geohash7 ≈ 150 m**; server rejects other lengths | `migration_roam.sql:25-35`, `ApiRoamController.java:1119-1133` |
| L2b | Roam track | `roam_session.track_json` | ≤ 300 pts, 5 dp (~1 m) | `migration_20261031_roam_session_track.sql:11` |
| L3 | **Presence** (nearby players) | `roam_session.last_lat/lng` | **3 dp (~100 m)**; offline after **5 min** without heartbeat; ≤ 20 people, ≤ 3 km; off by default, needs `roam-presence-v1` consent | `ApiRoamController.java:684-790` |
| L4 | **Team trail** | Redis only | 4 dp (~11 m), ≤ 240 pts; TTL min(end + 1 h, last write + 6 h); off by default; visible only to paid registrants of the same activity after start | `TeamTrailServiceImpl.java` |

Third party: Tencent Location Service only (weather gridded to ~5.5 km; geocoding sends raw coordinates); disabled by default. No ad/analytics/push SDKs found.

### 2. Purposes

Arrival verification, exploration progress, route display, opt-in nearby visibility, in-event team safety. Never advertising, profiling or sale.

### 3. Separate consent

- **China:** movement trajectory (行踪轨迹) is sensitive personal information (PIPL art. 28) requiring **separate consent** (art. 29) and notice of necessity and impact (art. 30); under-14 data is sensitive and needs guardian consent plus dedicated rules (art. 31). Draft texts A–D above. Backend has no dedicated sensitive-information `doc_type` — recommend adding `sensitive_location_processing`. Whether one consent can cover all location scenes — **需律师确认**.
- **US:** FTC orders (*X-Mode*, *InMarket*, *Kochava*) treat precise location as sensitive needing affirmative express consent; CPRA treats precise geolocation (1,850 ft radius) as sensitive PI with a right to limit; other states vary — **需律师确认**. Draft US text in §3.2.

### 4. Retention

See the table in §4 (Chinese). ✅ roam track/fog/presence columns purged 30 days after roam end; team trail auto-expires. ⚠️ **Gaps:** raw arrival coordinates, `orient_task_attempt`, `roam_stamp`, `member_visited_poi` have **no purge**; presence columns persist until the 30-day job.

### 5. Deletion paths

Revoke roam location (stops collection, turns off presence atomically); team sharing off deletes Redis data; account deletion after a 7-day cooling-off — ⚠️ **currently does not delete roam/location/consent/progress data or `birthday`**, which PIPL art. 47 likely requires — fix + **需律师确认**.

### 6. No sale / sharing

No sale, no ads, no brokers. Tencent is the only processor and is off by default; disclose it and consider coarsening geocode inputs. Entrusted processing (art. 21) vs provision (art. 23) — **需律师确认**.

### 7. Sensitive-place blocklist

**Not implemented in the backend.** Proposed categories (modelled on the FTC *X-Mode* order): medical (incl. reproductive/mental health, addiction), places of worship, schools/childcare, shelters, correctional, military, funeral, immigration/social services. Effect: no stations; fog/track not recorded; presence auto-hidden. Plus user-defined home/work privacy circles.

### 8. No-location mode

Backend supports QR (one-time 60 s merchant codes), static check-in codes, online-only nodes and SCAN/PHOTO/QUIZ alternates, but the alternates flag and arrival fallback **default off**. Recommend enabling them so users who refuse location can still play non-roam modes (PIPL art. 16 — **需律师确认**).

### 9. Minors

Age is self-reported birthday only; minor mode and guardian checks are **feature-flagged off** and partly uncalled; no under-14 handling; age band 8–15 straddles the PIPL 14 threshold. Proposed: CN under-14 → guardian separate consent, presence and team trail forced off, 7-day track retention; 14–17 → presence off; US under-13 → no location features in v1 (COPPA requires verifiable parental consent for geolocation at street+city precision; amended rule compliance date 2026-04-22). Neutral age gate before first location use.

---

## Sources / 资料来源

- 《中华人民共和国个人信息保护法》— 中国人大网 http://www.npc.gov.cn/npc/c30834/202108/a8c4e3672c74491a80b53a172bb753fe.shtml ；国家法律法规数据库 https://flk.npc.gov.cn/
- 《儿童个人信息网络保护规定》（国家网信办令第 4 号）— https://www.cac.gov.cn/2019-08/23/c_1124913903.htm
- 《未成年人网络保护条例》（国务院令第 766 号）— https://www.gov.cn/zhengce/content/202310/content_6911288.htm
- FTC — X-Mode/Outlogic final order (2024-04): https://www.ftc.gov/news-events/news/press-releases/2024/04/ftc-finalizes-order-x-mode-successor-outlogic-prohibiting-it-sharing-or-selling-sensitive-location ; case page https://www.ftc.gov/legal-library/browse/cases-proceedings/2123038-x-mode-social-inc
- FTC — InMarket final order (2024-05): https://www.ftc.gov/news-events/news/press-releases/2024/05/ftc-finalizes-order-inmarket-prohibiting-it-selling-or-sharing-precise-location-data
- FTC v. Kochava, No. 2:22-cv-00377-BLW (D. Idaho) — proposed stipulated order: https://www.ftc.gov/system/files/ftc_gov/pdf/ftc_v._kochava_-_proposed_stipulated_order.pdf ; press release https://www.ftc.gov/news-events/news/press-releases/2026/05/ftc-ban-kochava-subsidiary-selling-sensitive-location-data-settle-charges-they-sold-location-data
- COPPA Rule amendments, 90 FR (2025-04-22): https://www.federalregister.gov/documents/2025/04/22/2025-05904/childrens-online-privacy-protection-rule ; FTC COPPA FAQ https://www.ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions
- California Civil Code §1798.140, §1798.121 (CPRA) — https://leginfo.legislature.ca.gov/faces/codes_displaySection.xhtml?lawCode=CIV&sectionNum=1798.140

> 注：本会话网络受限，PIPL、儿童规定、未成年人条例的 URL 依已知官方地址给出，未能在本会话打开复核；**提交前请逐条核对**。FTC 与 Federal Register 链接来自检索结果。
> Note: PIPL / CAC / State Council URLs are from known official addresses and were not opened in this session — **verify before use**. FTC and Federal Register links came from search results.
