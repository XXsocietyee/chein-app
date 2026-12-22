import Foundation

/// Third-party files bundled unchanged under `assets/vendor`, each next to its licence
/// (`vendor/three/three.min.js` is three.js r128, MIT).
public enum CheinVendorFile {
    public static func url(_ path: String) -> URL? {
        if let url = Bundle.module.resourceURL?.appendingPathComponent("assets/" + path),
           FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        return Bundle.module.url(forResource: path, withExtension: nil, subdirectory: "assets")
    }

    public static func text(_ path: String) -> String? {
        guard let url = url(path), let data = try? Data(contentsOf: url) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
