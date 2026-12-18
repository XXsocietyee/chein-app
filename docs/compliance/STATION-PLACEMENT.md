# 站点放置规则草案 / Station Placement Rules Draft (K06)

> 状态：**草案，供产品负责人与律师审阅**。标注「需律师确认」的内容为初步判断，不构成法律意见。
> Status: **DRAFT for the owner and counsel.** Items marked 需律师确认 are preliminary, not legal advice.
> 日期 / Date: 2026-12-18

---

## 中文

### 1. 参照：Pokémon GO 滋扰集体诉讼和解（美国加州北区联邦法院，2019）

案件：*In re Pokémon GO Nuisance Litigation*, No. 3:16-cv-04300-JD (N.D. Cal.)，Donato 法官。2019 年 2 月提出和解，2019 年 9 月获最终批准。原告为财产所有人/承租人，主张玩家被引导至其住宅附近造成侵入（trespass）与滋扰（nuisance）。Niantic 同意的禁令性条款（据公开报道，**原文以法院卷宗和解协议为准**）：

| 和解条款 | 我们的对应规则 |
|---|---|
| 独栋住宅（single-family residence）所有人可要求移除其房产 **40 米内**的 PokéStop/道馆，无论是否已受实际影响 | §2.1 距独栋住宅 ≥ 40 m；住户申请即移除 |
| 对滋扰/侵入投诉，**15 天内**作出商业上合理的处理并回复，**≥ 95%** 的投诉达成该标准，持续 3 年 | §4 投诉 15 天内处理率 ≥ 95% |
| 公园管理方可要求在**公园开放时间外**关闭相关点位（部分报道表述为在官网公示公园开放时间） | §2.2 公园站点仅在开放时间内有效 |
| 对玩家显示提示（尊重他人财产、不进入私人土地） | §5 进入前提示 |
| 外部审计人员对履约情况审计，期限 3 年 | §6 年度自查 |

> 美国法下，App 是否需为玩家的侵入行为承担责任，该和解**并未作出判决**——仅作为行业风险控制基线参考。**需律师确认**。

### 2. 放置硬性规则（创作者发布前由系统与人工双重校验）

1. **距离**：站点中心距**独栋/联排住宅、居民小区出入口** ≥ **40 m**；距**学校、幼儿园**出入口 ≥ 100 m（建议）；距医院急诊入口、殡仪馆、宗教场所、军事管理区、政府机关 ≥ 100 m 或禁止（见 `LOCATION-PRIVACY.md` 敏感地点清单）。
2. **公园/景区**：站点必须绑定开放时间；开放时间外站点不可打卡、不在地图展示；夜间（日落后）默认关闭户外非照明区域站点。
3. **私人土地**：禁止在私人土地、封闭小区内部、商户店内（除非商户本人以商户身份创建并授权）放置站点；不得要求玩家进入收费区域方可完成（除非明示且为可选）。
4. **交通安全**：禁止放置在机动车道、高架、隧道、铁路沿线、水域边缘无护栏处、施工区域；站点必须可从人行道安全到达。
5. **聚集风险**：单个站点预计同时在场 > 30 人（如官方活动、限时任务）时，发布页强制显示**人数警示**并要求选择开阔场地；≥ 1,000 人适用 `OFFLINE-EVENTS.md` 许可规则。
6. **坐标精度**：站点坐标为公开地点坐标，不得指向具体住宅门牌。

### 3. 创作者审核清单（发布时勾选，平台抽检）

- [ ] 站点位于公共可达区域（街道、公园、广场、公共建筑外部），非私人土地
- [ ] 距最近住宅 ≥ 40 m（地图测距截图）
- [ ] 不在学校、医院、宗教场所、政府/军事设施、殡葬场所附近（见敏感地点清单）
- [ ] 公园/景区站点已填写开放时间
- [ ] 无需横穿机动车道、进入水域边缘或施工区
- [ ] 夜间是否可安全到达（照明、人流）已评估
- [ ] 预计同时在场人数已填写；> 30 人已选择开阔场地
- [ ] 商户内站点已取得商户书面同意（上传凭证）
- [ ] 题目/任务不要求拍摄他人面部、车牌、住宅内部
- [ ] 已阅读并同意《站点放置规则》

### 4. 投诉渠道与处理时限

- 渠道：App 内每个站点详情页「举报此站点」（无需登录亦可通过网页表单提交，便于非用户的住户投诉）；客服邮箱；官网「站点移除申请」页。
- 类别：私人财产/住宅、噪音与聚集、安全隐患、敏感场所、其他。
- **时限**：收到后 **48 小时内**首次响应；住宅 40 m 内或安全隐患类**立即下线**待核实；其余 **15 天内**处理完毕并告知结果；**季度统计 ≥ 95%** 在 15 天内结案（对应 Niantic 和解标准）。
- 住户移除申请：提供地址（不公开）即可，无需证明实际受影响；同一地址 40 m 内今后禁止新建站点（地址做哈希存储，见隐私文档）。
- 记录：投诉、处置、时长留存 ≥ 3 年，供审计。
- 中国法依据：《网络安全法》第四十九条（建立网络信息安全投诉、举报制度，及时受理并处理）；《个人信息保护法》相关（住户地址为个人信息）——**需律师确认**。

### 5. 玩家侧提示

- 首次进入地图及每次前往站点前：「请勿进入私人土地；遵守公园开放时间；注意交通安全；不要在住宅附近逗留喧哗。」
- 站点详情显示开放时间与「此处人多时请错峰」提示。

### 6. 年度自查

运营每年抽检 ≥ 5% 存量站点，复核距离与开放时间；输出投诉统计（数量、类别、15 日结案率）。

### 7. 建议投保险种（向保险经纪询价）

| 险种 | 说明 |
|---|---|
| 公众责任险 / CGL | 玩家前往站点造成第三方人身/财产损害；第三方起诉平台的抗辩费用 |
| 网络/媒体责任险（Media & Tech E&O） | 因站点内容、地图信息引起的侵权、滋扰主张（美国 Pokémon GO 类诉讼即属此类） |
| 产品责任/科技职业责任险（Tech E&O） | App 引导错误导致损害 |
| 活动参与者意外险 | 官方活动参与者自身受伤 |
| 董事及高管责任险（D&O） | 集体诉讼中针对管理层的索赔（视融资阶段） |

---

## English

### 1. Reference: Pokémon GO nuisance settlement (N.D. Cal. 2019)

*In re Pokémon GO Nuisance Litigation*, No. 3:16-cv-04300-JD (N.D. Cal.), Judge Donato; settlement proposed Feb 2019, finally approved Sept 2019. Reported injunctive terms (**verify against the filed settlement agreement**): single-family homeowners may request removal of a PokéStop/Gym within **40 m** of their property without showing harm; Niantic to use commercially reasonable efforts to resolve nuisance/trespass complaints within **15 days**, meeting that standard for **≥ 95%** of complaints, for 3 years; parks may ask that locations be inaccessible **outside park hours** (some reports describe publishing park hours instead); in-game respect-property warnings; independent auditor for 3 years. The settlement did not decide whether an app is liable for players' trespass — **需律师确认**.

### 2. Hard placement rules

≥ 40 m from single-family homes and residential compound entrances; ≥ 100 m from schools/kindergartens, hospital ER entrances, places of worship, funeral homes, government/military sites (or prohibited — see the sensitive-place list in `LOCATION-PRIVACY.md`); park stations bound to park hours and hidden/unclaimable outside them; no private land or gated-compound interiors (merchant premises only with merchant authorisation); no roadways, rail, unguarded water edges or construction; group-size warning when > 30 people may be present simultaneously; ≥ 1,000 → permit rules in `OFFLINE-EVENTS.md`.

### 3. Creator review checklist

Same as the Chinese checklist: public access; ≥ 40 m from homes (map-measure screenshot); not near sensitive places; park hours entered; no road/water/construction hazards; night safety assessed; expected crowd entered and open space chosen if > 30; merchant consent uploaded; no tasks requiring photos of faces, plates or home interiors; rules accepted.

### 4. Complaint channel and SLA

"Report this station" on every station page plus a no-login web form for residents who are not users; email; first response ≤ 48 h; homes-within-40 m and safety complaints → **take down immediately pending review**; all others resolved and answered within **15 days**; **≥ 95%** closed within 15 days per quarter; homeowner removals need only an address (stored hashed), no proof of harm; 40 m exclusion persists for future stations; logs kept ≥ 3 years. CN basis: Cybersecurity Law art. 49 (complaint/report system) — **需律师确认**.

### 5–7. Player warnings, annual self-audit (sample ≥ 5% of stations), insurance

Insurance to quote: CGL; Media/Tech E&O (nuisance/trespass claims of the Pokémon GO type); participant accident for official events; D&O depending on stage.

---

## Code facts / 代码事实

Code basis: `XXsocietyee/chengyin` @ `ce4fdadd` (read-only). `S/` = `chengyinhub-system/src/main/java/com/chengyinhub/business/`.

| 事实 / Fact | 依据 / Code |
|---|---|
| 站点字段 `cms_topic_node`：名称、地址、lng/lat（varchar）、图片、`checkin_code`、`business_time`（**自由文本**）、`node_audit_status` | `sql/base_schema_20260818.sql:1578-1600` |
| 审核：仅商户归属节点需主办方审核；主办方自建节点**免审** | base_schema:1590 |
| 主题级审核 `check_status` + 图文安全自动拦截转人工复核 | `S/.../TopicContentSafetyHold.java` |
| **无距离/间距校验、无住宅/敏感地点排除**（未发现）；`OrientGeoService` 仅做坐标系转换 | `S/service/impl/OrientGeoServiceImpl.java:46-120` |
| **无结构化开放时间**（仅 `business_time` 文本），无法按公园时段自动关闭 | — |
| 举报：主题、模板、评论、IM、队伍、外部游戏、评价均有举报入口 + 客服工单 | `chengyinhub-admin/.../ApiSupportController.java:27` |
| 举报首响 SLA：紧急（危险、未成年人安全、自伤）15 分钟，普通 24 小时；⚠️ 迁移注明「未在生产库执行」 | `S/service/support/CommunityReportPolicy.java:29-44`；`chengyinhub-admin/sql/migration_community_trust_20260828.sql:2` |
| **无「站点」专属举报类别（住宅/滋扰）与 15 天结案统计**（未发现） | — |

**需开发 / To build:** 发布时 40 m 住宅与敏感地点校验；结构化开放时间；站点举报类别 + 免登录网页表单 + 15 天/95% 统计；确认社区信任迁移已上生产。

---

## Sources / 资料来源

- *In re Pokémon GO Nuisance Litigation*, No. 3:16-cv-04300-JD (N.D. Cal.) — settlement agreement (court filing, copy hosted by Courthouse News): https://www.courthousenews.com/wp-content/uploads/2019/08/PokemonGo-SETTLEMENT.pdf ; docket via PACER / CourtListener: https://www.courtlistener.com/?q=%22Pokemon+Go+Nuisance+Litigation%22
- Secondary summaries used to cross-check the 40 m / 15-day / 95% terms (not primary): Harvard JSEL https://journals.law.harvard.edu/jsel/2019/04/pokemon-go-class-action-settles-as-augmented-reality-legal-questions-remain/ ; AppleInsider https://appleinsider.com/articles/19/02/15/niantic-agrees-to-change-pokemon-go-locations-in-trespassing-lawsuit-settlement ; NYU JIPEL https://jipel.law.nyu.edu/pokemon-gos-virtual-trespass-suit-reaches-settlement-agreement/
- 《中华人民共和国网络安全法》第四十九条 — 中国人大网/国家法律法规数据库 https://flk.npc.gov.cn/

> 注：本会话无法访问 courthousenews.com 抓取和解协议 PDF，40 m / 15 天 / 95% / 公园时段等条款来自二手报道交叉核对，**律师需对照和解协议原文确认**。
> Note: the settlement PDF could not be fetched from this session; terms were cross-checked from secondary reports — **counsel must confirm against the filed agreement**.
