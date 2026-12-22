import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 添加小组件 (widget-howto) · u3b 12-22
//
// Hand-off: handoff/u3b/widget-howto.md + .html (branch proto/u3-spec-1222); prototype:
// proto/pages/zzzzzz-u3/widget-howto.js. It replaces the in-app widget gallery (`widgets-gallery`): Apple asks apps not
// to copy their widgets inside the app, so there are no phone previews any more, only how to add the real widget.
//
// A system sheet presented from 设置 (row 添加小组件, owned by the settings lead: see the PR's Shared entries).
// ✕ at the leading edge (.cancellationAction) · 添加小组件 · three steps, each one line, one grey line and one small
// picture · 知道了. Medium detent, large on drag; the steps scroll at large text sizes while 知道了 stays pinned.
// Motion: the small icons of step 1 jiggle; under Reduce Motion they stand still. No sound.
//
// It lives in L15Account (not L01Frame, which owned the gallery) because 设置 presents it and L15Account cannot import
// L01Frame. Nothing here reads data: the sheet is the same for every account and state.

extension View {
    /// Presents 添加小组件 as a system sheet. 设置 owns the row and the flag.
    public func u3WidgetHowtoSheet(isPresented: Binding<Bool>) -> some View {
        sheet(isPresented: isPresented) {
            U3WidgetHowtoSheet()
                .cheinOwnsNavigation()
        }
    }
}

/// The sheet's content (also usable inside any other system presentation).
public struct U3WidgetHowtoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    public init() {}

    public var body: some View {
        CheinNavigationRoot {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(U3WidgetHowtoStep.allCases) { step in
                        U3WidgetHowtoRow(step: step)
                    }
                }
                .padding(.top, 10)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CheinCapsuleButton(U3WidgetHowtoCopy.done.text(lang), haptic: .light) { dismiss() }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .background(CheinColor.surface)
            }
            .navigationTitle(U3WidgetHowtoCopy.title.text(lang))
            .u3WidgetHowtoInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Label(U3WidgetHowtoCopy.close.text(lang), systemImage: "xmark")
                            .labelStyle(.iconOnly)
                    }
                }
            }
            .background { CheinColor.surface.ignoresSafeArea() }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground(CheinColor.surface)
    }
}

enum U3WidgetHowtoCopy {
    static let title = CheinCopy(zh: "添加小组件", en: "Add a widget")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let done = CheinCopy(zh: "知道了", en: "Got it")
}

/// The three steps, in the drawing's order and words.
enum U3WidgetHowtoStep: Int, CaseIterable, Identifiable {
    case hold
    case edit
    case search

    var id: Int { rawValue }

    var title: CheinCopy {
        switch self {
        case .hold: CheinCopy(zh: "按住桌面空白处", en: "Touch and hold an empty spot")
        case .edit: CheinCopy(zh: "点左上角「编辑」", en: "Tap Edit, top left")
        case .search: CheinCopy(zh: "搜索「城瘾」", en: "Search for Chein")
        }
    }

    var detail: CheinCopy {
        switch self {
        case .hold: CheinCopy(zh: "图标会开始抖动", en: "The icons start to jiggle")
        case .edit: CheinCopy(zh: "再点「添加小组件」", en: "Then tap Add Widget")
        case .search: CheinCopy(zh: "选一个样子，点添加", en: "Pick a style, tap Add Widget")
        }
    }
}

/// `.u3-hw`: text on the leading side, the small picture on the trailing side. At accessibility sizes the picture
/// moves under the text so the words keep the full width.
struct U3WidgetHowtoRow: View {
    let step: U3WidgetHowtoStep
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(step.detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            U3WidgetHowtoArt(step: step)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

/// `.u3-hw .il`: a 104 × 84 picture. It is decoration (the two lines say everything), so VoiceOver skips it and its
/// words keep the drawing's size at every text size.
struct U3WidgetHowtoArt: View {
    let step: U3WidgetHowtoStep

    var body: some View {
        ZStack(alignment: .topLeading) {
            switch step {
            case .hold: U3WidgetHowtoJiggle()
            case .edit: U3WidgetHowtoEditArt()
            case .search: U3WidgetHowtoSearchArt()
            }
        }
        .frame(width: 104, height: 84, alignment: .topLeading)
        .background(CheinColor.raised)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }
}

/// Step 1: six icons that jiggle like the Home Screen in edit mode; still under Reduce Motion.
struct U3WidgetHowtoJiggle: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var tilt = false

    var body: some View {
        Grid(horizontalSpacing: 9, verticalSpacing: 9) {
            ForEach(0..<2, id: \.self) { row in
                GridRow {
                    ForEach(0..<3, id: \.self) { column in
                        icon(row * 3 + column)
                    }
                }
            }
        }
        .padding(12)
        .onAppear { if !reduce { start() } }
        .onChange(of: reduce) { _, reduced in
            if reduced {
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) { tilt = false }
            } else {
                start()
            }
        }
    }

    private func icon(_ index: Int) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.white.opacity(0.3))
            .aspectRatio(1, contentMode: .fit)
            .rotationEffect(.degrees(reduce ? 0 : (tilt != index.isMultiple(of: 2) ? 2.5 : -2.5)))
    }

    private func start() {
        withAnimation(.easeInOut(duration: 0.28).repeatForever(autoreverses: true)) { tilt = true }
    }
}

/// Step 2: 编辑 in the top-left corner, then the 添加小组件 panel.
struct U3WidgetHowtoEditArt: View {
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
                .fill(Color.white.opacity(0.2))
                .frame(width: 92, height: 50)
                .overlay(alignment: .topLeading) {
                    Text(CheinCopy(zh: "添加小组件", en: "Add Widget").text(lang))
                        .font(.caption2)
                        .lineLimit(1)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 10)
                        .padding(.top, 7)
                }
                .offset(x: 12, y: 46)
        }
    }
}

/// Step 3: the widget search with 城瘾 typed in, and one small widget (cut off by the picture's edge, as drawn).
struct U3WidgetHowtoSearchArt: View {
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
            .background(Color.white.opacity(0.2), in: Capsule())
            VStack(alignment: .leading, spacing: 0) {
                Text(CheinCopy(zh: "上海", en: "Shanghai").text(lang))
                    .font(.caption2)
                    .foregroundStyle(Color.white.opacity(0.68))
                Text(verbatim: "17.4%")
                    .font(.chein(.subhead, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
            }
            .padding(7)
            .frame(width: 52, height: 52, alignment: .topLeading)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
    }
}

private extension View {
    func u3WidgetHowtoInlineTitle() -> some View {
        #if os(iOS)
        return navigationBarTitleDisplayMode(.inline)
        #else
        return self
        #endif
    }
}

// MARK: - Previews

private struct U3WidgetHowtoPreviewHost: View {
    @State private var shown = true
    var body: some View {
        Color.black
            .ignoresSafeArea()
            .u3WidgetHowtoSheet(isPresented: $shown)
    }
}

#Preview("添加小组件 · normal") { U3WidgetHowtoPreviewHost() }
#Preview("添加小组件 · en") {
    U3WidgetHowtoPreviewHost()
        .environment(\.cheinLang, .en)
}
#Preview("添加小组件 · AX5") {
    U3WidgetHowtoSheet()
        .dynamicTypeSize(.accessibility5)
        .environment(\.colorScheme, .dark)
}
