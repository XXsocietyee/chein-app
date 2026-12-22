import CheinDesign
import CheinRoute
import SwiftUI

// sc-make — the shop makes one (ui2 round 4, handoff/ui2-1222/r4-phones.html #mk; HTML
// proto/pages/scan-collectible/zzzzz-sc-make.js). The flow, its texts and its data live in the `L21Studio*` files:
// walk around it (Object Capture, dark) → two sentences (light) → on the counter (light). This page keeps its id,
// its public entry (`L21Page` → `L21MakePage(initial:isRoot:)`), its params and its full-screen cover; "normal" now
// means "open where the server says" (a draft, in review, on the counter …) instead of the old intro.

struct L21MakePage: View {
    let initial: String
    let isRoot: Bool

    init(initial: String, isRoot: Bool = false) {
        self.initial = initial
        self.isRoot = isRoot
    }

    var body: some View {
        L21StudioPage(initial: initial, isRoot: isRoot)
    }
}

#if DEBUG
private struct L21MakePreview: View {
    let state: String
    var body: some View { L21MakePage(initial: state).environmentObject(L21Nav()) }
}

#Preview("sc-make intro") { L21MakePreview(state: "intro") }
#Preview("sc-make no-lidar") { L21MakePreview(state: "no-lidar") }
#Preview("sc-make ready") { L21MakePreview(state: "ready") }
#Preview("sc-make capturing") { L21MakePreview(state: "capturing") }
#Preview("sc-make low-light") { L21MakePreview(state: "low-light") }
#Preview("sc-make flip") { L21MakePreview(state: "flip") }
#Preview("sc-make processing") { L21MakePreview(state: "processing") }
#Preview("sc-make process-error") { L21MakePreview(state: "process-error") }
#Preview("sc-make import") { L21MakePreview(state: "import") }
#Preview("sc-make heavy") { L21MakePreview(state: "heavy") }
#Preview("sc-make blocked") { L21MakePreview(state: "blocked") }
#Preview("sc-make details") { L21MakePreview(state: "details") }
#Preview("sc-make rejected") { L21MakePreview(state: "rejected") }
#Preview("sc-make preview") { L21MakePreview(state: "preview") }
#Preview("sc-make submitted") { L21MakePreview(state: "submitted") }
#Preview("sc-make counter") { L21MakePreview(state: "counter") }
#Preview("sc-make paused") { L21MakePreview(state: "paused") }
#Preview("sc-make retired") { L21MakePreview(state: "retired") }
#Preview("sc-make not-open") { L21MakePreview(state: "not-open") }
#Preview("sc-make loading") { L21MakePreview(state: "loading") }
#Preview("sc-make signed-out") { L21MakePreview(state: "signed-out") }
#Preview("sc-make no-permission") { L21MakePreview(state: "no-permission") }
#Preview("sc-make f-empty") { L21MakePreview(state: "f-empty") }
#Preview("sc-make f-focused") { L21MakePreview(state: "f-focused") }
#Preview("sc-make f-filled") { L21MakePreview(state: "f-filled") }
#Preview("sc-make f-error") { L21MakePreview(state: "f-error") }
#Preview("sc-make f-loading") { L21MakePreview(state: "f-loading") }
#endif
