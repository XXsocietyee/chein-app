import SwiftUI
import CheinRoute
import CheinDesign

// ui-1 lane fog-memory (design/ui1-1222 · ui1-play phone B2 「以前走亮的地方」).
// The walk map's layers button and its 地图图层 sheet: one card of two switches, 迷雾 (display only, recording goes on) and
// 已点亮的区域 (earlier walks' tiles, drawn one step darker than today's walk by the app's map surface).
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
    static let earlier = CheinCopy(zh: "已点亮的区域", en: "Places you've lit")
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

/// 地图图层: the city map's layers sheet (proto roam.js `layers:`): title in the bar, one card (`.group`) of plain switch
/// rows, then the footer 关掉迷雾就能看到整座城 under the card. The HTML lists 迷雾, 据点, 街区名, 路线; the live walk
/// map (`App/CheinDataL03RoamLiveLive.swift`) reads only 迷雾 and 已点亮的区域, so 据点, 街区名 and 路线 are left out
/// (a switch without effect is not offered) and 已点亮的区域 stays the last row. The sheet is as tall as its content.
struct L03MapDisplaySheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @AppStorage(L03FogDisplay.fogKey) private var fog = true
    @AppStorage(L03FogDisplay.earlierKey) private var earlier = true
    @State private var flips = 0

    var body: some View {
        L03SheetNav {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L03CardGroup {
                    row(L03Text.fog, on: $fog)
                        .accessibilityIdentifier("roam.mapDisplay.fog")
                    L03CardDivider()
                    row(L03FogText.earlier, on: $earlier)
                        .accessibilityIdentifier("roam.mapDisplay.earlier")
                }
                // `.group-foot`: under the card, on the rows' text edge.
                Text(L03Text.fogFoot.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side + CheinSpace.bannerInset)
            }
            .padding(.vertical, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .l03SheetBody(L03Text.layers.text(lang)) { dismiss() }
        }
        .cheinPresentation(.medium)
        .onChange(of: fog) { _, _ in flips += 1 }
        .onChange(of: earlier) { _, _ in flips += 1 }
        .cheinHaptic(.selection, trigger: flips)
    }

    /// One plain row of the card (`.§toggle-row`): the title only; the kit Toggle keeps the switch trait for VoiceOver.
    private func row(_ title: CheinCopy, on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            Text(title.text(lang))
                .font(.chein(.body, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
        }
        .toggleStyle(CheinToggleStyle())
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
#Preview("地图图层") {
    Color.black
        .sheet(isPresented: .constant(true)) { L03MapDisplaySheet() }
}
#endif
