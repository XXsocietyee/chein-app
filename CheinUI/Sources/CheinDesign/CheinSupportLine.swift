import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// The operator's support line, as published in the privacy policy and terms (Shanghai Chengyin Technology Co., Ltd.).
public enum CheinSupportLine {
    public static let digits = "15229020419"
    public static let display = "152 2902 0419"

    /// Opens the system call prompt; `failed` runs where the device cannot place the call.
    @MainActor
    public static func call(failed: @escaping @MainActor () -> Void) {
        #if canImport(UIKit)
        guard let url = URL(string: "tel://" + digits) else { failed(); return }
        UIApplication.shared.open(url) { opened in
            if !opened { Task { @MainActor in failed() } }
        }
        #else
        failed()
        #endif
    }
}
