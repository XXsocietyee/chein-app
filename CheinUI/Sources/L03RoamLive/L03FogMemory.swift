import SwiftUI
import CheinRoute
import CheinDesign

// ui-1 lane fog-memory (design/ui1-1222 · ui1-play phone B2 「以前走亮的地方」).
// The walk map's layers button and its 地图显示 sheet: two switches, 迷雾 (display only, recording goes on) and
// 以前走亮的地方 (earlier walks' tiles, drawn one step darker than today's walk by the app's map surface).
// Both switches are stored on this phone only (UserDefaults), never synced or sent.
// This is the personal footprint on the roam map. The city fog game is something else and is not touched here.

/// The two map display switches. The app's walk map surface reads the same keys (`@AppStorage`).
public enum L03FogDisplay {
    /// 迷雾: hides the fog layer only. The walk recorder and the tile reveal keep running.
    public static let fogKey = "l03.mapDisplay.fog"
    /// 以前走亮的地方: earlier walks' tiles under today's walk.
    public static let earlierKey = "l03.mapDisplay.earlier"

    /// A missing key reads as on (design default: both switches on).
    public static func fogOn(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: fogKey) as? Bool ?? true
    }

    public static func earlierOn(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: earlierKey) as? Bool ?? true
    }
}

enum L03FogText {
    static let layers = CheinCopy(zh: "图层", en: "Layers")
    static let title = CheinCopy(zh: "地图显示", en: "Map display")
    static let fog = CheinCopy(zh: "迷雾", en: "Fog")
    static let fogSub = CheinCopy(zh: "关掉也照样记录", en: "Still recording when off")
    static let earlier = CheinCopy(zh: "以前走亮的地方", en: "Places you lit before")
    static let earlierSub = CheinCopy(zh: "来自你的全部漫游", en: "From all your walks")
    static let close = CheinCopy(zh: "关闭", en: "Close")
}

/// The round layers button on the walk map. Opens `L03MapDisplaySheet`.
struct L03FogLayersButton: View {
    @Environment(\.cheinLang) private var lang
    @State private var shown = false

    var body: some View {
        L03GlassButton(symbol: "square.3.layers.3d", label: L03FogText.layers.text(lang)) { shown = true }
            .accessibilityIdentifier("roam.session.layers")
            .sheet(isPresented: $shown) { L03MapDisplaySheet() }
    }
}

/// 地图显示: a system sheet (grabber, Close leading, title in the middle) over one card of two switch rows
/// (proto `zzzzz-fog-memory-1222.js` `.fm-gl` / `.fm-row`: card 16 pt in from the sides, radius 16, rows 12 / 14 pt
/// padding, at least 48 pt, a hairline between them, 15 pt title and a 12 pt grey line).
struct L03MapDisplaySheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @AppStorage(L03FogDisplay.fogKey) private var fog = true
    @AppStorage(L03FogDisplay.earlierKey) private var earlier = true
    @State private var flips = 0

    var body: some View {
        L03SheetNav {
            ScrollView {
                L03CardGroup {
                    row(L03FogText.fog, L03FogText.fogSub, on: $fog)
                        .accessibilityIdentifier("roam.mapDisplay.fog")
                    L03CardDivider()
                    row(L03FogText.earlier, L03FogText.earlierSub, on: $earlier)
                        .accessibilityIdentifier("roam.mapDisplay.earlier")
                }
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(CheinColor.sheet.ignoresSafeArea())
            .navigationTitle(L03FogText.title.text(lang))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { closeButton }
            }
        }
        .cheinPresentation(.medium)
        .onChange(of: fog) { _, _ in flips += 1 }
        .onChange(of: earlier) { _, _ in flips += 1 }
        .cheinHaptic(.selection, trigger: flips)
    }

    @ViewBuilder private var closeButton: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close) { dismiss() }
        } else {
            Button(L03FogText.close.text(lang)) { dismiss() }
                .foregroundStyle(CheinColor.textPrimary)
        }
    }

    /// Title and a one-line note; the system Toggle reads both to VoiceOver and keeps the switch trait.
    private func row(_ title: CheinCopy, _ note: CheinCopy, on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(note.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .toggleStyle(.chein)
        .modifier(L03CardRow())
    }
}

/// `.fm-gl`: one rounded card (radius 16, raised fill) 16 pt in from the sheet's sides. Shared by the walk's sheets.
struct L03CardGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// `.fm-row`: 12 pt top and bottom, 14 pt sides, at least 48 pt tall.
struct L03CardRow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.vertical, CheinRadius.s)
            .padding(.horizontal, CheinSpace.bannerInset)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight - 10, alignment: .leading)
    }
}

/// `.fm-row + .fm-row`: the hairline between two rows.
struct L03CardDivider: View {
    var body: some View {
        Rectangle()
            .fill(CheinColor.separator)
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("地图显示") {
    Color.black
        .sheet(isPresented: .constant(true)) { L03MapDisplaySheet() }
}
#endif
