# 线下活动合规草案 / Offline Events Compliance Draft (K07)

> 状态：**草案，供产品负责人与律师审阅**。凡标注「需律师确认」的内容均为初步判断，不构成法律意见。
> Status: **DRAFT for the owner and counsel.** Anything marked 需律师确认 (counsel to confirm) is a preliminary reading, not legal advice.
> 日期 / Date: 2026-12-18 · 分支 / Branch: `docs/compliance-1218`

---

## 中文

### 1. 适用范围

本文件覆盖由城隐（Chein）官方、俱乐部或创作者在 App 内发起、需要参与者到达真实地点的活动（官方活动 `OfficialEvent`、俱乐部活动 `ClubEventOccurrence`、组队玩法 `PlayTeam`、城市定向 Orient）。代码事实见 §8。

### 2. 1,000 人以上：大型群众性活动安全许可

**规则来源：**《大型群众性活动安全管理条例》（国务院令第 505 号，2007-10-01 施行）。

| 条款 | 内容（摘要） |
|---|---|
| 第二条 | 法人或其他组织面向社会公众举办、**每场次预计参加人数 1,000 人以上**的体育比赛、文艺演出、展览展销、游园、灯会、庙会、花会、焰火晚会、人才招聘会、现场开奖彩票销售等活动，属于大型群众性活动。 |
| 第十一条 | 公安机关对大型群众性活动实行安全许可制度。 |
| 第十二条 | 预计 1,000–5,000 人：活动所在地**县级**公安机关许可；5,000 人以上：设区的市级公安机关或直辖市公安机关许可；跨省：国务院公安部门许可。 |
| 第十三条 | 承办者应在活动举办日的 **20 日前**提出申请，提交：承办者合法成立证明及安全责任人身份证明；活动方案及说明（两个或以上承办者共同承办的，还应提交联合承办协议）；**大型群众性活动安全工作方案**；活动场所管理者同意提供场所的证明。 |
| 第五条、第七条 | 承办者对其承办活动的安全负责，承办者的主要负责人为安全责任人；承办者应制定安全工作方案并落实安全措施。 |

**产品规则（建议）：**

1. 任何单场活动预计参加人数（报名上限 + 预计现场围观）≥ 1,000 时，后台禁止「发布」，除非上传：公安机关安全许可决定书（或受理回执）、承办者主体证明、场地方同意书。
2. 报名上限 < 1,000 但地点为开放公共空间、可能自然聚集的活动，同样要求填写「预计现场人数」并由运营复核。
3. 申请截止：活动开始前 **≥ 25 天**锁定方案（给 20 日法定期限预留 5 天缓冲）。
4. 城隐作为平台是否构成「承办者」，取决于是否为官方活动及合同安排——**需律师确认**。俱乐部/商户发起的活动，原则上由发起方作为承办者自行申请，平台在协议中明确（**需律师确认**）。
5. 各地另有地方性法规（如《北京市大型群众性活动安全管理条例》），门槛和时限可能更严——**需律师按城市确认**。

### 3. 安全工作方案模板（第七条所列要素为骨架）

```
活动名称 / 日期时间 / 地点（含路线图与站点坐标）
承办者 / 安全责任人（姓名、电话）/ 现场总指挥
1. 预计人数与票证/报名核验方式；人数实时上报与超员熔断（达到 X% 停止入场）
2. 场地与路线：容量测算、出入口与疏散通道、避开施工/水域/机动车道、夜间照明
3. 安全工作人员：数量、岗位、识别标志（领队每 ≤ 20 人 1 名，见 §6）
4. 治安缓冲区/集合点：位置、面积
5. 消防：灭火器材、消防通道
6. 医疗：急救点、AED、最近医院、120 联动
7. 应急预案：踩踏、走失（儿童）、中暑/失温、恶劣天气、突发治安事件；信息发布口径
8. 通讯：对讲频道、App 内 SOS、紧急联系人
9. 保险：投保险种与保单号（见 §7）
10. 天气：取消/延期判定规则与发布时间（见 §4）
11. 签字：承办者、场地方、安全责任人
```

### 4. 天气取消规则（建议）

- 依据：中国气象局气象灾害预警信号（蓝/黄/橙/红）。活动开始前 **24 小时**和 **3 小时**两次检查活动所在区县预警。
- **橙色或红色**预警（暴雨、台风、高温、雷电、大风、暴雪、冰雹等）：强制取消或延期；**黄色**：由安全责任人评估，户外长距离路线默认取消；高温黄色以上取消午间时段。
- 活动进行中收到橙色以上预警：App 推送「立即终止」并引导至最近室内集合点。
- 因天气取消的，全额退款或免费改期（由参与者选择）。

### 5. 退款条款（建议文本要点）

- 参与者在活动开始前 **48 小时**以上取消：全额退款；48 小时内：可退款比例由发起方在发布时声明，平台展示；不得设置「概不退款」。
- 发起方/平台原因取消（含天气、许可未获批、人数不足）：**全额退款**，原路退回，7 个工作日内到账。
- 格式条款须以显著方式提示（《民法典》第四百九十六条），排除对方主要权利的条款无效（第四百九十七条）——**需律师确认**具体文案。
- 消费者权益保护相关：服务类预付费退款规则以当地规定为准——**需律师确认**。

### 6. 领队职责

1. 活动前：完成平台领队培训与实名认证；核对报名名单、紧急联系人；检查路线与天气。
2. 每名领队负责 **≤ 20 名**参与者（建议值，可按路线风险上调配比）。
3. 现场：集合点名；讲解安全须知与禁止行为（禁止进入私人土地、禁止横穿机动车道、遵守公园开放时间）；末尾收队人数核对。
4. 突发情况：立即启动 App 内 SOS / 拨打 110、120；第一时间报告安全责任人；不得擅自发布事故信息。
5. 未成年人：未满 18 周岁须有监护人陪同或书面同意；未满 14 周岁须监护人全程陪同（建议，**需律师确认**）。
6. 活动后 24 小时内提交活动报告（人数、事件、投诉）。

### 7. 民法典要点（**需律师确认**）

- **第一千一百九十八条（安全保障义务）**：宾馆、商场、银行、车站、机场、体育场馆、娱乐场所等经营场所、公共场所的经营者、管理者或者**群众性活动的组织者**，未尽到安全保障义务造成他人损害的，应当承担侵权责任；因第三人行为造成他人损害的，由第三人承担侵权责任，组织者未尽到安全保障义务的承担相应的**补充责任**。→ 官方活动中城隐可能被认定为「组织者」；俱乐部活动中平台是否为组织者取决于参与程度。
- **第五百零六条（免责条款无效）**：合同中**造成对方人身损害的**，以及**因故意或者重大过失造成对方财产损失的**免责条款无效。→ 报名协议中的「人身伤害概不负责」条款无效，不可依赖；只能通过安全措施与保险控制风险。
- **第一千一百七十六条（自甘风险）**：自愿参加具有一定风险的**文体活动**，因其他参加者的行为受到损害的，受害人不得请求其他参加者承担侵权责任，但其他参加者有故意或重大过失的除外；**活动组织者的责任适用第一千一百九十八条至第一千二百零一条**。→ 自甘风险不免除组织者的安全保障义务。
- **第一千一百九十九条至第一千二百零一条**：无民事行为能力人/限制民事行为能力人在教育机构受损的责任规则——如与学校合作开展活动需另行评估。

### 8. 代码现状（chengyin 后端，只读核对）

见文末「Code facts / 代码事实」一节（中英共用）。

---

## English

### 1. Scope

Covers in-person activities launched in the app by Chein official staff, clubs or creators that require participants to go to real places (official events, club event occurrences, play teams, city orienteering). Code facts are in the shared section at the end.

### 2. China: 1,000+ participants — large-scale mass activity permit

**Source:** *Regulations on the Safety Management of Large-scale Mass Activities* (State Council Decree No. 505, in force 2007-10-01).

- **Art. 2:** activities held by a legal person or organisation for the public with **≥ 1,000 expected participants per session** (sports, performances, exhibitions, fairs, lantern shows, etc.) are large-scale mass activities.
- **Art. 11–12:** a public-security safety permit is required: county-level police for 1,000–5,000; city-level (districted city / municipality) police for ≥ 5,000; Ministry of Public Security for cross-province.
- **Art. 13:** apply **at least 20 days before** the event with: organiser registration and safety-officer ID; activity plan; **safety work plan**; venue manager's consent.
- **Art. 5 / 7:** the organiser is responsible for safety; its principal is the safety officer; it must make and implement a safety plan.

**Proposed product rules:** block publishing any session with expected attendance ≥ 1,000 until the permit (or acceptance receipt), organiser proof and venue consent are uploaded; require an "expected on-site crowd" field for open-space events; lock the plan ≥ 25 days ahead (20 statutory + 5 buffer). Whether Chein is the "organiser" (承办者) for official vs club events — **需律师确认**. Local regulations (e.g. Beijing) may be stricter — **需律师确认 per city**.

### 3. Safety plan template

See the Chinese template above (headcount and crowd cut-off, route and capacity, staff ratio, buffer zones, fire, medical/AED/nearest hospital, emergency procedures for crush, lost child, heat/cold, severe weather, security incidents; comms and in-app SOS; insurance policy numbers; weather rule; sign-offs).

### 4. Weather cancellation

Check China Meteorological Administration warning signals for the event's district at T-24h and T-3h. **Orange/red** warnings → mandatory cancel/postpone; **yellow** → safety officer decides, long outdoor routes cancelled by default. Warnings during the event → push "stop now" with nearest indoor meeting point. Weather cancellations → full refund or free transfer, at the participant's choice. (US: use NWS watches/warnings with the same tiers.)

### 5. Refund terms

Full refund if the participant cancels > 48 h before start; inside 48 h the organiser's declared percentage applies (no "no refunds ever"); full refund within 7 business days if cancelled by organiser/platform (weather, permit refused, under-subscription). Standard-term disclosure under Civil Code arts 496–497 — **需律师确认**. US: follow card-network and state consumer rules; FTC Act §5 (unfair/deceptive practices) applies to refund representations — **需律师确认**.

### 6. Leader duties

Platform training + real-name verification; ≤ 20 participants per leader (recommendation); roll-call at start and end; brief the no-trespass / park-hours / road-crossing rules; trigger SOS / 110 / 120 (US 911) on incidents and report to the safety officer; minors: under 18 need guardian consent, under 14 (US: under 13) need a guardian present (recommendation, **需律师确认**); file a report within 24 h.

### 7. Civil Code notes (**需律师确认**)

- **Art. 1198** — organisers of mass activities owe a duty of safety; where a third party causes harm, an organiser in breach bears **supplementary liability**.
- **Art. 506** — exemption clauses excluding liability for **personal injury**, or property loss caused by **intent or gross negligence**, are void. Sign-up waivers cannot be relied on for injury.
- **Art. 1176** — assumption of risk in recreational/sports activities protects co-participants, but **organiser liability still follows arts 1198–1201**.

### 8. United States equivalents (**需律师确认**)

- No federal equivalent of Decree 505. Permits are **municipal/county**: special-event permits for street closures, parks and amplified sound, with lead times typically 30–90 days and often a certificate of insurance naming the city as additional insured (e.g. NYC Street Activity Permit Office, SF Entertainment Commission / Rec & Park). Check each city.
- Waivers: enforceability is state law; e.g. **Cal. Civ. Code § 1668** voids contracts exempting anyone from liability for their own fraud, wilful injury or violation of law; gross negligence generally cannot be waived (*City of Santa Barbara v. Superior Court*, 41 Cal.4th 747 (2007)).
- Accessibility: events open to the public must consider ADA Title III obligations for routes and venues.
- Minors: parental consent for under-18 participation; COPPA for under-13 data (see LOCATION-PRIVACY.md).

### 9. Insurance to quote

| 险种 / Cover | 用途 / Purpose |
|---|---|
| 公众责任险 / Commercial General Liability (CGL) | 第三方人身/财产损害 · third-party bodily injury & property damage at events |
| 活动参与者团体意外险 / Participant accident (group PA) | 参与者自身受伤医疗 · participants' own injuries, regardless of fault |
| 活动取消险 / Event cancellation | 天气、许可等导致取消的成本 · costs of weather/permit cancellations |
| 雇主责任险 / Employer's liability (US: workers' comp) | 员工及领队 · staff and paid leaders |
| 网络与隐私责任险 / Cyber & privacy liability | 位置数据泄露 · location-data breach |

---

## Code facts / 代码事实

Code basis: `XXsocietyee/chengyin` @ `ce4fdadd` (read-only). `S/` = `chengyinhub-system/src/main/java/com/chengyinhub/business/`.

| 事实 / Fact | 依据 / Code |
|---|---|
| 人数上限字段：`oms_ticket.min_people/max_people/team_size/signup_deadline`、集合点 lat/lng、`refund_rule`、`need_audit`；`cms_registration_merchant.limit_num`；`club_leader.max_event_size`；队伍默认上限 4 人 | `sql/base_schema_20260818.sql:3700-3713, 1179, 717`；`S/service/impl/PlayTeamServiceImpl.java:111-124` |
| **无 1,000 人许可门槛校验**（未发现） / no permit gate for ≥ 1,000 found | — |
| 场次票退款：开始前 > 24 h 退 100%，24 h 内退 50%，开始后不退；缺锚点时间转人工 | `S/util/RefundPolicy.java:29-42` |
| ⚠️ 同文件第 16 行注释仍写「24 小时内不退」，与代码矛盾，用户文案须以代码与 `SESSION_REFUND_RULE_TEXT` 为准 / stale Javadoc contradicts code | `S/util/RefundPolicy.java:16` |
| 主办方/天气取消：已付订单全额退；部分核销转人工 | `S/service/impl/TeamGroupServiceImpl.java:768-777` |
| 天气：仅人工 `weather_block` 开关，无自动预警接入 / manual flag only | `orient_safety_rule`, `chengyinhub-admin/sql/migration_orient_geo_ar_team_20261022.sql:96-109` |
| 保险：`insurance_required` 只接受 0（不可强制投保）；报名无保险字段 | `S/service/impl/OrientSafetyServiceImpl.java:70-72` |
| 领队：`club_leader`（资质、导游证、等级）、`club_lead_state`、`club_lead_checkin`（仅 member_id + arrived_at） | `sql/base_schema_20260818.sql:681-740` |
| 未成年人：开关默认关闭；开启后定向赛对未成年人一律拦截 | `S/service/compliance/ComplianceFeatureSwitches.java:18-20`；`OrientSafetyServiceImpl.java:126-128` |

**与本草案的差距 / Gaps vs this draft:** §5 建议 48 h 档位而代码为 24 h——由负责人二选一（**保留代码 24 h/50% 亦可**，只需文案一致）；需新增 ≥ 1,000 人发布拦截、天气预警自动接入、保险可选字段。

---

## Sources / 资料来源

- 《大型群众性活动安全管理条例》国务院令第 505 号 — 中国政府网 https://www.gov.cn/zwgk/2007-09/21/content_757729.htm ；地方转载全文（含第十二、十三条）例：广州市 https://www.gz.gov.cn/attachment/7/7407/7407788/7954319.pdf
- 《中华人民共和国民法典》— 国家法律法规数据库（全国人大常委会办公厅） https://flk.npc.gov.cn/ （检索「民法典」）
- 中国气象局 气象灾害预警信号 — https://www.cma.gov.cn/
- California Civil Code § 1668 — https://leginfo.legislature.ca.gov/faces/codes_displaySection.xhtml?lawCode=CIV&sectionNum=1668
- FTC Act § 5 — https://www.ftc.gov/legal-library/browse/statutes/federal-trade-commission-act
- ADA Title III regulations — https://www.ada.gov/law-and-regs/regulations/title-iii-regulations/

> 注：本次云端会话网络受限，部分政府网站无法直接抓取，上述 URL 由检索结果获得或依据已知官方地址给出，**提交律师前请逐条打开复核**。
> Note: the cloud session could not fetch several government sites directly; URLs come from search results or known official addresses — **open and verify each before relying on them**.
