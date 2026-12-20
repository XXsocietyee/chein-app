import CheinDesign

struct LegalSection: Sendable {
    let heading: CheinCopy
    let body: CheinCopy
}

struct LegalDocument: Sendable {
    let title: CheinCopy
    let intro: CheinCopy
    let version: String
    let updated: String
    let sections: [LegalSection]
    /// Live documents print their own version line.
    var liveMeta: CheinCopy? = nil

    var meta: CheinCopy {
        if let liveMeta { return liveMeta }
        if version == "v2.2" {
            return CheinCopy(zh: "版本 v2.2 · 生效日期：2026-08-12", en: "Version v2.2 · Effective date: 2026-08-12")
        }
        return CheinCopy(zh: "版本 v2.1 · 生效日期：2026-08-12", en: "Version v2.1 · Effective date: 2026-08-12")
    }
}

enum LegalLibrary {
    static let service = LegalDocument(
        title: CheinCopy(zh: "用户服务协议", en: "Terms of Service"),
        intro: CheinCopy(zh: "欢迎使用城瘾。本协议由西安吾令文化传媒有限公司（以下简称“我们”）与城瘾用户共同订立。请在注册、登录或使用服务前仔细阅读并充分理解本协议。", en: "Welcome to Chein. This agreement is entered into between Xi'an Wuling Culture & Media Co., Ltd. (\"we\") and Chein users. Please read and fully understand it before registering, logging in, or using the service."),
        version: "v2.2",
        updated: "2026-08-12",
        sections: [
            LegalSection(heading: CheinCopy(zh: "一、协议主体与生效", en: "1. Parties and effective date"), body: CheinCopy(zh: "城瘾由西安吾令文化传媒有限公司运营，注册地址为陕西省西安市高新区锦业路1号绿地领海B座6层604室A043号。本协议自2026年8月12日起生效。本协议在你明确选择同意后对你生效。", en: "Chein is operated by Xi'an Wuling Culture Media Co., Ltd., registered at Unit A043, Room 604, 6/F, Building B, Greenland Linghai, No. 1 Jinye Road, High-tech Zone, Xi'an, Shaanxi. This agreement takes effect on August 12, 2026, and applies to you once you explicitly agree.")),
            LegalSection(heading: CheinCopy(zh: "二、账号注册与安全", en: "2. Account registration and security"), body: CheinCopy(zh: "你应使用真实、合法、有效的信息注册账号，并妥善保管登录凭证。不得出借、转让账号，不得利用账号实施违法、侵权、欺诈或扰乱平台秩序的行为。因你未妥善保管账号造成的损失，由你依法承担相应责任；因平台原因造成的损失，平台依法承担责任。", en: "You should register with real, lawful and valid information and keep your login credentials safe. You may not lend or transfer your account, or use it for illegal, infringing or fraudulent acts or to disrupt the platform. Losses caused by your failure to safeguard your account are borne by you as required by law; losses caused by the platform are borne by the platform as required by law.")),
            LegalSection(heading: CheinCopy(zh: "三、服务内容", en: "3. Service content"), body: CheinCopy(zh: "城瘾提供城市探索、城市定向、主题与活动、地点打卡、俱乐部、商家合作、社区内容、订单及页面实际展示的其他功能。具体服务内容、开放范围、费用和规则以相应页面为准。我们可以因业务调整、维护或安全需要依法变更服务，并通过合理方式通知。", en: "Chein offers city exploration, City Orienteering, themes and events, place check-ins, clubs, merchant partnerships, community content, orders, and other features shown on its pages. Service content, availability, fees, and rules follow the relevant pages. We may change the service as the law permits for business adjustments, maintenance, or security, and will notify you by reasonable means.")),
            LegalSection(heading: CheinCopy(zh: "四、用户行为与内容管理", en: "4. User conduct and content management"), body: CheinCopy(zh: "你对上传、发布和使用的文字、图片等内容负责，并应确保拥有相应权利。不得发布违法违规、侵权、虚假、欺诈、危害人身安全或扰乱平台秩序的内容。我们可以依法对违规内容采取限制展示、删除、限制账号功能或终止服务等措施；你可以通过平台投诉渠道提出申诉。", en: "You are responsible for the text, images, and other content you upload, publish, and use, and you must hold the rights to it. Do not publish anything illegal, infringing, false, fraudulent, unsafe, or disruptive. We may limit visibility, remove content, restrict the account, or end service as the law allows. You can appeal through the complaint channel.")),
            LegalSection(heading: CheinCopy(zh: "五、人工智能辅助功能", en: "5. AI-assisted features"), body: CheinCopy(zh: "部分创作或漫游功能可能提供人工智能辅助。人工智能生成内容可能不准确、不完整或不适合直接使用，你应在发布或据此行动前自行审查。不得利用相关功能生成或传播违法、侵权、危险或虚假内容。涉及个人信息的处理规则以《小程序用户隐私保护指引》为准。", en: "Some creation or Roam features may offer AI assistance. AI-generated content may be inaccurate, incomplete, or unsuitable to use as is, so review it before publishing or acting on it. Don't use these features to generate or spread illegal, infringing, dangerous, or false content. Personal information is handled under the Mini Program User Privacy Protection Guidelines.")),
            LegalSection(heading: CheinCopy(zh: "六、交易、支付与退款", en: "6. Transactions, payments and refunds"), body: CheinCopy(zh: "涉及付费服务时，商品或服务内容、价格、履约方式、退款条件及预计到账时间以订单页和具体业务规则为准。你应在支付前核对订单信息。平台不会通过本协议排除或限制消费者依法享有的权利；退款、提现或结算中的款项应先处理完毕再申请注销。", en: "For paid services, the goods or service details, price, fulfillment method, refund conditions, and estimated refund timing are as stated on the order page and the applicable business rules. You should review the order details before paying. This agreement does not exclude or limit any rights consumers have by law. Refunds, withdrawals, or settlements in progress must be resolved before you request account deletion.")),
            LegalSection(heading: CheinCopy(zh: "七、个人信息与位置权限", en: "7. Personal information and location permissions"), body: CheinCopy(zh: "我们依照《小程序用户隐私保护指引》处理个人信息。位置权限仅在你主动使用地图、附近地点、到点打卡或轨迹相关功能时申请；不使用相关功能时不会在后台持续采集。你可以拒绝或在系统设置中撤回授权，但依赖位置的功能可能无法使用。", en: "We handle personal information in accordance with the Mini Program User Privacy Guidelines. Location permission is requested only when you actively use the map, nearby places, on-site check-in, or trail features; we don't collect it continuously in the background when you aren't using them. You can decline or revoke permission in system settings, but location-based features may not work.")),
            LegalSection(heading: CheinCopy(zh: "八、知识产权", en: "8. Intellectual property"), body: CheinCopy(zh: "城瘾软件、界面、商标及平台内容的相关权利归我们或合法权利人所有。为提供、维护、展示和推广你所使用的服务，你授予我们对你发布内容的非独占、可撤回（法律另有规定或为履行已发生交易所必需的除外）、必要范围内的使用许可；该许可不改变你对内容依法享有的权利。", en: "Rights in the Chein software, interface, trademarks, and platform content belong to us or the lawful rights holders. To provide, maintain, display, and promote the service you use, you grant us a non-exclusive licence to your published content, limited to what is necessary, which you may withdraw except where the law says otherwise or where it is required to finish a transaction that has already happened. This licence does not change the rights you already have in that content.")),
            LegalSection(heading: CheinCopy(zh: "九、线下活动与责任边界", en: "9. Offline events and scope of responsibility"), body: CheinCopy(zh: "城市探索和线下活动可能受天气、道路、场地、第三方服务等因素影响。你应结合自身健康状况、现场提示和交通规则审慎参与。因不可抗力或第三方原因影响服务时，我们将依法协助处理，但本条不免除平台因故意、重大过失或法律规定不得免除的责任。", en: "City exploration and offline events may be affected by weather, roads, venues, and third-party services. Take part carefully based on your own health, on-site notices, and traffic rules. If force majeure or third parties affect the service, we will assist as the law requires, but this clause does not exempt the platform from liability for intent, gross negligence, or anything the law does not allow to be waived.")),
            LegalSection(heading: CheinCopy(zh: "十、未成年人规则", en: "10. Rules for minors"), body: CheinCopy(zh: "城瘾暂不面向未成年人提供注册和使用服务。未满十八周岁的用户请勿注册、登录或使用城瘾；如我们发现账号使用者为未成年人，将依法停止提供服务并处理相关信息。", en: "Chein doesn't currently offer registration or use to minors. Users under 18 should not register, sign in, or use Chein. If we find an account is used by a minor, we will stop service as required by law and handle the related information.")),
            LegalSection(heading: CheinCopy(zh: "十一、账号注销", en: "11. Account deletion"), body: CheinCopy(zh: "你可以按照页面提示申请注销。申请前需处理账户余额、在途提现、进行中订单或退款、未核销报名以及商家或俱乐部身份。提交申请后进入七日冷静期，冷静期内可以撤销；冷静期届满且再次校验无阻断事项后，系统执行注销与匿名化。具体后果见《账号注销须知》。", en: "You can apply for deletion by following the on-page prompts. Before applying, clear your account balance, pending withdrawals, orders or refunds in progress, unredeemed sign-ups, and any merchant or club role. After you submit, a 7-day cooling-off period begins, during which you can withdraw. When it ends and a further check finds nothing blocking, the system performs deletion and anonymization. For the full consequences, see the Account Deletion Notice.")),
            LegalSection(heading: CheinCopy(zh: "十二、法律适用与争议解决", en: "12. Governing law and dispute resolution"), body: CheinCopy(zh: "本协议适用中华人民共和国法律。发生争议时，双方应优先协商解决；协商不成的，任何一方可以依法向有管辖权的人民法院提起诉讼。", en: "This agreement is governed by the laws of the People's Republic of China. In case of dispute, both parties shall first try to settle it through consultation. If consultation fails, either party may file a lawsuit with a court of competent jurisdiction in accordance with the law.")),
            LegalSection(heading: CheinCopy(zh: "十三、联系我们", en: "13. Contact us"), body: CheinCopy(zh: "运营主体：西安吾令文化传媒有限公司；注册地址：陕西省西安市高新区锦业路1号绿地领海B座6层604室A043号；客服电话：15229020419。", en: "Operator: Xi'an Wuling Culture Media Co., Ltd.; registered address: Unit A043, Room 604, Floor 6, Tower B, Greenland Ocean Heights, 1 Jinye Road, High-tech Zone, Xi'an, Shaanxi; support phone: 15229020419.")),
        ])
    static let deregister = LegalDocument(
        title: CheinCopy(zh: "账号注销须知", en: "Account deletion notice"),
        intro: CheinCopy(zh: "账号注销属于不可逆操作。请在申请前确认已理解注销条件、七日冷静期和注销后果。", en: "Account deletion is irreversible. Before you apply, make sure you understand the conditions, the 7-day cooling-off period, and the consequences."),
        version: "v2.1",
        updated: "2026-08-12",
        sections: [
            LegalSection(heading: CheinCopy(zh: "一、注销条件", en: "1. Conditions for deletion"), body: CheinCopy(zh: "出现以下任一情形时暂不能注销，请先处理后再申请：\n1. 账户存在未处理余额；\n2. 存在处理中的微信零钱提现或待审核的银行卡提现；\n3. 存在进行中的订单、退款或未核销的有效报名；\n4. 持有商家或俱乐部身份，需先解除身份并处理相关业务；\n5. 法律法规规定的其他暂不能注销情形。", en: "You can't delete the account yet if any of these apply. Resolve them, then apply:\n1. The account still has an unsettled balance.\n2. A WeChat balance withdrawal is in progress, or a bank-card withdrawal is waiting for review.\n3. An order, a refund, or an unredeemed sign-up is still open.\n4. You still hold a merchant or club role. Release it and finish the related business first.\n5. Any other case where the law says deletion has to wait.")),
            LegalSection(heading: CheinCopy(zh: "二、申请与七日冷静期", en: "2. Request and 7-day cooling-off period"), body: CheinCopy(zh: "你可以在「设置 - 账号注销」完成前置校验、阅读确认和短信验证后提交申请。申请提交后进入七日冷静期，冷静期内账号功能受限，你可以撤销注销申请。冷静期届满时系统会再次校验资金、订单、报名和身份状态；如出现新的阻断事项，将停止注销并恢复账号，避免未处理权益或资金损失。冷静期届满且校验通过后，我们将在 15 个工作日内完成注销，并删除或匿名化你的个人信息。", en: "In Settings, under Delete account, finish the checks, read the notice, and confirm with an SMS code, then submit. A 7-day cooling-off period starts. Account features are limited, and you can withdraw the request. When the period ends, we check funds, orders, sign-ups, and roles again. If something new blocks deletion, we stop and restore the account so unsettled rights or funds are not lost. Once the period ends and the checks pass, we complete the deletion within 15 working days and delete or anonymize your personal information.")),
            LegalSection(heading: CheinCopy(zh: "三、注销后果", en: "3. Consequences of deletion"), body: CheinCopy(zh: "注销执行完成后，原账号无法恢复，登录凭证失效，昵称、手机号、头像等可识别个人信息将被删除或匿名化；同一微信账号再次使用城瘾时将按新用户处理，原账号资料、内容、权益和历史关系不保证恢复。", en: "Once deletion completes, the original account can't be recovered and login credentials become invalid. Identifiable info such as nickname, phone number, and avatar will be deleted or anonymized. If the same WeChat account uses Chein again, it will be treated as a new user. Original account data, content, benefits, and history aren't guaranteed to be restored.")),
            LegalSection(heading: CheinCopy(zh: "四、依法保留的数据", en: "4. Data retained as required by law"), body: CheinCopy(zh: "对于法律法规要求留存，或为处理交易、退款、对账、安全审计和争议所必需的记录，我们将在法定或必要期限内隔离保存，并限制其用途和访问权限；保存期限届满后依法删除或匿名化。", en: "For records that laws and regulations require us to retain, or that are necessary to process transactions, refunds, reconciliation, security audits and disputes, we will store them in isolation for the legally required or necessary period, restrict their use and access, and delete or anonymize them as required by law once that period ends.")),
            LegalSection(heading: CheinCopy(zh: "五、撤销与申诉", en: "5. Revocation and appeals"), body: CheinCopy(zh: "七日冷静期内可从注销页面撤销申请。若注销校验、资金处理或个人信息处理存在疑问，请联系西安吾令文化传媒有限公司，客服电话：15229020419。", en: "During the 7-day cooling-off period you can withdraw your request from the deletion page. If you have questions about deletion checks, funds handling or personal information handling, contact Xi'an Wuling Culture & Media Co., Ltd., customer service: 15229020419.")),
        ])
}

extension LegalDocument {
    /// A live document is single-language source text; both languages show it as it is.
    init(live doc: L15SettingsLegalDocument) {
        self.init(
            title: CheinCopy(zh: doc.title, en: doc.title),
            intro: CheinCopy(zh: doc.intro, en: doc.intro),
            version: doc.version,
            updated: doc.effectiveDate,
            sections: doc.sections.map { LegalSection(heading: CheinCopy(zh: $0.heading, en: $0.heading), body: CheinCopy(zh: $0.body, en: $0.body)) },
            liveMeta: CheinCopy(zh: "版本 \(doc.version) · 生效日期：\(doc.effectiveDate)", en: "Version \(doc.version) · Effective date: \(doc.effectiveDate)")
        )
    }
}
