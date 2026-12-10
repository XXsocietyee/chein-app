import SwiftUI

/// Where a `DiscoverLiquidForm` sits.
enum DiscoverLiquidFormGround {
    /// Player domain: the Liquid Dark black canvas with one ambient glow (`cyLiquidCanvas`).
    case canvas
    /// Creator / editor domain: the page colour of the forced scheme (light creator, dark player).
    case page
}

/// Liquid Dark grouped form for the discover lane (std-refs 12-10 "no default iOS Form", v3 §6).
/// Rows sit in big-radius grouped cards on the canvas, spacing separates rows (no hairlines inside cards),
/// 56 pt minimum rows and the system grouped spacing between groups. It is still a SwiftUI `Form`, so rows, pickers, toggles,
/// focus and keyboard behave exactly as before; only the surface changes.
struct DiscoverLiquidForm<Content: View>: View {
    private let ground: DiscoverLiquidFormGround
    private let content: Content

    init(ground: DiscoverLiquidFormGround = .page, @ViewBuilder content: () -> Content) {
        self.ground = ground
        self.content = content()
    }

    @ViewBuilder
    var body: some View {
        if ground == .canvas {
            surface.cyLiquidCanvas()
        } else {
            surface.cyPageBackground()
        }
    }

    private var surface: some View {
        Form {
            content
                .listRowSeparator(.hidden)
                .listSectionSeparator(.hidden)
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 56)
        .toggleStyle(CYNativeSwitchToggleStyle())
    }
}
