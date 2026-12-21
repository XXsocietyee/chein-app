import CheinDesign
import SwiftUI

/// 漫游 · walking map (`xcx-roam-root.js` `mapScreen`). Placeholder — being built.
struct L01RoamMapScreen: View {
    let state: String

    var body: some View {
        CheinColor.settingsGround
            .ignoresSafeArea()
            .modifier(L01RoamMapOverlays(state: state))
    }
}
