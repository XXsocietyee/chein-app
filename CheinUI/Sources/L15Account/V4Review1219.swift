import Foundation

/// Debug flag `v4Review1219` (initiative B, 12-19). Signature-moment screens stay
/// behind this gate and never ship in Release.
public enum V4Review1219 {
    public static let name = "v4Review1219"

    public static var isEnabled: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--v4Review1219-off") { return false }
        if args.contains("--v4Review1219") { return true }
        if let stored = UserDefaults.standard.object(forKey: name) as? Bool { return stored }
        return true
        #else
        return false
        #endif
    }

    /// Lets the isolated moments screens follow Light / Dark for review captures.
    public static var followsSystemAppearance: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("--v4-follow-appearance")
        #else
        false
        #endif
    }
}
