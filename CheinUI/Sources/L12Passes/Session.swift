import CheinRoute
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

final class L12Session: ObservableObject {
    @Published var path: [L12Destination] = []
    @Published var topic: L12Destination?
    @Published var toast: String?
    @Published var toastTick = 0
    @Published var toastHaptic: CheinHaptic = .success
    @Published var points = 320
    @Published var membershipActive = false
    @Published var plan = "MONTH"
    @Published var agreed = false
    @Published var forGift = false
    @Published var giftRevoked = false
    @Published var clipboard = ""
    @Published private(set) var lastLink = ""

    func report(_ message: CheinCopy, lang: CheinLang, haptic: CheinHaptic) {
        toastHaptic = haptic
        toast = message.text(lang)
        toastTick += 1
    }

    /// Writes `text` to the system pasteboard (and `clipboard`, which previews read): a copied message comes after this.
    func copy(_ text: String) {
        clipboard = text
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }

    /// Support sheet phone row, where the device cannot place the call: the number goes on the clipboard.
    @MainActor func supportCallFailed(lang: CheinLang) {
        clipboard = L12Data.supportDial
        #if canImport(UIKit)
        UIPasteboard.general.string = L12Data.supportDial
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(L12Data.supportDial, forType: .string)
        #endif
        report(L12Copy.callUnavailable, lang: lang, haptic: .warning)
    }

    func open(_ pageID: String, state: String = "normal", params: [String: String] = [:]) {
        let id = CheinLink.to(pageID)
        lastLink = id
        let destination = L12Destination(pageID: id, state: state, params: params)
        // Topic detail owns its own NavigationStack. Keep it outside the passes stack.
        if id == "topic-detail", CheinRoute.canOpen(id) {
            topic = destination
        } else {
            path.append(destination)
        }
    }

    /// Live: the app's deferred sign-in. Previews keep the prototype's login page.
    @MainActor func signIn() {
        if let data = L12Live.data {
            data.requestSignIn()
        } else {
            open(CheinLink.to("login"))
        }
    }

    func back() {
        guard !path.isEmpty else { CheinRoute.exitRoute(); return }
        path.removeLast()
        if let id = path.last?.pageID {
            lastLink = CheinLink.to(id)
        }
    }

    func share(_ action: L12ShareAction, lang: CheinLang) {
        if action.copiesLink {
            guard let link = L12Data.shareURL else { return }
            copy(link)
        }
        report(action.outcome, lang: lang, haptic: .success)
    }

    func dismissToast() async {
        let tick = toastTick
        try? await Task.sleep(nanoseconds: 1_600_000_000)
        guard !Task.isCancelled, tick == toastTick else { return }
        toast = nil
    }
}
