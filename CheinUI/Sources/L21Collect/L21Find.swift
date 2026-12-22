import CheinDesign
import CheinRoute
import SwiftUI

// sc-find — full-screen cover. Drawn again in ui2-1222 (handoff/ui2-1222/r4-phones.html #fd): the page lives in
// L21ShopViews.swift (views), L21ShopFlow.swift (states and rules), L21ShopData.swift (the server) and
// L21ShopReality.swift (camera, AR and the stand). This type keeps the page id, the route params and the cover.

struct L21FindPage: View {
    let initial: String
    let itemID: String?
    let isRoot: Bool

    init(initial: String, itemID: String? = nil, isRoot: Bool = false) {
        self.initial = initial
        self.itemID = itemID
        self.isRoot = isRoot
    }

    var body: some View {
        L21ShopFindScreen(initial: initial, itemID: itemID, isRoot: isRoot)
    }
}

#if DEBUG
private struct L21FindPreview: View {
    let state: String
    var body: some View { L21FindPage(initial: state).environmentObject(L21Nav()) }
}

#Preview("sc-find coaching") { L21FindPreview(state: "coaching") }
#Preview("sc-find low-light") { L21FindPreview(state: "low-light") }
#Preview("sc-find placed") { L21FindPreview(state: "placed") }
#Preview("sc-find object") { L21FindPreview(state: "object") }
#Preview("sc-find consent") { L21FindPreview(state: "consent") }
#Preview("sc-find collected") { L21FindPreview(state: "collected") }
#Preview("sc-find hidden") { L21FindPreview(state: "hidden") }
#Preview("sc-find already") { L21FindPreview(state: "already") }
#Preview("sc-find not-here") { L21FindPreview(state: "not-here") }
#Preview("sc-find ended") { L21FindPreview(state: "ended") }
#Preview("sc-find code") { L21FindPreview(state: "code") }
#Preview("sc-find wrong-code") { L21FindPreview(state: "wrong-code") }
#Preview("sc-find no-location") { L21FindPreview(state: "no-location") }
#Preview("sc-find too-dark") { L21FindPreview(state: "too-dark") }
#Preview("sc-find no-camera") { L21FindPreview(state: "no-camera") }
#Preview("sc-find no-ar") { L21FindPreview(state: "no-ar") }
#Preview("sc-find offline") { L21FindPreview(state: "offline") }
#Preview("sc-find not-open") { L21FindPreview(state: "not-open") }
#Preview("sc-find loading") { L21FindPreview(state: "loading") }
#endif
