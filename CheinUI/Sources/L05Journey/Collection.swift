import SwiftUI
import CheinDesign

struct AlbumChips<Tools: View>: View {
    let active: String
    @ViewBuilder var tools: () -> Tools
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            chip("medal", CheinCopy(zh: "勋章", en: "Badges"), "p3-badge-wall")
            chip("stamp", CheinCopy(zh: "邮票", en: "Stamps"), "p3-stamp-album")
            chip("object", CheinCopy(zh: "藏品", en: "Collection"), "p3-object-cards")
            Spacer(minLength: CheinRadius.xs)
            tools()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }

    private func chip(_ key: String, _ title: CheinCopy, _ page: String) -> some View {
        CheinChip(title.text(lang), isOn: active == key) {
            l05.swap(CheinLink.to(page))
        }
    }
}

struct BadgeWallPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var badge: BadgePick?

    private var blocked: Bool { state != "normal" }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection"), overImage: true) {
            VStack(spacing: 0) {
                AlbumChips(active: "medal") { EmptyView() }
                if blocked {
                    blockedBody
                } else {
                    ScrollView { wall }
                }
            }
        }
        .sheet(item: $badge) { pick in
            BadgeSheet(index: pick.id).l05Detent(full: false)
        }
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L05Text(copy: CheinCopy(zh: "正在加载勋章", en: "Loading badges"), style: .subhead, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                L05Skeleton()
            }
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看我的勋章", en: "Log in to view my badges"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "勋章数据没有到达", en: "Badge data didn't arrive"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { state = "normal" }
        case "partial":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "部分勋章数据未到达，当前结果不完整", en: "Some badge data didn't arrive, so the result is incomplete"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { state = "normal" }
        default:
            L05Status(symbol: "star", title: CheinCopy(zh: "还没有点亮勋章", en: "No badges lit up yet"), actionTitle: CheinCopy(zh: "去探索", en: "Explore")) { l05.open(CheinLink.to("roam-start")) }
        }
    }

    private var wall: some View {
        VStack(alignment: .leading, spacing: 0) {
            ring
            ForEach(Array(L05Badges.groups.enumerated()), id: \.offset) { _, group in
                L05Text(copy: group, style: .subhead, weight: .bold, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
                    .padding(.bottom, CheinRadius.xs)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.s), count: 3), spacing: CheinSpace.cardGap) {
                    ForEach(Array(L05Badges.all.enumerated()), id: \.offset) { index, item in
                        if item.group.zh == group.zh {
                            badgeTile(item, index: index)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var ring: some View {
        let total = L05Badges.all.count
        let lit = L05Badges.litCount
        let dots = 24
        let on = Int((Double(lit) / Double(total) * Double(dots)).rounded())
        return ZStack {
            ForEach(0..<dots, id: \.self) { index in
                Circle()
                    .fill(index < on ? CheinColor.sealInk : CheinColor.textTertiary)
                    .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                    .offset(y: -CheinSpace.rowHeight / 2)
                    .rotationEffect(.degrees(Double(index) / Double(dots) * 360))
            }
            VStack(spacing: 0) {
                Text("\(lit)")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(lang == .en ? "of \(total)" : "共 \(total)")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, CheinSpace.side)
    }

    private func badgeTile(_ item: L05Badge, index: Int) -> some View {
        L05HitButton {
            badge = BadgePick(id: index)
        } label: {
            VStack(spacing: CheinRadius.xs) {
                ZStack {
                    CheinRadius.continuous(CheinRadius.m)
                        .fill(L05Tone.color(item.tone).opacity(item.locked ? 0.35 : 1))
                        .aspectRatio(1, contentMode: .fit)
                    Text(item.glyph)
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(item.locked ? CheinColor.textTertiary : CheinColor.textPrimary)
                }
                L05Text(copy: item.name, style: .subhead, weight: .semibold, align: .center)
                L05Text(copy: item.locked ? item.condition : item.meta, style: .caption, color: CheinColor.textTertiary, align: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
        }
        .accessibilityLabel(Text(item.name.text(lang)))
    }
}

struct BadgePick: Identifiable {
    let id: Int
}

struct BadgeSheet: View {
    let index: Int
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private var badge: L05Badge { L05Badges.all[index] }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L05Text(copy: badge.name, style: .title3, weight: .bold)
                Spacer()
                CheinGlassClose { dismiss() }
            }
            VStack(spacing: CheinRadius.s) {
                Text(badge.glyph)
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(badge.locked ? CheinColor.textTertiary : CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                    .background(L05Tone.color(badge.tone).opacity(badge.locked ? 0.35 : 1), in: Circle())
                L05Text(copy: badge.rarity, style: .footnote, weight: .semibold, color: L05Tone.color(badge.tone))
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinSpace.hit)
                    .overlay { Capsule().stroke(L05Tone.color(badge.tone), lineWidth: 1) }
                if !badge.detail.zh.isEmpty {
                    L05Text(copy: badge.detail, style: .subhead, color: CheinColor.textSecondary, align: .center)
                }
            }
            .frame(maxWidth: .infinity)
            L05Group {
                L05Cell(
                    title: CheinCopy(zh: "获得时间", en: "Earned on"),
                    value: badge.locked ? CheinCopy(zh: "未点亮", en: "Not lit") : badge.meta
                )
                L05Cell(
                    title: badge.locked ? CheinCopy(zh: "如何点亮", en: "How to light it up") : CheinCopy(zh: "获得条件", en: "How to earn"),
                    subtitle: badge.condition
                )
            }
            .padding(.horizontal, -CheinSpace.side)
            if badge.locked {
                CheinButton(CheinCopy(zh: "去点亮", en: "Light up").text(lang)) {
                    dismiss()
                    l05.open(CheinLink.to("roam-start"))
                }
            } else {
                CheinButton(CheinCopy(zh: "查看 3D 徽章", en: "View 3D badge").text(lang), kind: .secondary) {
                    l05.chooseBadge(index)
                    dismiss()
                    l05.open(CheinLink.to("p3-badge-3d"))
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }
}

struct Badge3DPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var angle = 0.0
    @State private var share = false
    @State private var toast: CheinCopy?

    private var badge: L05Badge { L05Badges.all[min(l05.badgeIndex, L05Badges.all.count - 1)] }
    private var interactive: Bool { state == "normal" || state == "reduced" }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "徽章", en: "Badges")) {
            if state == "missing-param" {
                L05Status(symbol: "medal", title: CheinCopy(zh: "这个徽章打不开", en: "This badge can't be opened"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
            } else {
                VStack(spacing: CheinSpace.cardGap) {
                    stage
                    L05Text(copy: badge.name, style: .title3, weight: .bold, align: .center)
                    L05Text(copy: badge.rarity, style: .body, color: CheinColor.textSecondary, align: .center)
                    L05Text(copy: hint, style: .caption, color: CheinColor.textTertiary, align: .center)
                        .padding(.horizontal, CheinSpace.side)
                    if interactive {
                        HStack(spacing: CheinSpace.cardGap) {
                            CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang), kind: .secondary) { share = true }
                            CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary) {
                                toast = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .sheet(isPresented: $share) {
            L05ShareSheet { outcome in
                share = false
                toast = outcome
            }
            .l05Detent(full: false)
        }
        .l05Toast($toast)
        .onAppear { spinIn() }
    }

    @ViewBuilder
    private var stage: some View {
        if state == "loading" {
            Circle()
                .fill(CheinColor.surface)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                .frame(maxWidth: .infinity)
                .frame(minHeight: CheinSpace.rowHeight * 5)
        } else if state == "fallback" {
            Text(badge.glyph)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                .background(L05Tone.color(badge.tone), in: Circle())
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
        } else {
            medal
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 5)
                .contentShape(Rectangle())
                .gesture(drag)
                .onTapGesture { spin() }
        }
    }

    private var medal: some View {
        ZStack {
            Circle()
                .fill(CheinColor.warning)
                .overlay {
                    Text(angle.truncatingRemainder(dividingBy: 360) > 90 && angle.truncatingRemainder(dividingBy: 360) < 270
                         ? "CHEIN\n\(badge.meta.text(lang))"
                         : badge.glyph)
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                }
        }
        .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0))
        .animation(CheinMotion.push, value: angle)
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                angle = Double(value.translation.width)
            }
    }

    private var hint: CheinCopy {
        switch state {
        case "loading": CheinCopy(zh: "正在准备 3D 徽章…", en: "Preparing 3D badge…")
        case "fallback": CheinCopy(zh: "静态预览", en: "Static preview")
        case "reduced": CheinCopy(zh: "已减少动态效果", en: "Reduced motion on")
        default: CheinCopy(zh: "点一下转一圈，左右拖动", en: "Tap to spin once, drag left or right")
        }
    }

    private func spinIn() {
        guard state == "normal", !reduce else { return }
        angle = 360
    }

    private func spin() {
        guard state != "reduced" else { return }
        angle += 360
    }
}

struct StampAlbumPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var openStamp: L05Stamp?

    private var blocked: Bool { ["signed-out", "no-permission", "error", "loading", "empty"].contains(state) }
    private var stamps: [L05Stamp] {
        state == "normal" ? L05Stamps.all : Array(L05Stamps.all.prefix(6))
    }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection"), overImage: true) {
            VStack(spacing: 0) {
                AlbumChips(active: "stamp") { EmptyView() }
                if blocked {
                    blockedBody
                } else {
                    ScrollView { collage }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if !blocked {
                    L05HitButton(haptic: .medium) { l05.open(CheinLink.to("p3-stamp-camera")) } label: {
                        Image(systemName: "plus")
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                            .background(CheinColor.primaryFill, in: Circle())
                    }
                    .padding(CheinSpace.side)
                    .accessibilityLabel(Text(CheinCopy(zh: "打开集邮相机", en: "Open stamp camera").text(lang)))
                }
            }
        }
        .overlay {
            if let stamp = openStamp {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                    VStack(spacing: CheinSpace.cardGap) {
                        stampFace(stamp, large: true)
                        L05Text(copy: stamp.place, style: .title3, weight: .bold, align: .center)
                        L05Text(copy: CheinCopy(zh: "\(stamp.date) · 点任意处返回", en: "\(stamp.date) · Tap anywhere to go back"), style: .caption, color: CheinColor.textSecondary, align: .center)
                    }
                    .padding(CheinSpace.side)
                }
                .contentShape(Rectangle())
                .onTapGesture { openStamp = nil }
            }
        }
        .animation(CheinMotion.sheet, value: openStamp?.id)
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看自己的册子", en: "Log in to view your album"), actionTitle: CheinCopy(zh: "去登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "no-permission":
            L05Status(symbol: "lock", title: CheinCopy(zh: "当前身份不能查看", en: "Your current role can't view this"))
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "集邮册无法打开", en: "Can't open the stamp album"), actionTitle: CheinCopy(zh: "重新载入", en: "Reload")) { state = "normal" }
        case "loading":
            L05Skeleton(rows: 3)
        default:
            L05Status(symbol: "camera", title: CheinCopy(zh: "还没有邮票", en: "No stamps yet"), actionTitle: CheinCopy(zh: "打开集邮相机", en: "Open stamp camera")) { l05.open(CheinLink.to("p3-stamp-camera")) }
        }
    }

    private var collage: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                Text("\(stamps.count)")
                    .font(.chein(.largeTitle, weight: .light))
                    .foregroundStyle(CheinColor.textPrimary)
                L05Text(copy: CheinCopy(zh: "枚", en: "pcs"), style: .subhead, color: CheinColor.textSecondary)
            }
            .padding(.horizontal, CheinSpace.side)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                ForEach(Array(stamps.enumerated()), id: \.element.id) { index, stamp in
                    L05HitButton { openStamp = stamp } label: {
                        stampFace(stamp, large: false)
                            .rotationEffect(.degrees(index % 2 == 0 ? -Double(CheinRadius.xs) : Double(CheinRadius.xs)))
                    }
                    .accessibilityLabel(Text(lang == .en ? "Stamp from \(stamp.place.en)" : "\(stamp.place.zh) 的邮票"))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            if state == "next-page" {
                L05Text(copy: CheinCopy(zh: "正在读取下一页", en: "Reading next page"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
            } else if state == "page-failed" {
                L05HitButton { state = "normal" } label: {
                    L05Text(copy: CheinCopy(zh: "这一页没读到 · 点此重试", en: "Couldn't read this page · Tap to retry"), style: .caption, color: CheinColor.textTertiary, align: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                }
            }
        }
        .padding(.bottom, CheinSpace.rowHeight * 2)
    }

    private func stampFace(_ stamp: L05Stamp, large: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                .fill(L05Tone.color(stamp.tone))
                .frame(height: large ? CheinSpace.rowHeight * 3 : CheinSpace.rowHeight)
            if !large {
                L05Text(copy: stamp.place, style: .caption, color: CheinColor.primaryText, align: .leading)
            }
        }
        .padding(CheinRadius.xs)
        .frame(maxWidth: .infinity)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.s))
    }
}

struct StampCameraPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var ask: L05Ask?

    private var shot: Bool { state == "shot" || state == "saving" || state == "save-error" }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "集邮相机", en: "Stamp camera"), showsLargeTitle: false, hidesNav: true) {
            ZStack(alignment: .topLeading) {
                finder
                CheinGlassClose { l05.back() }
                    .padding(CheinSpace.side)
                if state == "normal" {
                    VStack {
                        Spacer()
                        shutter
                            .padding(.bottom, CheinSpace.sectionTop)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if shot {
                    VStack {
                        Spacer()
                        HStack(spacing: CheinSpace.cardGap) {
                            CheinButton(CheinCopy(zh: "重拍", en: "Retake").text(lang), kind: .secondary, enabled: state != "saving") { state = "normal" }
                            CheinButton(state == "saving" ? CheinCopy(zh: "存入中…", en: "Saving…").text(lang) : CheinCopy(zh: "存入集邮册", en: "Save to stamp album").text(lang), enabled: state != "saving") {
                                state = "saving"
                            }
                        }
                        .padding(CheinSpace.side)
                    }
                }
            }
        }
        .l05AskOverlay($ask)
        .onChange(of: state) { value in
            guard value == "saving" else { return }
            l05.notice(CheinCopy(zh: "已存入集邮册", en: "Saved to stamp album"))
            l05.back()
        }
    }

    private var finder: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                .fill(state == "cam-denied" ? CheinColor.surface : L05Tone.color(3))
                .padding(CheinSpace.side)
            if state == "cam-denied" {
                VStack(spacing: CheinSpace.cardGap) {
                    L05Text(copy: CheinCopy(zh: "相机没有打开", en: "Camera didn’t open"), style: .title3, weight: .bold, align: .center)
                    L05Text(copy: CheinCopy(zh: "需要相机权限才能拍邮票", en: "Camera permission is needed to capture stamps"), style: .subhead, color: CheinColor.textSecondary, align: .center)
                    CheinButton(CheinCopy(zh: "去设置里开启", en: "Turn on in Settings").text(lang)) {
                        ask = L05Ask(
                            title: CheinCopy(zh: "去设置里开启相机？", en: "Turn on camera in Settings?"),
                            message: nil,
                            confirm: CheinCopy(zh: "去设置", en: "Go to settings"),
                            destructive: false
                        ) { state = "normal" }
                    }
                }
                .padding(CheinSpace.side)
            } else if state == "normal" {
                L05Text(copy: CheinCopy(zh: "邮票比例 4 : 5 · 双指缩放", en: "Stamp ratio 4 : 5 · Pinch to zoom"), style: .caption, color: CheinColor.textPrimary, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, CheinSpace.sectionTop)
            }
            if state == "save-error" {
                HStack(spacing: CheinRadius.s) {
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L05Text(copy: CheinCopy(zh: "没有存进去", en: "Not saved"), style: .subhead, weight: .semibold, color: CheinColor.destructive)
                        L05Text(copy: CheinCopy(zh: "网络开小差了，照片还在", en: "Network hiccup; your photo is still here"), style: .caption, color: CheinColor.textSecondary)
                    }
                    CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang), kind: .secondary) { state = "saving" }
                }
                .padding(CheinRadius.s)
                .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.s))
                .padding(CheinSpace.side)
            }
        }
    }

    private var shutter: some View {
        L05HitButton(haptic: .medium) { state = "shot" } label: {
            Circle()
                .stroke(CheinColor.textPrimary, lineWidth: CheinRadius.xs / 2)
                .background(Circle().fill(CheinColor.primaryFill))
                .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
        }
        .accessibilityLabel(Text(CheinCopy(zh: "拍照", en: "Take photo").text(lang)))
    }
}

struct ObjectCardsPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var sheet: ObjectSheet?
    @State private var toast: CheinCopy?

    private enum ObjectSheet: Identifiable {
        case categories
        case card(String)
        case rename(String)
        var id: String {
            switch self {
            case .categories: "categories"
            case .card(let id): "card-\(id)"
            case .rename(let id): "rename-\(id)"
            }
        }
    }

    private var blocked: Bool { ["signed-out", "no-permission", "error", "loading"].contains(state) }
    private var filterKey: String {
        if state == "filtered" { return "food" }
        if state == "filtered-empty" { return "daily" }
        return "all"
    }
    private var filterName: CheinCopy {
        L05Objects.categories.first { $0.key == filterKey }?.name ?? CheinCopy(zh: "全部", en: "All")
    }
    private var objects: [L05Object] {
        if state == "filtered" { return L05Objects.all.filter { $0.key == "food" } }
        return L05Objects.all
    }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "收集册", en: "Collection"), overImage: true) {
            VStack(spacing: 0) {
                AlbumChips(active: "object") { tools }
                if blocked {
                    blockedBody
                } else if state == "empty" || state == "filtered-empty" {
                    emptyPile
                } else {
                    pile
                }
            }
        }
        .sheet(item: $sheet) { item in
            sheetBody(item).l05Detent(full: item.id.hasPrefix("rename"))
        }
        .l05Toast($toast)
    }

    private var tools: some View {
        HStack(spacing: CheinRadius.xs) {
            L05HitButton { sheet = .categories } label: {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: L05Objects.categories.first { $0.key == filterKey }?.symbol ?? "square.grid.2x2")
                        .font(.chein(.footnote, weight: .semibold))
                    L05Text(copy: filterName, style: .footnote, weight: .semibold, color: filterKey == "all" ? CheinColor.textPrimary : CheinColor.primaryText)
                }
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinSpace.hit)
                .background(filterKey == "all" ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
            }
            if state == "normal" || state == "gathered" {
                L05HitButton { state = state == "gathered" ? "normal" : "gathered" } label: {
                    Image(systemName: "sparkles")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(state == "gathered" ? CheinColor.primaryText : CheinColor.textPrimary)
                        .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                        .background(state == "gathered" ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                }
                .accessibilityLabel(Text(CheinCopy(zh: "聚成一团", en: "Huddle up").text(lang)))
            }
        }
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看自己的册子", en: "Log in to view your album"), actionTitle: CheinCopy(zh: "去登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "no-permission":
            L05Status(symbol: "lock", title: CheinCopy(zh: "当前身份不能查看", en: "Your current role can't view this"))
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "藏品册无法打开", en: "Couldn’t open the collection"))
            L05Text(copy: CheinCopy(zh: "正在返回…", en: "Going back…"), style: .caption, color: CheinColor.textTertiary, align: .center)
                .frame(maxWidth: .infinity)
        default:
            L05Skeleton(rows: 3)
        }
    }

    private var emptyPile: some View {
        VStack {
            ground
            L05Status(
                symbol: "bag",
                title: state == "empty"
                    ? CheinCopy(zh: "还没有收过东西", en: "You haven't collected anything yet")
                    : CheinCopy(zh: "这一类还没收过东西", en: "You haven't collected anything in this category yet")
            )
        }
    }

    private var pile: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ground
                ForEach(Array(objects.enumerated()), id: \.element.id) { index, object in
                    L05HitButton { sheet = .card(object.id) } label: {
                        objectTile(object)
                    }
                    .position(spot(index, in: geo.size))
                    .rotationEffect(.degrees(state == "gathered" ? Double(index) * Double(CheinRadius.s) : Double((index % 5) - 2) * Double(CheinRadius.xs)))
                    .animation(CheinMotion.pop, value: state)
                    .accessibilityLabel(Text(object.title.text(lang)))
                }
            }
        }
    }

    private var ground: some View {
        VStack {
            Spacer()
            Rectangle()
                .fill(CheinColor.textTertiary)
                .frame(height: 1)
                .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private func spot(_ index: Int, in size: CGSize) -> CGPoint {
        if state == "gathered" {
            return CGPoint(x: size.width / 2, y: size.height / 2)
        }
        let column = index % 3
        let row = index / 3
        let x = CheinSpace.side + CheinSpace.rowHeight / 2 + CGFloat(column) * (CheinSpace.rowHeight + CheinSpace.side)
        let y = CheinSpace.sectionTop + CheinSpace.rowHeight + CGFloat(row) * (CheinSpace.rowHeight + CheinSpace.cardGap)
        return CGPoint(x: min(x, size.width - CheinSpace.rowHeight), y: y)
    }

    private func objectTile(_ object: L05Object) -> some View {
        Image(systemName: object.symbol)
            .font(.chein(.title2, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            .background(L05Tone.color(object.tone), in: CheinRadius.continuous(CheinRadius.m))
    }

    @ViewBuilder
    private func sheetBody(_ item: ObjectSheet) -> some View {
        switch item {
        case .categories:
            categorySheet
        case .card(let id):
            if let object = L05Objects.all.first(where: { $0.id == id }) {
                ObjectDetailSheet(object: object, rename: { sheet = .rename(id) })
            }
        case .rename(let id):
            if let object = L05Objects.all.first(where: { $0.id == id }) {
                RenameSheet(object: object) { outcome in
                    sheet = nil
                    toast = outcome
                }
            }
        }
    }

    private var categorySheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: CheinCopy(zh: "分类", en: "Category"), style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                ForEach(L05Objects.categories) { category in
                    L05HitButton {
                        if category.key == "all" { state = "normal" }
                        else if category.key == "food" { state = "filtered" }
                        else { state = "filtered-empty" }
                        sheet = nil
                    } label: {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: category.symbol)
                                .font(.chein(.title3))
                            L05Text(
                                copy: category.name,
                                style: .caption,
                                weight: .semibold,
                                color: selected(category) ? CheinColor.primaryText : CheinColor.textPrimary,
                                align: .center
                            )
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        .padding(CheinRadius.xs)
                        .background(selected(category) ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }

    private func selected(_ category: L05Category) -> Bool {
        if state == "filtered" { return category.key == "food" }
        if state == "filtered-empty" { return category.key == "daily" }
        return category.key == "all"
    }
}

struct ObjectDetailSheet: View {
    let object: L05Object
    var rename: () -> Void
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @State private var flipped = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: object.title, style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            VStack(spacing: CheinRadius.xs) {
                L05HitButton { flipped.toggle() } label: {
                    ZStack {
                        Circle().fill(flipped ? CheinColor.surface : L05Tone.color(object.tone))
                        if flipped {
                            L05Text(copy: object.place, style: .subhead, weight: .semibold, align: .center)
                                .padding(CheinSpace.side)
                        } else {
                            Image(systemName: object.symbol)
                                .font(.chein(.largeTitle, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                    }
                    .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                    .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                    .animation(CheinMotion.push, value: flipped)
                }
                L05Text(copy: CheinCopy(zh: "点一下翻面", en: "Tap to flip"), style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity)
            L05Group {
                L05HitButton(action: rename) {
                    infoRow(symbol: "pencil", tone: CheinColor.accent, title: CheinCopy(zh: "名称", en: "Name"), value: object.title)
                }
                infoRow(symbol: "line.3.horizontal.decrease.circle", tone: CheinColor.warning, title: CheinCopy(zh: "分类", en: "Category"), value: object.category)
            }
            .padding(.horizontal, -CheinSpace.side)
            L05Section(title: CheinCopy(zh: "物品信息", en: "Item info"))
            L05Group {
                L05HitButton { l05.open(CheinLink.to("poi-detail")) } label: {
                    infoRow(symbol: "mappin", tone: CheinColor.success, title: CheinCopy(zh: "地点", en: "Place"), value: object.place)
                }
            }
            .padding(.horizontal, -CheinSpace.side)
            if object.generating {
                L05Text(copy: CheinCopy(zh: "3D 生成中", en: "Generating 3D…"), style: .caption, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }

    private func infoRow(symbol: String, tone: Color, title: CheinCopy, value: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                .background(tone, in: Circle())
            L05Text(copy: title, style: .body)
            Spacer(minLength: CheinRadius.xs)
            L05Text(copy: value, style: .body, color: CheinColor.textSecondary, align: .trailing)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
    }
}

struct RenameSheet: View {
    let object: L05Object
    var onDone: (CheinCopy) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var name = ""
    @State private var note = ""

    private var complete: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ZStack {
                L05Text(copy: CheinCopy(zh: "改名", en: "Rename"), style: .title3, weight: .bold, align: .center)
                HStack {
                    CheinGlassClose { dismiss() }
                    Spacer()
                    CheinFormConfirm(isComplete: complete, missing: CheinCopy(zh: "名字不能为空", en: "Name can't be empty").text(lang)) { save() }
                }
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L05Text(copy: CheinCopy(zh: "卡名", en: "Card name"), style: .footnote, color: CheinColor.textSecondary)
                TextField(CheinCopy(zh: "给这张卡起个名字", en: "Name this card").text(lang), text: $name)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(note.isEmpty ? CheinColor.surface : CheinColor.destructive.opacity(0.2), in: CheinRadius.continuous(CheinRadius.m))
                    .onChange(of: name) { value in
                        if value.count > 64 { name = String(value.prefix(64)) }
                    }
                HStack {
                    Text(note)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.destructive)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Text("\(name.count)/64")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            CheinButton(CheinCopy(zh: "保存", en: "Save").text(lang)) { save() }
            Spacer(minLength: 0)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
        .onAppear { name = object.title.text(lang) }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            note = CheinCopy(zh: "名字不能为空", en: "Name can't be empty").text(lang)
            return
        }
        note = ""
        onDone(CheinCopy(zh: "已改名为「\(trimmed)」", en: "Renamed to “\(trimmed)”"))
    }
}
