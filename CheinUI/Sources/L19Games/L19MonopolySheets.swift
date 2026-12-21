import CheinDesign
import SwiftUI

// 城市大富翁 pop-ups (monopoly.js placeCard / overlays / listView), as system sheets over the board: the map never
// shrinks, it only dims; Close leading; opaque graphite (CITY-MONOPOLY-PLAN §2.2). The dice roll and the deed reveal
// are the two full-screen black moments.

struct L19MonoSheet: View {
    let state: String
    @Binding var board: L19MonoBoard
    @Binding var roll: L19MonoRoll?
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var note = ""
    @State private var offer = 1
    @State private var claimLeft = 60
    @State private var remind = true

    private var shop: L19MonoShop { state == "offer-in" ? board.shop("s5") : board.shop(board.selected) }
    private var isList: Bool { L19MonopolyPage.listStates.contains(state) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    content
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(title.text(lang))
            .navigationBarTitleDisplayMode(isList ? .large : .inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L19Copy.close.text(lang)) { model.show("normal") }
                        .tint(CheinColor.textPrimary)
                }
            }
        }
        .presentationDetents(isList ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(L19ModeColor.graphite)
        .presentationCornerRadius(36)
        .preferredColorScheme(.dark)
    }

    private var title: CheinCopy {
        switch state {
        case "wall": return CheinCopy(zh: "留言墙 · \(shop.name)", en: "Wall · \(shop.name)")
        case "buyout": return CheinCopy(zh: "向 \(shop.owner ?? "") 发收购报价", en: "Offer to buy from \(shop.owner ?? "")")
        case "offer-in": return CheinCopy(zh: "收购报价", en: "Buyout offer")
        case "chance": return CheinCopy(zh: "机会卡", en: "Chance card")
        case "claim": return CheinCopy(zh: "占下 \(shop.name)", en: "Claim \(shop.name)")
        case "challenge": return CheinCopy(zh: "挑战 \(shop.name)", en: "Challenge \(shop.name)")
        case "my-shops": return CheinCopy(zh: "我的地盘", en: "My shops")
        case "rent": return CheinCopy(zh: "收租", en: "Rent")
        case "weekly": return CheinCopy(zh: "城市局", en: "City round")
        case "season": return CheinCopy(zh: "第 1 赛季", en: "Season 1")
        case "season-end": return CheinCopy(zh: "赛季结算", en: "Season results")
        case "list": return CheinCopy(zh: "地图上的店", en: "Shops on the map")
        case "settings": return CheinCopy(zh: "设置", en: "Settings")
        default: return CheinCopy(zh: "", en: "")
        }
    }

    @ViewBuilder private var content: some View {
        switch state {
        case "place", "place-mine", "place-rival": placeCard
        case "wall": wall
        case "buyout": buyout
        case "buyout-sent": result(system: "paperplane.fill", title: CheinCopy(zh: "报价已发出", en: "Offer sent"), detail: CheinCopy(zh: "\(shop.owner ?? "") 有 24 小时决定。✦\(shop.price * 2) 已冻结，拒绝或过期会退回。", en: "\(shop.owner ?? "") has 24 hours to decide. ✦\(shop.price * 2) is held and returned if declined or expired."), action: CheinCopy(zh: "回到地图", en: "Back to the map"))
        case "pay": pay
        case "offer-in": offerIn
        case "chance": chance
        case "claim": claim
        case "challenge": challenge
        case "my-shops": myShops
        case "rent": rentList
        case "weekly": weekly
        case "season": season
        case "season-end": seasonEnd
        case "list": shopList
        case "settings": settings
        default: EmptyView()
        }
    }

    // MARK: place card

    private var placeCard: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L19Photo(name: shop.image)
                .frame(height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(alignment: .top) {
                    HStack(spacing: 0) {
                        ForEach(0..<16, id: \.self) { i in Rectangle().fill(i.isMultiple(of: 2) ? L19ModeColor.awning : Color.white) }
                    }
                    .frame(height: 14)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(shop.name).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                Text("\(shop.type) · \(shop.distance) · 营业中").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            }
            ownerRow
            actions
            VStack(spacing: 0) {
                row(CheinCopy(zh: "距离", en: "Distance"), "\(shop.distance) · 步行 \(shop.walkMinutes) 分钟")
                row(shop.owner == nil ? CheinCopy(zh: "占店价", en: "Claim price") : CheinCopy(zh: "到访租金", en: "Visit rent"), "✦\(shop.owner == nil ? shop.price : shop.rentValue)")
                row(CheinCopy(zh: "今日到访", en: "Visits today"), "\(3 + shop.level * 2) 人")
                if shop.mine {
                    row(CheinCopy(zh: "风化", en: "Weathering"), shop.weathered ? "已风化 · 15 天无人到访会被收回" : "\(7 - shop.days) 天后风化")
                }
            }
            .modifier(L19ModeSurface(radius: 20))
            if shop.meters <= 40 {
                CheinButton(primaryTitle, haptic: .success) { checkIn() }
            } else {
                CheinButton(CheinCopy(zh: "走过去 · 40 m 内才能打卡", en: "Walk there · check in within 40 m").text(lang), kind: .secondary) { model.show("nav") }
            }
        }
    }

    private var primaryTitle: String {
        if shop.mine { return CheinCopy(zh: "打开我的店", en: "Open my shop").text(lang) }
        if shop.rival { return CheinCopy(zh: "拍照打卡 · 付租金 ✦\(shop.rentValue)", en: "Photo check-in · pay ✦\(shop.rentValue) rent").text(lang) }
        return CheinCopy(zh: "拍照打卡 · 占下这家店", en: "Photo check-in · claim this shop").text(lang)
    }

    private var ownerRow: some View {
        HStack(spacing: 12) {
            Group {
                if shop.mine {
                    L19Photo(name: "avatar.jpg")
                } else if let avatar = shop.ownerAvatar {
                    L19Photo(name: avatar)
                } else if shop.owner != nil {
                    L19Photo(name: "member/memoji-1.webp")
                } else {
                    Image(systemName: "storefront").font(.chein(.title3)).foregroundStyle(CheinColor.textPrimary)
                }
            }
            .frame(width: 40, height: 40)
            .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(shop.owner == nil ? "还没有主人" : shop.mine ? "你的店" : "\(shop.owner ?? "") 的店")
                    .font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                Text(shop.owner == nil ? "到店拍照打卡并停留 60 秒，就归你" : "\(shop.levelName) · 租金 ✦\(shop.rentValue)\(shop.weathered ? " · 已风化，租金减半" : "")")
                    .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: 0)
            if shop.rival {
                Text(shop.days > 0 ? "\(shop.days) 天前有人到访" : "今天有人到访")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.white.opacity(0.12), in: Capsule())
            }
        }
        .padding(12)
        .modifier(L19ModeSurface(radius: 20))
    }

    private var actions: some View {
        HStack(spacing: 8) {
            action("arrow.triangle.turn.up.right.diamond.fill", CheinCopy(zh: "路线", en: "Route"), tint: L19ModeColor.navBlue) { model.show("nav") }
            if shop.rival {
                action("dice.fill", CheinCopy(zh: "挑战", en: "Challenge"), tint: L19ModeColor.gold) { model.show("challenge") }
                action("bag.fill", CheinCopy(zh: "收购报价", en: "Make an offer")) { model.show("buyout") }
            } else if shop.mine {
                action("plus", CheinCopy(zh: "加盖", en: "Build")) { build() }
                action("bubble.left.fill", CheinCopy(zh: "留言墙", en: "Wall")) { model.show("wall") }
            } else {
                action("bubble.left.fill", CheinCopy(zh: "留言墙", en: "Wall")) { model.show("wall") }
                action("square.and.arrow.up", CheinCopy(zh: "分享", en: "Share")) { model.report(CheinCopy(zh: "已复制分享链接", en: "Share link copied")) }
            }
        }
    }

    private func action(_ system: String, _ title: CheinCopy, tint: Color? = nil, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 4) {
                Image(systemName: system).font(.chein(.title3, weight: .semibold))
                Text(title.text(lang)).font(.chein(.footnote, weight: .semibold))
            }
            .foregroundStyle(tint == nil ? CheinColor.textPrimary : Color.white)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(tint ?? L19ModeColor.graphiteInner, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(L19Press())
    }

    private func row(_ key: CheinCopy, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key.text(lang)).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            Text(value).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func checkIn() {
        if shop.mine {
            mutate { $0.days = 0 }
            model.report(CheinCopy(zh: "到店 30 秒 · 风化已刷新", en: "30 s at the shop · weathering refreshed"))
        } else if shop.rival {
            board.balance -= shop.rentValue
            board.rep += 3
            model.pulse(.success)
            model.show("pay")
        } else {
            model.show("claim")
        }
    }

    private func build() {
        guard shop.level < 4 else {
            model.report(CheinCopy(zh: "已经是酒店了", en: "Already a hotel"))
            return
        }
        let cost = Int((Double(shop.price) * 0.5).rounded())
        board.balance -= cost
        mutate { $0.level += 1 }
        model.report(CheinCopy(zh: "已加盖：\(shop.levelName)", en: "Built: \(L19MonoShop.levelsEN[min(shop.level, 4)])"), haptic: .success)
    }

    private func mutate(_ change: (inout L19MonoShop) -> Void) {
        guard let i = board.shops.firstIndex(where: { $0.id == shop.id }) else { return }
        change(&board.shops[i])
    }

    // MARK: small cards

    private func result(system: String, title: CheinCopy, detail: CheinCopy, action: CheinCopy, then next: String = "normal") -> some View {
        VStack(spacing: 10) {
            Image(systemName: system)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.top, 8)
                .accessibilityHidden(true)
            Text(title.text(lang)).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(detail.text(lang)).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary).multilineTextAlignment(.center)
            CheinButton(action.text(lang)) { model.show(next) }
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
    }

    private var pay: some View {
        VStack(spacing: CheinSpace.cardGap) {
            result(
                system: "doc.text.fill",
                title: CheinCopy(zh: "打卡成功 · \(shop.name)", en: "Checked in · \(shop.name)"),
                detail: CheinCopy(zh: "你付了租金 ✦\(shop.rentValue)，这笔城币会被销毁，系统付给店主同样的数目。", en: "You paid ✦\(shop.rentValue) rent. The coins are destroyed; the system pays the owner the same amount."),
                action: CheinCopy(zh: "好的", en: "OK")
            )
            row(CheinCopy(zh: "声望", en: "Reputation"), "+3 · 现在 \(board.rep)")
                .modifier(L19ModeSurface(radius: 20))
        }
    }

    private var chance: some View {
        VStack(spacing: 10) {
            L19MonoStar(size: 64)
            Text("机会卡").font(.chein(.footnote, weight: .semibold)).tracking(2).foregroundStyle(CheinColor.textSecondary)
            Text("老街坊请你喝茶").font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text("获得 ✦15 · 今天还剩 1 张").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "收下", en: "Take it").text(lang), haptic: .success) {
                board.balance += 15
                model.report(CheinCopy(zh: "获得 ✦15", en: "+✦15"))
                model.show("normal")
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
    }

    private var wall: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text("声望 Lv1 解锁文字留言，Lv2 可以贴照片").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            VStack(spacing: 0) {
                ForEach(Array(board.wall.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(line.who).font(.chein(.subhead, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                            Text(line.text).font(.chein(.subhead)).foregroundStyle(CheinColor.textPrimary)
                        }
                        Spacer()
                        Text(line.when).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(CheinSpace.side)
                }
            }
            .modifier(L19ModeSurface(radius: 20))
            TextField(CheinCopy(zh: "写一句留言…", en: "Write a note…").text(lang), text: $note)
                .textFieldStyle(.plain)
                .font(.chein(.body))
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.fieldHeight)
                .background(L19ModeColor.graphiteInner, in: Capsule())
                .submitLabel(.send)
            CheinButton(CheinCopy(zh: "贴上墙", en: "Post").text(lang), enabled: !note.trimmingCharacters(in: .whitespaces).isEmpty) {
                board.wall.insert(L19MonoNote(who: "我", text: note, when: "刚刚"), at: 0)
                note = ""
                model.report(CheinCopy(zh: "已贴上留言墙", en: "Posted on the wall"))
            }
        }
    }

    /// Buyout = an offer the holder accepts within 24 h (owner economy); coins are held, returned if declined.
    private var buyout: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text("报价 24 小时内有效，对方接受后过户。被拒绝或过期，城币原路退回。").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            VStack(spacing: 0) {
                row(CheinCopy(zh: "当前租金", en: "Current rent"), "✦\(shop.rentValue) / 次")
                row(CheinCopy(zh: "建议报价", en: "Suggested offer"), "✦\(shop.price * 2)")
            }
            .modifier(L19ModeSurface(radius: 20))
            HStack(spacing: 8) {
                ForEach(Array([1.5, 2.0, 3.0].enumerated()), id: \.offset) { i, k in
                    let coins = Int((Double(shop.price) * k).rounded())
                    Button {
                        offer = i
                        model.pulse(.selection)
                    } label: {
                        Text("✦\(coins)")
                            .font(.chein(.body, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(offer == i ? Color.black : CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(offer == i ? Color.white : L19ModeColor.graphiteInner, in: Capsule())
                    }
                    .buttonStyle(L19Press())
                    .accessibilityAddTraits(offer == i ? .isSelected : [])
                }
            }
            Text("需要声望 Lv2 · 你现在 Lv\(board.repLevel)").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "发出报价", en: "Send offer").text(lang), enabled: board.repLevel >= 2, haptic: .success) { model.show("buyout-sent") }
        }
    }

    private var offerIn: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text("小周想收购 巷子面馆").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text("报价 ✦360 · 23 小时内有效").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            row(CheinCopy(zh: "你的租金收入", en: "Your rent income"), "✦\(shop.rentValue) / 次 · 本周 ✦182")
                .modifier(L19ModeSurface(radius: 20))
            HStack(spacing: 8) {
                CheinButton(CheinCopy(zh: "拒绝", en: "Decline").text(lang), kind: .secondary) {
                    model.report(CheinCopy(zh: "已拒绝报价", en: "Offer declined"))
                    model.show("my-shops")
                }
                CheinButton(CheinCopy(zh: "接受 · 过户", en: "Accept · transfer").text(lang), haptic: .success) {
                    if let i = board.shops.firstIndex(where: { $0.id == "s5" }) {
                        board.shops[i].owner = "小周"
                        board.shops[i].ownerAvatar = "member/memoji-3.webp"
                    }
                    board.balance += 360
                    model.report(CheinCopy(zh: "已过户 · 收到 ✦360", en: "Transferred · received ✦360"))
                    model.show("my-shops")
                }
            }
        }
    }

    /// 在门口停留 60 秒: the ring fills (4 s in previews, 15 s per tick as monopoly.js), then the claim unlocks.
    private var claim: some View {
        VStack(spacing: 12) {
            Text("拍照已上传 · 在门口停留 60 秒").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            ZStack {
                Circle().stroke(Color.white.opacity(0.12), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: CGFloat(60 - claimLeft) / 60)
                    .stroke(L19ModeColor.awning, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: claimLeft)
                Text(claimLeft > 0 ? "\(claimLeft)s" : "✓")
                    .font(.chein(.largeTitle, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(width: 148, height: 148)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(claimLeft > 0 ? "还要停留 \(claimLeft) 秒" : "停留完成"))
            Text("占店价 ✦\(shop.price) · 停留满 60 秒即可占下").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            CheinButton(claimLeft > 0 ? CheinCopy(zh: "等待停留…", en: "Waiting…").text(lang) : CheinCopy(zh: "占下这家店 · ✦\(shop.price)", en: "Claim this shop · ✦\(shop.price)").text(lang), enabled: claimLeft == 0, haptic: .success) {
                board.balance -= shop.price
                mutate {
                    $0.owner = "me"
                    $0.level = 0
                    $0.days = 0
                    $0.rent = 0
                }
                model.show("deed")
            }
        }
        .frame(maxWidth: .infinity)
        .task {
            claimLeft = 60
            while claimLeft > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                claimLeft = max(0, claimLeft - 15)
            }
            model.pulse(.success)
        }
    }

    /// Both d20s: your gold die + 声望 against the holder's white die + houses.
    private var challenge: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text("\(shop.owner ?? "") 的店 · \(shop.levelName)").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            HStack(spacing: 12) {
                L19D20(value: nil, gold: true, caption: CheinCopy(zh: "你 · 声望 +\(L19MonoRoll.bonus)", en: "You · +\(L19MonoRoll.bonus) rep"))
                Text("VS").font(.chein(.title3, weight: .heavy)).foregroundStyle(CheinColor.textSecondary)
                L19D20(value: nil, gold: false, caption: CheinCopy(zh: "\(shop.owner ?? "") · 房 +\(max(shop.level, 1))", en: "\(shop.owner ?? "") · +\(max(shop.level, 1)) houses"))
            }
            .frame(maxWidth: .infinity)
            Text("你掷金色 d20，店主掷白色 d20，加成后点数高的赢；掷出 20 直接赢，掷出 1 直接输。输了不扣店，只扣挑战费。")
                .font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            Text("店主有 45 秒到店应战，不来就按白色 d20 自动掷。").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "掷金色 d20 · ✦90", en: "Roll the gold d20 · ✦90").text(lang), haptic: .heavy) {
                board.balance -= 90
                roll = nil
                model.show("dice")
            }
        }
    }

    // MARK: lists

    private func listIntro(_ text: String) -> some View {
        Text(text).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
    }

    private func shopRow(_ s: L19MonoShop, detail: String, tag: String? = nil) -> some View {
        Button {
            board.selected = s.id
            model.show(s.chance ? "chance" : s.mine ? "place-mine" : s.rival ? "place-rival" : "place")
        } label: {
            HStack(spacing: 12) {
                Group {
                    if s.chance { L19MonoStar(size: 30) } else { L19Photo(name: s.image) }
                }
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(s.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        if let tag {
                            Text(tag).font(.chein(.caption, weight: .bold)).foregroundStyle(tag == "已风化" ? CheinColor.destructive : L19ModeColor.gold)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.white.opacity(0.1), in: Capsule())
                        }
                    }
                    Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            }
            .padding(12)
            .modifier(L19ModeSurface(radius: 20))
        }
        .buttonStyle(L19Press())
    }

    private var myShops: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            listIntro("7 天没人来会风化（租金减半），15 天会被收回。本人到店停留 30 秒就能刷新。")
            ForEach(board.mine) { s in
                shopRow(s, detail: "\(s.levelName) · 租金 ✦\(s.rentValue) · \(s.days) 天前有人到访", tag: s.weathered ? "已风化" : s.days >= 5 ? "快风化" : nil)
            }
            CheinButton(CheinCopy(zh: "有 1 个收购报价", en: "1 buyout offer").text(lang)) { model.show("offer-in") }
        }
    }

    /// No daily tolls: the visitor's rent is destroyed and the system pays the holder.
    private var rentList: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            listIntro("访客付的租金会被销毁，系统付给你同样的数目。")
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("✦70").font(.chein(.title1, weight: .heavy)).foregroundStyle(CheinColor.textPrimary)
                    Text("今天已入账 · 待领 ✦\(board.pendingRent)").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                }
                Spacer()
                Button {
                    let coins = board.pendingRent
                    for i in board.shops.indices where board.shops[i].mine { board.shops[i].rent = 0 }
                    board.balance += coins
                    model.report(CheinCopy(zh: "已全部领取", en: "All collected"), haptic: .success)
                } label: {
                    Text(CheinCopy(zh: "全部领取", en: "Collect all").text(lang))
                        .font(.chein(.subhead, weight: .bold)).foregroundStyle(Color.black)
                        .padding(.horizontal, 16).frame(minHeight: CheinHit.minimum)
                        .background(L19ModeColor.gold, in: Capsule())
                }
                .buttonStyle(L19Press())
                .disabled(board.pendingRent == 0)
            }
            .padding(CheinSpace.side)
            .modifier(L19ModeSurface(radius: 20))
            VStack(spacing: 0) {
                ForEach(Array(board.ledger.enumerated()), id: \.offset) { _, line in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(line.shop).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            Text("\(line.who) 来打卡 · \(line.when)").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                        }
                        Spacer()
                        Text("+\(line.coins)").font(.chein(.body, weight: .bold)).monospacedDigit().foregroundStyle(L19ModeColor.goldDeep)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight + 8)
                }
            }
            .modifier(L19ModeSurface(radius: 20))
        }
    }

    /// The weekly 城市局 is the only place with tolls.
    private var weekly: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            listIntro("每周一局 · 只有这里有过路费。周日 22:00 结算。")
            VStack(alignment: .leading, spacing: 4) {
                Text("本周：湖南路街区").font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text("经过对手的街区付过路费 ✦8；你的街区收过路费。").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .modifier(L19ModeSurface(radius: 20))
            VStack(alignment: .leading, spacing: 4) {
                Text("已收过路费 ✦96 · 已付 ✦24").font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text("还剩 2 天").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .modifier(L19ModeSurface(radius: 20))
            CheinButton(CheinCopy(zh: "回到地图", en: "Back to the map").text(lang)) { model.show("normal") }
        }
    }

    private func rankRow(_ index: Int, _ r: L19MonoRank, medal: Bool = false) -> some View {
        HStack(spacing: 12) {
            Text(medal ? ["🥇", "🥈", "🥉"][min(index, 2)] : "\(index + 1)")
                .font(.chein(.body, weight: .heavy)).monospacedDigit().foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: 24)
            L19Photo(name: r.avatar).frame(width: 36, height: 36).clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(r.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                if !medal { Text("\(r.shops) 家店").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary) }
            }
            Spacer()
            Text("✦\(r.coins.formatted())").font(.chein(.body, weight: .bold)).monospacedDigit().foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight + 8)
        .background(r.name == "我" ? Color.white.opacity(0.08) : Color.clear)
    }

    private var season: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            listIntro("还剩 16 天 · 至 12 月 28 日")
            VStack(spacing: 0) {
                ForEach(Array(board.rank.enumerated()), id: \.offset) { i, r in rankRow(i, r) }
            }
            .modifier(L19ModeSurface(radius: 20))
            CheinButton(CheinCopy(zh: "本周城市局", en: "This week's city round").text(lang), kind: .secondary) { model.show("weekly") }
        }
    }

    private var seasonEnd: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            listIntro("第 1 赛季 · 12 月 28 日结束")
            VStack(spacing: 6) {
                Text("城市大富翁 · 第 1 赛季").font(.chein(.footnote, weight: .heavy)).tracking(2).foregroundStyle(CheinColor.destructive)
                Text("第 2 名").font(.chein(.largeTitle, weight: .heavy)).foregroundStyle(CheinColor.textPrimary)
                Text("6 家店 · ✦2,860 · 声望 \(board.rep)").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                HStack(spacing: 6) {
                    ForEach(["🏆 银色招牌", "✦ 300 奖励", "🏠 新赛季保留 2 家"], id: \.self) { t in
                        Text(t).font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, 8).padding(.vertical, 6)
                            .background(Color.white.opacity(0.1), in: Capsule())
                    }
                }
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
            .padding(20)
            .modifier(L19ModeSurface(radius: 28))
            VStack(spacing: 0) {
                ForEach(Array(board.rank.prefix(3).enumerated()), id: \.offset) { i, r in rankRow(i, r, medal: true) }
            }
            .modifier(L19ModeSurface(radius: 20))
            CheinButton(CheinCopy(zh: "分享战绩", en: "Share results").text(lang)) {
                model.report(CheinCopy(zh: "已生成战绩海报", en: "Results poster ready"))
            }
        }
    }

    private var shopList: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            listIntro("和地图一样的内容，按距离排列。")
            ForEach(board.shops.sorted { $0.meters < $1.meters }) { s in
                shopRow(s, detail: listDetail(s))
            }
        }
    }

    private func listDetail(_ s: L19MonoShop) -> String {
        let who: String
        if s.chance {
            who = "机会格"
        } else if let owner = s.owner {
            who = (s.mine ? "你的店" : "\(owner) 的店") + " · " + s.levelName
        } else {
            who = "空店 · 可占"
        }
        return who + " · " + s.distance
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            VStack(spacing: 0) {
                Toggle(isOn: Binding(get: { board.showMe }, set: { on in
                    board.showMe = on
                    model.report(on ? CheinCopy(zh: "别人能在地图上看到你", en: "Others can see you on the map") : CheinCopy(zh: "已隐藏你的状态 · 打卡匿名", en: "Your status is hidden · check-ins are anonymous"))
                })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("在地图上显示我的状态").font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        Text("关闭后别人看不到你的实时位置和最近到访，打卡匿名。").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .toggleStyle(.chein)
                .padding(CheinSpace.side)
                Toggle(isOn: $remind) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("收租提醒").font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        Text("有人到你的店打卡时通知你").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .toggleStyle(.chein)
                .padding(CheinSpace.side)
            }
            .modifier(L19ModeSurface(radius: 20))
            Button { model.show("season") } label: {
                HStack {
                    Text("赛季与排行").font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight + 8)
                .modifier(L19ModeSurface(radius: 20))
            }
            .buttonStyle(L19Press())
            VStack(alignment: .leading, spacing: 6) {
                Text("城市大富翁怎么玩").font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text("到店拍照打卡并停留 60 秒占店；别人来打卡付你租金；去别人的店也付租金并赚声望；声望够了可以挑战或发收购报价。7 天没人来租金减半，15 天店会被收回。")
                    .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .modifier(L19ModeSurface(radius: 20))
        }
    }
}

// MARK: - Full-screen moments: the dice roll and the deed

struct L19MonoFull: View {
    @Binding var board: L19MonoBoard
    @Binding var roll: L19MonoRoll?
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = 0.0

    private var shop: L19MonoShop { board.shop(board.selected) }

    var body: some View {
        ZStack {
            Color.black.opacity(0.94).ignoresSafeArea()
            if model.state == "deed" {
                deed
            } else {
                dice
            }
        }
    }

    private var shown: L19MonoRoll? {
        switch model.state {
        case "dice-win": return roll ?? .won
        case "dice-lose": return roll ?? .lost
        default: return nil
        }
    }

    private var dice: some View {
        VStack(spacing: 18) {
            HStack(spacing: 20) {
                L19D20(value: shown?.mine, gold: true, caption: CheinCopy(zh: "你 +\(L19MonoRoll.bonus)", en: "You +\(L19MonoRoll.bonus)"))
                    .rotationEffect(.degrees(shown == nil ? spin : 0))
                L19D20(value: shown?.theirs, gold: false, caption: CheinCopy(zh: "\(shop.owner ?? "店主") +\(max(shop.level, 1))", en: "\(shop.owner ?? "Holder") +\(max(shop.level, 1))"))
                    .rotationEffect(.degrees(shown == nil ? -spin : 0))
            }
            if let shown {
                let win = model.state == "dice-win"
                Text("\(shown.mine + L19MonoRoll.bonus) : \(shown.theirs + max(shop.level, 1))")
                    .font(.chein(.largeTitle, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(win ? L19ModeColor.gold : Color.white)
                Text(win ? "你掷出 \(shown.mine)，加成 +\(L19MonoRoll.bonus)。\(shop.name) 归你了。" : "你掷出 \(shown.mine)，加成后 \(shown.mine + L19MonoRoll.bonus)，没赢过 \(shop.owner ?? "店主") 的 \(shown.theirs + max(shop.level, 1))。")
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                CheinButton(win ? CheinCopy(zh: "看地契", en: "See the deed").text(lang) : CheinCopy(zh: "回到地图", en: "Back to the map").text(lang)) {
                    model.show(win ? "deed" : "normal")
                }
                .frame(maxWidth: 280)
            } else {
                Text("加成后点数高的赢").font(.chein(.body)).foregroundStyle(CheinColor.textSecondary)
            }
        }
        .task(id: model.state) {
            guard model.state == "dice" else { return }
            if !reduceMotion { withAnimation(.easeOut(duration: 1.4)) { spin = 720 } }
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            guard !Task.isCancelled, model.state == "dice" else { return }
            let next = L19MonoRoll(mine: Int.random(in: 1...20), theirs: Int.random(in: 1...20))
            roll = next
            let win = next.wins(shop)
            if win, let i = board.shops.firstIndex(where: { $0.id == shop.id }) {
                board.shops[i].owner = "me"
                board.shops[i].ownerAvatar = nil
                board.shops[i].level = max(0, board.shops[i].level - 1)
            }
            model.pulse(win ? .success : .error)
            model.show(win ? "dice-win" : "dice-lose")
        }
    }

    private var deed: some View {
        VStack(spacing: 14) {
            VStack(spacing: 0) {
                Text("地 契 · TITLE DEED")
                    .font(.chein(.footnote, weight: .heavy))
                    .tracking(2)
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(CheinColor.destructive)
                L19Photo(name: shop.image).frame(height: 130).clipped()
                VStack(spacing: 8) {
                    Text(shop.name).font(.chein(.title3, weight: .bold)).foregroundStyle(Color.black)
                    deedRow("每次到访租金", "✦\(shop.rentValue)")
                    deedRow("加盖一栋房", "✦\(Int((Double(shop.price) * 0.5).rounded()))")
                    deedRow("风化", "7 天无人到访")
                }
                .padding(16)
            }
            .frame(width: 260)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .transition(.scale.combined(with: .opacity))
            Text("\(shop.name) 归你了").font(.chein(.title2, weight: .bold)).foregroundStyle(Color.white).padding(.top, 6)
            Text("15 天内常来一次，它就一直是你的。").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "回到地图", en: "Back to the map").text(lang)) { model.show("normal") }
                .frame(maxWidth: 280)
        }
        .onAppear { model.pulse(.heavy) }
    }

    private func deedRow(_ key: String, _ value: String) -> some View {
        HStack {
            Text(key).font(.chein(.subhead)).foregroundStyle(Color.black.opacity(0.6))
            Spacer()
            Text(value).font(.chein(.subhead, weight: .bold)).foregroundStyle(Color.black)
        }
    }
}

/// A d20 face: gold for the challenger, white for the holder; nil while it is still rolling.
struct L19D20: View {
    let value: Int?
    let gold: Bool
    let caption: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                L19D20Shape()
                    .fill(gold ? AnyShapeStyle(LinearGradient(colors: [L19ModeColor.goldSoft, L19ModeColor.gold], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.white))
                L19D20Shape().stroke(Color.black.opacity(0.18), lineWidth: 1.5)
                Text(value.map(String.init) ?? "?")
                    .font(.chein(.title1, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Color.black)
            }
            .frame(width: 96, height: 104)
            Text(caption.text(lang)).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(caption.text(lang) + (value.map { " \($0)" } ?? "")))
    }
}

private struct L19D20Shape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        return Path { p in
            p.move(to: CGPoint(x: w * 0.5, y: 0))
            p.addLine(to: CGPoint(x: w, y: h * 0.26))
            p.addLine(to: CGPoint(x: w, y: h * 0.74))
            p.addLine(to: CGPoint(x: w * 0.5, y: h))
            p.addLine(to: CGPoint(x: 0, y: h * 0.74))
            p.addLine(to: CGPoint(x: 0, y: h * 0.26))
            p.closeSubpath()
        }
    }
}
