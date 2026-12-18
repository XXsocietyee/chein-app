# 生成式 AI 备案/登记与标识草案 / AIGC Filing, Registration & Labelling Draft (K08)

> 状态：**草案，供产品负责人与律师审阅**。标注「需律师确认」的内容为初步判断，不构成法律意见。
> Status: **DRAFT for the owner and counsel.** Items marked 需律师确认 are preliminary, not legal advice.
> 日期 / Date: 2026-12-18 · 代码依据 / Code basis: `XXsocietyee/chengyin` @ `ce4fdadd`（只读）; `S/` = `chengyinhub-system/src/main/java/com/chengyinhub/business/`

---

## 中文

### 1. 我们实际在用的 AI（后端代码事实）

| 能力 | 供应商 / 模型 | 调用场景（bizType） | 代码依据 |
|---|---|---|---|
| 文本生成（LLM） | **DeepSeek** `https://api.deepseek.com`，`deepseek-chat` | merchant_plan、theme_draft、node_generate、chapter_overview、safety_precheck、merchant_task_suggest、merchant_insight、template_fill、club_design、**npc_chat、merchant_npc_chat、npc_shop_chat**（面向玩家的对话） | `S/service/ai/AiSceneRouter.java:26-48`；`application.yml:330-334`；`S/service/ai/OpenAiCompatibleLlmClient.java:19-23,157-160` |
| 图像理解 | DeepSeek `deepseek-flash`（视觉） | 拍照核验、物品命名 | `application.yml:341-347` |
| 语音克隆 / 合成 / 识别 | **阿里云 DashScope**（CosyVoice `cosyvoice-v2`，ASR） | 商户 NPC 声音复刻与播报 | `chengyinhub-common/.../config/AiVoiceConfig.java:50-56,91-104` |
| 图像分割 | 阿里云 viapi | 默认关闭 | `application.yml:352-356` |
| MiniMax | `api.minimaxi.com/v1` | **已关闭** | `application.yml` providers.minimax.enabled=false |

- **区域开关：未发现**——仅有全局 enabled 开关。即中国用户与海外用户走同一 AI 能力。
- 现有显式标识：AI 快速起草的主题（`publish_mode=ai_simple`）对玩家与作者显示「AI 生成」（`S/service/support/AigcLabel.java`；`PlayNodeQueryApplication.java:839-841`）；NPC 回复带 `ai` 标志（`NpcChatResp.java:19`），iOS 端是否在对话界面显示需核对。
- 隐式标识（文件元数据）：**未发现**。语音合成音频的标识：**未发现**。
- 同意：`photo_model_processing`、`voice_clone_processing` 单独同意已存在（`ApiComplianceController.java:35-51`；iOS `Core/SeparateConsentSpecs.swift`）。

### 2. 备案 vs 登记 —— 我们属于哪一类

| | **备案**（大模型/生成式 AI 服务备案） | **登记**（应用/功能登记） |
|---|---|---|
| 对象 | 自研或基于开源模型训练/部署、**自身提供模型能力**的服务 | **通过 API 等方式直接调用已备案模型能力**的生成式 AI 应用或功能 |
| 受理 | 属地网信办初审 → 国家网信办 | **属地（省级）网信办** |
| 公开 | 国家网信办定期公告「已备案」名单 | 同一公告中公布「已登记」数量；地方网信办公布名单 |
| 上线后 | 显著位置或产品详情页**公示所用模型名称及备案号/上线编号** | 同左 |

- 截至 2026-10-31：累计 1,245 款服务完成备案，955 款应用或功能完成登记（国家网信办 2026-11-20 公告）。
- 2026-11-09 起，国家网信办「互联网新技术新应用信息服务备案系统」（beian.cac.gov.cn）统一受理。
- **初步判断：** 城隐直接调用 DeepSeek 与阿里云 DashScope API，不自研模型 → 属于**登记**路径（**需律师确认**）。前提是所调用的具体模型已备案：DeepSeek（杭州深度求索）与阿里云通义/CosyVoice 相关服务需在国家网信办公告名单中**逐一核对备案号**（本会话未能打开公告附件）。
- 但：**语音克隆**属于《互联网信息服务深度合成管理规定》中的深度合成服务（第二十三条定义含语音克隆），可能另需**深度合成服务提供者算法备案**（第十九条，《互联网信息服务算法推荐管理规定》第二十四条备案）——**需律师确认**是否能依托阿里云的算法备案，或需自行备案为「深度合成服务技术支持者/提供者」。
- **NPC 自由对话（npc_chat）** 面向公众、可产生任意文本，且具有一定「舆论属性」风险，可能触发安全评估（见 `APPLE-CN-COMPLIANCE.md` §3）——**需律师确认**。

### 3. 登记所需材料（据地方网信办公开要求整理，以属地实际为准）

1. 登记申请表（应用名称、主体、功能描述、调用模型名称及其备案号、上线方式）。
2. **模型提供方授权书 / 服务协议**：证明我方经授权通过 API 调用该已备案模型（DeepSeek 开放平台协议、阿里云百炼/DashScope 服务协议；如对方可出具盖章授权函更佳）。Apple App Compliance 的 AIGC 声明也要求此文件。
3. 安全自评估报告：语料不涉及（未训练）；重点写**输入输出过滤**（关键词库、`safety_precheck`、微信内容安全接口）、**用户投诉举报**、**日志留存**（`ai_generation_log` 当前保留 180 天，`DataRetentionCleanupTask`）、**未成年人防沉迷**、**标识措施**。
4. 拦截关键词库与测试题库（通常要求覆盖《生成式人工智能服务安全基本要求》TC260-003 的风险类别，**需律师确认**是否适用于登记）。
5. 用户协议与隐私政策中关于 AI 处理的条款。

### 4. 标识要求（《人工智能生成合成内容标识办法》+ GB 45438-2025，2025-09-01 施行）

| 内容类型 | 我们的场景 | 显式标识（用户可感知） | 隐式标识（元数据） |
|---|---|---|---|
| 文本 | NPC 对话、AI 起草的主题故事、商户运营建议 | 在**对话界面**显著位置持续提示「内容由 AI 生成」；AI 起草主题在正文首/尾显示「AI 生成」（已有 `AigcLabel`，需扩展至 NPC 对话与商户建议） | 文本导出文件需写入元数据（若提供下载） |
| 音频 | CosyVoice 语音克隆播报 | 音频开头/结尾加入语音提示「本段语音由 AI 合成」或标准提示音；播放界面显示文字提示 | 音频文件元数据写入：AIGC 标识、服务提供者名称/编码、内容编号（GB 45438 附录 E 格式） |
| 图像 | 当前不生成图像（视觉仅用于识别） | 不适用 | 不适用 |

其他义务：
- 用户协议须说明标识方法、样式，并提示用户不得删除、篡改标识（办法第九条）。
- 用户申请无显式标识的内容时，可提供，但须在用户协议中明确责任并保留日志 ≥ 6 个月（办法第九条）。
- 分发到第三方（小程序、App Store）时，平台会核验元数据（办法第七条）。

**App 必须展示的内容（建议位置：设置 › 关于 › 生成式 AI 服务说明，以及每个 AI 功能入口）：**
> 本应用部分功能使用生成式人工智能：
> - 文本对话与创作辅助：深度求索 DeepSeek（模型名称：____；备案号：____）
> - 语音合成：阿里云通义 CosyVoice（模型名称：____；备案号：____）
> - 本应用登记编号/上线编号：____
> AI 生成的内容会标注「AI 生成」，仅供参考，请核实后使用。

### 5. 与 Apple 中国区 v1 的关系

`APPLE-CN-COMPLIANCE.md` 建议中国区 v1 回答「不提供 AI」。**按现状代码，这一回答不成立**：AI 无区域开关，且 iOS 包含 AI NPC、照片模型处理、语音克隆入口。两条路：
- **A（推荐短期）**：新增服务端 `ai.region.cn.enabled=false` + 客户端 storefront 判断，中国大陆完全隐藏上述入口；本文件的登记工作在 v1.1 完成。
- **B**：2027-01-31 前完成登记与标识（时间极紧，登记审核周期不可控）。

---

## English

### 1. What AI we actually use

DeepSeek (`deepseek-chat`, vision `deepseek-flash`) via OpenAI-compatible API for creator tools and **player-facing NPC chat**; Alibaba DashScope CosyVoice for **voice cloning**/TTS and ASR; MiniMax disabled; viapi off. **No region switch.** Explicit "AI 生成" label exists for AI-drafted topics; NPC replies carry an `ai` flag; **no implicit (metadata) labels and no audio labels found.** Separate consents for photo-model and voice-clone processing exist.

### 2. Filing (备案) vs registration (登记)

Filing is for services providing their own model capability (national CAC). Apps that **call an already-filed model via API** are **registered** with the provincial CAC. As of 2026-10-31: 1,245 filed services, 955 registered apps/features (CAC notice 2026-11-20); unified system at beian.cac.gov.cn since 2026-11-09. Once live, the app must display the model name and filing/registration number prominently. **Preliminary view: Chein → registration**, provided the exact DeepSeek and DashScope models are on the CAC filed list (verify numbers). Voice cloning is "deep synthesis" — a separate algorithm filing may be needed — **需律师确认**. Open-ended NPC chat may trigger a security assessment — **需律师确认**.

### 3. Registration pack

Application form; **provider authorisation letter / service agreement** (DeepSeek, Alibaba Cloud — also required by Apple's AIGC declaration); security self-assessment (I/O filtering, complaints, log retention — `ai_generation_log` 180 days, minors, labelling); keyword and test sets (TC260-003 categories — **需律师确认**); user agreement/privacy terms on AI.

### 4. Labelling (CAC Labelling Measures + GB 45438-2025, effective 2025-09-01)

Text (NPC chat, AI-drafted stories, merchant suggestions): persistent explicit notice in the chat UI and at start/end of AI text. Audio (cloned voice): spoken or tonal cue at start/end plus on-screen notice; implicit metadata (AIGC flag, provider name/code, content ID per GB 45438 Annex E). User agreement must describe labels and prohibit removing them; unlabeled output on request only with logs kept ≥ 6 months. Draft "Generative AI services" disclosure text above.

### 5. Apple CN v1

"No AI" is **not true today**. Option A (recommended): add a CN region kill switch server- and client-side and do registration in v1.1. Option B: register and label before 2027-01-31 (tight, uncontrolled review time).

---

## Sources / 资料来源

- 《生成式人工智能服务管理暂行办法》（2023-08-15 施行）— 国家网信办 https://www.cac.gov.cn/2023-07/13/c_1690898327029107.htm
- 《互联网信息服务深度合成管理规定》（2023-01-10 施行）— https://www.cac.gov.cn/2022-12/11/c_1672221949354811.htm
- 《互联网信息服务算法推荐管理规定》— https://www.cac.gov.cn/2022-01/04/c_1642894606364259.htm
- 《人工智能生成合成内容标识办法》通知（2025-03-14）— https://www.cac.gov.cn/2025-03/14/c_1743654684782215.htm
- GB 45438-2025《网络安全技术 人工智能生成合成内容标识方法》— 国家标准全文公开系统 https://openstd.samr.gov.cn/ （检索「45438」）；中英对照参考 https://www.sidley.com/en/-/media/resource-pages/ai-monitor/20250314-china-standard-gb-454382025-labeling-method-for-content-generated-by-ai.pdf
- 国家网信办《关于发布生成式人工智能服务已备案信息的公告（2026年9月至10月）》— https://www.cac.gov.cn/2026-11/20/c_1796918603542950.htm
- 国家网信办《关于互联网新技术新应用信息服务备案系统上线的通告》— https://www.cac.gov.cn/2026-11/09/c_1795978604463007.htm ；系统 https://beian.cac.gov.cn/
- 关于登记机制的早期说明（2024-04-02 公告）— https://www.cac.gov.cn/2024-04/02/c_1713729983803145.htm
- Apple — China mainland compliance information (AIGC declaration, authorisation letter): https://developer.apple.com/help/app-store-connect/manage-compliance-information/view-china-mainland-compliance-information/

> 注：2023 暂行办法、深度合成、算法推荐规定的 URL 依已知官方地址给出，本会话未能打开复核；**提交前请逐条核对**。
> Note: the 2023 Interim Measures, Deep Synthesis and Algorithm Recommendation URLs were not opened in this session — **verify before use**.
