import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 小组件 (widgets-gallery) · u3 12-22
//
// Hand-off: handoff/u3/widgets-gallery.md + .html (branch proto/u3-spec-1222); prototype:
// proto/pages/zzzzzz-u3/widgets-gallery.js. Replaces `WidgetsGalleryPage` (Widgets.swift) once the catalog line is
// switched; the old view stays in place until then.
//
// 把城市放在桌面上 · a 主屏幕 / 锁定屏幕 / 待机 switch (system segmented control) · one iPhone outline that pages
// between the three screens with a selection haptic on each snap · the lower edge fades out · 怎么添加 opens a system
// sheet. Tapping a Home Screen widget opens a system menu with the sizes the extension ships (小 / 中; no widget has a
// large family). States: normal, lock, standby, how-to, no-data, signed-out.
//
// Data: the widget previews draw the App Group sections the real widgets read (`U3WidgetsGalleryData`). Samples only
// in #Preview / CheinHost / Debug builds without a live session (`CheinData.source`).

public struct U3WidgetsGalleryPage: View {
    public let state: String

    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce

    @State private var page: Int?
    @State private var sizes: [U3WidgetsGalleryKind: U3WidgetsGallerySize] = [.city: .small, .streak: .small, .event: .medium]
    @State private var howTo = false
    @State private var pagerOpacity = 1.0
    @State private var board = U3WidgetsGalleryBoard.empty
    @State private var signedIn = true
    @State private var now = Date()
    @State private var sizeChanges = 0

    public init(state: String) {
        self.state = state
    }

    private var initialPage: Int {
        switch state {
        case "lock": U3WidgetsGalleryScreen.lock.rawValue
        case "standby": U3WidgetsGalleryScreen.standby.rawValue
        default: U3WidgetsGalleryScreen.home.rawValue
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // In a NavigationStack the system back shows and `CheinBackButton` draws nothing (`cheinSystemBack`);
            // inside the L01 frame shell it is the frame's back.
            HStack {
                CheinBackButton { session.back() }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)

            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    L01Text(CheinCopy(zh: "把城市放在桌面上", en: "Put your city on your Home Screen"))
                        .font(.chein(.largeTitle, weight: .bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityAddTraits(.isHeader)

                    CheinSegmentedChoice(
                        CheinCopy(zh: "预览位置", en: "Preview").text(lang),
                        selection: Binding(get: { page ?? initialPage }, set: { go(to: $0) }),
                        options: U3WidgetsGalleryScreen.allCases.map { ($0.rawValue, $0.title.text(lang)) }
                    )
                    .padding(.horizontal, 36 * U3WidgetsGalleryMetric.scale)
                    .padding(.top, 16 * U3WidgetsGalleryMetric.scale)

                    pager
                        .padding(.top, 8 * U3WidgetsGalleryMetric.scale)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { foot }
        .background { CheinAmbientGround() }
        .sheet(isPresented: $howTo) {
            U3WidgetsGalleryHowTo()
                .cheinOwnsNavigation()
        }
        .cheinHaptic(.selection, trigger: sizeChanges)
        .task { load() }
        .onAppear {
            if page == nil { page = initialPage }
            if state == "how-to" { howTo = true }
        }
    }

    // MARK: Data

    private func load() {
        now = CheinData.samplesAllowed && CheinData.resolve(U3WidgetsGalleryData.self) == nil ? U3WidgetsGalleryFixture.now : Date()
        switch CheinData.source(U3WidgetsGalleryData.self, page: "widgets-gallery") {
        case .live(let provider):
            signedIn = provider.u3WidgetsGalleryIsSignedIn
            board = signedIn ? provider.u3WidgetsGalleryBoard() : .empty
        case .sample:
            signedIn = state != "signed-out"
            board = (state == "no-data" || state == "signed-out") ? .empty : U3WidgetsGalleryFixture.board(now: now)
        case .unavailable:
            // Release without a session: the widgets would show their empty entries.
            signedIn = true
            board = .empty
        }
    }

    // MARK: Pager

    private var pager: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(U3WidgetsGalleryScreen.allCases) { screen in
                    art(screen)
                        .frame(maxWidth: .infinity, alignment: .top)
                        .containerRelativeFrame(.horizontal)
                        .id(screen.rawValue)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(Text(screen.title.text(lang)))
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $page)
        .opacity(pagerOpacity)
        .mask {
            LinearGradient(stops: [.init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    /// The device art is drawn at the drawing's 320-pt scale and enlarged once.
    @ViewBuilder private func art(_ screen: U3WidgetsGalleryScreen) -> some View {
        let k = U3WidgetsGalleryMetric.scale
        let size = U3WidgetsGalleryMetric.phone
        Group {
            switch screen {
            case .home: home
            case .lock: U3WidgetsGalleryLockScreen(board: board, now: now, wallpaper: U3WidgetsGalleryPictures.lockWallpaper)
            case .standby: U3WidgetsGalleryStandby(board: board, now: now)
            }
        }
        .dynamicTypeSize(.large)
        .environment(\.colorScheme, .dark)
        .frame(width: size.width + 60, height: size.height, alignment: .top)
        .scaleEffect(k, anchor: .top)
        .frame(width: (size.width + 60) * k, height: size.height * k, alignment: .top)
    }

    private var home: some View {
        U3WidgetsGalleryPhone {
            VStack(spacing: U3WidgetsGalleryMetric.gap) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: U3WidgetsGalleryMetric.gap) {
                        ForEach(row) { kind in tile(kind) }
                        if row.count == 1, sizes[row[0]] == .small {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1).accessibilityHidden(true)
                        }
                    }
                }
            }
            .animation(reduce ? nil : CheinMotion.push, value: sizes)
            U3WidgetsGalleryIconGrid()
        }
        .frame(maxWidth: .infinity)
    }

    /// Dense packing like the prototype's grid: a medium takes a row; a small joins the first row with one small in it.
    private var rows: [[U3WidgetsGalleryKind]] {
        var rows: [[U3WidgetsGalleryKind]] = []
        for kind in U3WidgetsGalleryKind.allCases {
            if sizes[kind] == .small, let index = rows.firstIndex(where: { $0.count == 1 && sizes[$0[0]] == .small }) {
                rows[index].append(kind)
            } else {
                rows.append([kind])
            }
        }
        return rows
    }

    /// A widget: tap → it lifts and a system menu offers the sizes that exist.
    private func tile(_ kind: U3WidgetsGalleryKind) -> some View {
        let size = sizes[kind] ?? .small
        return Menu {
            Picker(kind.title.text(lang), selection: Binding(get: { sizes[kind] ?? .small }, set: { setSize($0, for: kind) })) {
                ForEach(kind.sizes) { option in
                    Text(option.title.text(lang)).tag(option)
                }
            }
        } label: {
            U3WidgetsGalleryTile(kind: kind, size: size, board: board, now: now)
        }
        .menuStyle(.button)
        .buttonStyle(U3WidgetsGalleryLiftStyle())
        .frame(maxWidth: .infinity)
        .accessibilityLabel(Text(kind.title.text(lang)))
        .accessibilityValue(Text(size.title.text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "选择尺寸", en: "Choose a size").text(lang)))
    }

    private func setSize(_ size: U3WidgetsGallerySize, for kind: U3WidgetsGalleryKind) {
        guard sizes[kind] != size else { return }
        if reduce {
            withAnimation(.easeOut(duration: 0.15)) { sizes[kind] = size }
        } else {
            withAnimation(CheinMotion.push) { sizes[kind] = size }
        }
        sizeChanges += 1
    }

    /// The switch moves the phone; Reduce Motion fades instead of sliding.
    private func go(to index: Int) {
        guard index != page else { return }
        if reduce {
            withAnimation(.easeOut(duration: 0.15)) { pagerOpacity = 0 }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(150))
                page = index
                withAnimation(.easeIn(duration: 0.15)) { pagerOpacity = 1 }
            }
        } else {
            withAnimation(CheinMotion.push) { page = index }
        }
    }

    // MARK: Foot

    private var foot: some View {
        VStack(spacing: 10) {
            CheinCapsuleButton(CheinCopy(zh: "怎么添加", en: "How to add").text(lang), haptic: .light) { howTo = true }
            if !signedIn {
                Button {
                    session.open("login")
                } label: {
                    L01Text(CheinCopy(zh: "登录后显示你的进度", en: "Sign in to see your progress"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinSpace.side / 2)
        .background {
            LinearGradient(stops: [.init(color: CheinColor.ground.opacity(0), location: 0), .init(color: CheinColor.ground, location: 0.32)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
    }
}

/// Pictures the page uses (existing assets only).
enum U3WidgetsGalleryPictures {
    /// The drawing uses gameplay/cover-9914401, which the native bundle does not carry; this is the closest bundled cover.
    static let lockWallpaper = "gameplay/cover-9914301.jpg"
}

/// Pressed (menu opening): the widget lifts. Reduce Motion: it brightens instead of growing.
struct U3WidgetsGalleryLiftStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduce ? 1.06 : 1)
            .brightness(configuration.isPressed && reduce ? 0.12 : 0)
            .shadow(color: .black.opacity(configuration.isPressed ? 0.6 : 0), radius: 20, y: 18)
            .animation(reduce ? .easeOut(duration: 0.15) : CheinMotion.pop, value: configuration.isPressed)
    }
}

// MARK: - 怎么添加 sheet

/// iOS does not let an app add a widget itself, so the sheet shows the three steps and closes.
struct U3WidgetsGalleryHowTo: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinNavigationRoot {
            ScrollView {
                VStack(spacing: 0) {
                    step(CheinCopy(zh: "按住桌面空白处", en: "Touch and hold an empty spot"),
                         CheinCopy(zh: "图标会开始抖动", en: "The icons start to jiggle")) { U3WidgetsGalleryJiggle() }
                    step(CheinCopy(zh: "点左上角「编辑」", en: "Tap Edit, top left"),
                         CheinCopy(zh: "再点「添加小组件」", en: "Then tap Add Widget")) { U3WidgetsGalleryEditArt() }
                    step(CheinCopy(zh: "搜索「城瘾」", en: "Search for Chein"),
                         CheinCopy(zh: "选一个样子，点添加", en: "Pick a style, then tap Add")) { U3WidgetsGallerySearchArt() }
                }
                .padding(.top, 10)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CheinCapsuleButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), haptic: .light) { dismiss() }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.side)
            }
            .navigationTitle(CheinCopy(zh: "添加小组件", en: "Add a widget").text(lang))
            .u3WidgetsGalleryInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Label(CheinCopy(zh: "关闭", en: "Close").text(lang), systemImage: "xmark")
                            .labelStyle(.iconOnly)
                    }
                }
            }
            .background { CheinColor.surface.ignoresSafeArea() }
        }
        .presentationDetents([.fraction(0.75), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground(CheinColor.surface)
    }

    private func step<Art: View>(_ title: CheinCopy, _ detail: CheinCopy, @ViewBuilder art: () -> Art) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(detail).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            U3WidgetsGalleryStepArt(content: art())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    func u3WidgetsGalleryInlineTitle() -> some View {
        #if os(iOS)
        return navigationBarTitleDisplayMode(.inline)
        #else
        return self
        #endif
    }
}

/// `.u3-hw .il`: a 104 × 84 drawing at the drawing's scale, enlarged once.
struct U3WidgetsGalleryStepArt<Content: View>: View {
    let content: Content
    var body: some View {
        let k = U3WidgetsGalleryMetric.scale
        ZStack(alignment: .topLeading) { content }
            .frame(width: 104, height: 84, alignment: .topLeading)
            .background(CheinColor.raised)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .dynamicTypeSize(.large)
            .scaleEffect(k, anchor: .topLeading)
            .frame(width: 104 * k, height: 84 * k, alignment: .topLeading)
            .accessibilityHidden(true)
    }
}

/// Step 1: icons that really jiggle (stopped with Reduce Motion).
struct U3WidgetsGalleryJiggle: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var tilt = false
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3), spacing: 9) {
            ForEach(0..<6, id: \.self) { index in
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.3))
                    .aspectRatio(1, contentMode: .fit)
                    .rotationEffect(.degrees(reduce ? 0 : (tilt != index.isMultiple(of: 2) ? 2.5 : -2.5)))
            }
        }
        .padding(12)
        .onAppear {
            guard !reduce else { return }
            withAnimation(.easeInOut(duration: 0.28).repeatForever(autoreverses: true)) { tilt = true }
        }
    }
}

/// Step 2: 编辑 in the top-left corner, then 添加小组件.
struct U3WidgetsGalleryEditArt: View {
    @Environment(\.cheinLang) private var lang
    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(CheinCopy(zh: "编辑", en: "Edit").text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(Color.black)
                .padding(.horizontal, 12)
                .frame(minHeight: 26)
                .background(Color.white, in: Capsule())
                .offset(x: 12, y: 14)
            UnevenRoundedRectangle(topLeadingRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.28))
                .frame(width: 92, height: 50)
                .overlay(alignment: .topLeading) {
                    Text(CheinCopy(zh: "添加小组件", en: "Add Widget").text(lang))
                        .font(.caption2)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 10)
                        .padding(.top, 7)
                }
                .offset(x: 12, y: 46)
        }
    }
}

/// Step 3: the widget search for 城瘾 and one small widget.
struct U3WidgetsGallerySearchArt: View {
    @Environment(\.cheinLang) private var lang
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass").font(.caption2)
                Text(CheinCopy(zh: "城瘾", en: "Chein").text(lang)).font(.chein(.caption))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 8)
            .frame(minHeight: 26)
            .background(Color.white.opacity(0.28), in: Capsule())
            VStack(alignment: .leading, spacing: 0) {
                Text(CheinCopy(zh: "上海", en: "Shanghai").text(lang)).font(.caption2).foregroundStyle(U3WidgetsGalleryInk.label)
                Text(verbatim: "17.4%").font(.chein(.subhead, weight: .bold)).monospacedDigit().foregroundStyle(Color.white)
            }
            .padding(7)
            .frame(width: 52, height: 52, alignment: .topLeading)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
    }
}

// MARK: - Previews (samples)

private struct U3WidgetsGalleryPreview: View {
    let state: String
    var body: some View {
        U3WidgetsGalleryPage(state: state)
            .environmentObject(L01Session())
            .environment(\.colorScheme, .dark)
    }
}

#Preview("小组件 · normal") { U3WidgetsGalleryPreview(state: "normal") }
#Preview("小组件 · lock") { U3WidgetsGalleryPreview(state: "lock") }
#Preview("小组件 · standby") { U3WidgetsGalleryPreview(state: "standby") }
#Preview("小组件 · how-to") { U3WidgetsGalleryPreview(state: "how-to") }
#Preview("小组件 · no-data") { U3WidgetsGalleryPreview(state: "no-data") }
#Preview("小组件 · signed-out") { U3WidgetsGalleryPreview(state: "signed-out") }
#Preview("小组件 · en, AX5") {
    U3WidgetsGalleryPreview(state: "normal")
        .environment(\.cheinLang, .en)
        .dynamicTypeSize(.accessibility5)
}
