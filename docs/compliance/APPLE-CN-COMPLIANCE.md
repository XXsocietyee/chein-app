# Apple 中国大陆上架合规步骤 / Apple China Mainland Compliance Steps (K01)

> 状态：**草案，供产品负责人与律师审阅**。标注「需律师确认」的内容为初步判断，不构成法律意见。
> Status: **DRAFT for the owner and counsel.** Items marked 需律师确认 are preliminary readings, not legal advice.
> 日期 / Date: 2026-12-18 · 截止 / Deadline: **2027-01-31**

---

## 中文

### 0. 背景与截止日期

- Apple 于 2026-11-16 在 App Store Connect 新增 **App Compliance（App 合规）** 页面，ICP 备案号、游戏版号、医疗器械声明从「App 信息」迁入该页，并新增针对中国大陆的 **AIGC 声明** 与 **安全评估（Security Assessment）声明**。
- Apple 原文：**截至 2027 年 1 月 31 日，所有已在中国大陆上架的 App 必须完成并通过合规声明核验，否则不再在中国大陆 App Store 提供**。新 App 须在 Apple 核验 AIGC 与安全评估声明后才能在中国大陆上架；其他地区可先行发布。
- 声明状态：Pending Verification（待核验）→ Verification Failed（核验失败）/ Active（生效）。
- 据开发者论坛反馈，新表单目前未开放 API，需在网页端填写（非官方，供参考）。

### 1. ICP / App 备案号

**规则来源：** 工业和信息化部《关于开展移动互联网应用程序备案工作的通知》（工信部信管〔2023〕105 号）；《互联网信息服务管理办法》（国务院令第 292 号）；《反电信网络诈骗法》。

步骤：
1. 确认 App 主办者主体（境内企业/个体工商户）。**个人开发者账号能否完成 App 备案与安全评估——需律师确认**；建议以公司主体的开发者账号上架中国区。
2. 通过**网络接入服务提供者**（云服务商，如阿里云/腾讯云的 App 备案入口）或分发平台，在「国家互联网基础资源管理系统」提交 App 备案：主办者信息、App 名称、Bundle ID、公钥/签名 MD5（iOS 填 Bundle ID 与证书公钥）、服务内容、前置审批（如有）。
3. 省级通信管理局审核（通常 ≤ 20 个工作日），获得 **App 备案号**（形如「沪ICP备XXXXXXXX号-NA」）。
4. 在 App Store Connect → App Compliance → 填写 ICP 备案号；App 内「关于/设置」页底部展示备案号并可链接至 https://beian.miit.gov.cn/ 。
5. 如 App 内容涉及经营性服务（付费会员、交易撮合），评估是否需要 **ICP 经营许可证（增值电信业务经营许可证）**——**需律师确认**。

### 2. AIGC 声明 —— 建议回答「中国区 v1 不提供生成式 AI 功能」

Apple 帮助页：若 App 提供 AI 聊天机器人、图像/视频生成、语音或人脸变换等服务，须声明并提供已获批的大模型备案或算法备案信息；若使用第三方模型，还须提供授权或使用协议。

**建议答案：** 「否 —— 中国大陆版本 v1 不提供生成式人工智能服务」。**但该答案只有在代码实际满足以下条件时才真实：**

> ⚠️ **核查发现的冲突（需负责人决定）**：iOS 客户端代码中存在调用第三方模型的功能：
> - `Core/SeparateConsentSpecs.swift`：单独同意项 `photo_model_processing`（物品照片送第三方模型处理）与 `voice_clone_processing`（商户语音克隆）。
> - `Core/StoreCharacterContracts.swift`：商户「AI NPC」人设（persona/knowledge/greeting）与语音录入接口 `api/merchant/npc/voice/enroll`。
> - 后端 `chengyin` 中的 LLM 调用见文末「代码事实」。
>
> 若上述功能在中国区构建中可被用户触达，回答「否」将构成**虚假声明**。v1 选项：(a) 以**服务端区域开关 + 客户端 storefront 判断**对中国大陆用户彻底关闭这些入口，并保留关闭证据（配置截图、提交审核用的说明）；或 (b) 如实回答「是」，并按 `AIGC-FILING.md` 完成登记与标识后再提交。**推荐 (a)**，因 1 月 31 日前完成登记时间不足。

需要上传的证据（若选择 (a)）：
- 无需上传备案材料；在 App Review 备注中说明「中国大陆 storefront 不提供 AI NPC、AI 照片识别、语音克隆」，附区域开关说明。
- 内部留存：中国区构建的功能开关配置导出、测试录屏（中国大陆 Apple ID 下入口不可见）。

### 3. 安全评估（Security Assessment）声明

**规则来源：**《具有舆论属性或社会动员能力的互联网信息服务安全评估规定》（国家网信办、公安部，2018-11-30 施行）。

Apple 帮助页所举需安全评估的情形包括：**AI 生成内容的分发**、**端到端加密即时通讯**等具有舆论属性或社会动员能力的服务。

**我们是否触发——需律师确认。** 可能触发的功能：
- 广场/动态（用户发帖、评论）、群聊/队伍聊天、俱乐部活动报名与召集（「社会动员能力」）。
- 规定第三条所列：开办论坛、博客、微博客、聊天室、通讯群组、公众账号、短视频、网络直播、信息分享、小程序等信息服务或附设相应功能；开办提供公众舆论表达渠道或具有发动社会公众从事特定活动能力的其他互联网信息服务。→ 我们的广场与群聊**很可能落入**此范围（**需律师确认**）。

步骤：
1. 自评：按规定第五条完成安全评估自评（用户实名、日志留存 ≥ 6 个月、违法信息处置、用户投诉举报、配合监管等）。
2. 登录**全国互联网安全管理服务平台**（https://www.beian.gov.cn/ ，公安部网安局「安全评估」模块），以主办者账号提交安全评估报告。
3. 平台审核通过后：截图显示 **App 名称、提供者名称、状态「通过」**；下载评估报告并**加盖公司公章**。
4. App Store Connect → App Compliance → Security Assessment → 上传截图 + 盖章报告 PDF。

需上传的证据：
| 证据 | 来源 | 备注 |
|---|---|---|
| 平台审核通过截图 | 全国互联网安全管理服务平台 | 需显示 App 名、主体名、通过状态 |
| 安全评估报告（盖公章） | 自评报告 | PDF，公司公章 |
| ICP / App 备案号 | 工信部备案系统 | 填入 App Compliance |
| （如适用）大模型/算法备案号或登记编号 + 模型提供方授权书 | 见 `AIGC-FILING.md` | 仅当 AIGC 答「是」 |

### 4. 时间表（倒推自 2027-01-31）

| 日期 | 事项 |
|---|---|
| 2026-12-22 | 负责人决定 AIGC 答案（建议「否」+ 区域关闭）；律师确认是否需安全评估 |
| 2026-12-31 | ICP/App 备案号到手（若尚未办理——**此项最耗时，立即启动**） |
| 2027-01-10 | 区域开关上线并验证；安全评估报告提交平台 |
| 2027-01-20 | 平台通过；App Compliance 页全部填写并提交 |
| 2027-01-31 | Apple 核验完成（Active） |

**若来不及：** 可在 Pricing and Availability 中暂时取消中国大陆供应，待材料齐全后恢复（避免被动下架）。

---

## English

### 0. Background and deadline

On 2026-11-16 Apple added an **App Compliance** page in App Store Connect. ICP, game-licence and medical-device declarations moved there, and new China-mainland **AIGC** and **Security Assessment** declarations were added. Apple: **"By January 31, 2027, all existing apps in China mainland must have completed and verified compliance declarations to remain available on the App Store."** New apps go live in China only after verification; other storefronts are not blocked.

### 1. ICP / app filing number

Source: MIIT notice 工信部信管〔2023〕105号 on app filing; State Council Decree 292. File through the hosting/access provider via the National Internet Basic Resources Management System; provincial communications administration issues the filing number; enter it under App Compliance and show it in the app's About screen linked to beian.miit.gov.cn. Whether an individual developer account can file and pass the Security Assessment, and whether an ICP commercial licence is needed — **需律师确认**.

### 2. AIGC declaration — proposed answer "no generative AI in the CN v1 build"

Apple requires declaring AI chatbots, image/video generation, voice/face alteration, with LLM/algorithm filing info and, for third-party models, an authorisation letter.

> ⚠️ **Conflict found:** the iOS code contains third-party-model features — `photo_model_processing` and `voice_clone_processing` consents (`Core/SeparateConsentSpecs.swift`) and the merchant "AI NPC" persona + voice enrol endpoints (`Core/StoreCharacterContracts.swift`); backend LLM calls are listed under Code facts. Answering "no" is only truthful if these are **unreachable for China-mainland users** (server region flag + client storefront check, with evidence retained). Otherwise answer "yes" and complete `AIGC-FILING.md` first. **Recommendation: region-disable for v1.**

### 3. Security Assessment

Source: *Provisions on Security Assessment for Internet Information Services with Public-Opinion Attributes or Social-Mobilisation Capacity* (CAC & MPS, in force 2018-11-30). Our feed/posts, group chat and club call-ups likely fall within Art. 3 — **需律师确认**. Steps: self-assessment per Art. 5 → submit on the National Internet Security Management Service Platform (beian.gov.cn) → screenshot of "passed" showing app and provider name + sealed report → upload in App Compliance.

### 4. Timeline

Decide the AIGC answer by 2026-12-22; ICP number by 2026-12-31 (start now — longest lead time); region flag + assessment submission by 2027-01-10; App Compliance complete by 2027-01-20; verified by 2027-01-31. Fallback: temporarily remove China mainland in Pricing and Availability rather than be delisted.

---

## Code facts / 代码事实

Code basis: `XXsocietyee/chengyin` @ `ce4fdadd` (read-only). `S/` = `chengyinhub-system/src/main/java/com/chengyinhub/business/`.

| 事实 / Fact | 依据 / Code |
|---|---|
| LLM：DeepSeek `deepseek-chat` / `deepseek-flash`（视觉），覆盖创作工具与**玩家 NPC 对话** | `S/service/ai/AiSceneRouter.java:26-48`；`chengyinhub-admin/src/main/resources/application.yml:330-347` |
| 语音克隆/合成：阿里云 DashScope CosyVoice | `chengyinhub-common/.../config/AiVoiceConfig.java:50-56,91-104` |
| **无按地区关闭 AI 的开关**（未发现） | — |
| 腾讯位置服务、微信支付、阿里云短信/OSS 为第三方处理者（隐私清单需列明） | `application.yml:245-296` |
| 举报与内容安全：多入口举报 + 微信内容安全接口 | `ApiSupportController.java:27`；`application.yml:265-266` |
| 日志：`ai_generation_log` 保留 180 天；安全评估通常要求网络日志 ≥ 6 个月（**需律师确认**是否满足） | `S/task/DataRetentionCleanupTask.java:35-60` |

---

## Sources / 资料来源

- Apple — View China mainland compliance information: https://developer.apple.com/help/app-store-connect/manage-compliance-information/view-china-mainland-compliance-information/
- Apple — App Store Connect release notes (2026-11-16 App Compliance page): https://developer.apple.com/help/app-store-connect/release-notes/
- Apple — App and compliance information reference: https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information/
- 工信部《关于开展移动互联网应用程序备案工作的通知》— 中国政府网 https://www.gov.cn/zhengce/zhengceku/202308/content_6897341.htm
- 工信部 ICP/IP地址/域名信息备案管理系统 — https://beian.miit.gov.cn/
- 《具有舆论属性或社会动员能力的互联网信息服务安全评估规定》— 国家网信办 https://www.cac.gov.cn/2018-11/15/c_1123716072.htm
- 全国互联网安全管理服务平台 — https://www.beian.gov.cn/

> 注：本会话网络受限，未能逐页抓取政府网站原文；CAC 2018 安全评估规定 URL 依已知地址给出，**提交前请打开复核**。
> Note: government pages could not be fetched from this session; verify every URL before relying on it.
