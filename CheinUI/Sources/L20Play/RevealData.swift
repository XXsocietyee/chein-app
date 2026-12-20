import CheinDesign
import CheinRoute
import Foundation

// 显形 (scan · reveal) for a station: the creator's settings (station-reveal) and the player's AR view (ar-reveal).
// Proto topic-template/ar-3d.js + zzz-r2-1219f-b.js (R2 rebuild) + zzzzz-forms-1219g/10-forms.js (f-* import form);
// mini-program pages/publish/temp scanArModes and pages/playkit/components/playkit-scan/ar-gate.js.

/// `scanArModes`: NONE 不开 / PLANE 放在地上 / MARKER 认一张图.
public enum L20RevealMode: String, Sendable, CaseIterable {
    case none = "NONE"
    case plane = "PLANE"
    case marker = "MARKER"

    var label: CheinCopy {
        switch self {
        case .none: L20Copy.both("不开", "Off")
        case .plane: L20Copy.both("放在地上", "On the ground")
        case .marker: L20Copy.both("认一张图", "On a picture")
        }
    }

    var sub: CheinCopy {
        switch self {
        case .none: L20Copy.both("镜头上叠一张图", "A picture over the camera")
        case .plane: L20Copy.both("识别地面，点一下放下", "Finds the floor; tap to place")
        case .marker: L20Copy.both("认出实物照片，贴着长出来", "Grows from a photo of the object")
        }
    }
}

/// Media review (`pages/privacy` media list): 待审核 / 已通过 / 未通过.
public enum L20RevealReview: String, Sendable {
    case hold = "HOLD"
    case approved = "APPROVED"
    case rejected = "REJECTED"
}

public struct L20RevealModel: Sendable, Hashable {
    public var name: String
    public var size: String
    public var faces: String
    public var texture: String
    public var convertedFromUSDZ: Bool
    public var heavy: Bool
    public var review: L20RevealReview
    public var reason: String?
    /// Local or approved-host URL of a USDZ RealityKit can load; nil shows the stand-up card.
    public var fileURL: URL?

    public init(name: String, size: String, faces: String, texture: String, convertedFromUSDZ: Bool = false, heavy: Bool = false, review: L20RevealReview = .hold, reason: String? = nil, fileURL: URL? = nil) {
        self.name = name
        self.size = size
        self.faces = faces
        self.texture = texture
        self.convertedFromUSDZ = convertedFromUSDZ
        self.heavy = heavy
        self.review = review
        self.reason = reason
        self.fileURL = fileURL
    }
}

public struct L20RevealConfig: Sendable, Hashable {
    public var stationNumber: Int
    public var stationName: String
    public var mode: L20RevealMode
    /// 图片宽度 (%), 20–100.
    public var width: Int
    public var points: Int
    public var pictureURL: URL?
    public var markerURL: URL?
    public var model: L20RevealModel?
    /// The line the player sees once it appears (reply bubble).
    public var reply: String

    public init(stationNumber: Int, stationName: String, mode: L20RevealMode, width: Int = 60, points: Int = 20, pictureURL: URL? = nil, markerURL: URL? = nil, model: L20RevealModel? = nil, reply: String = "") {
        self.stationNumber = stationNumber
        self.stationName = stationName
        self.mode = mode
        self.width = width
        self.points = points
        self.pictureURL = pictureURL
        self.markerURL = markerURL
        self.model = model
        self.reply = reply
    }
}

/// Registered by the app once the template-node and media routes back this page in CheinUI
/// (the App's own TemplateScanAR editor reads them today). Without it, live builds show the unavailable state.
@MainActor public protocol L20RevealData: AnyObject {
    func revealConfig(params: [String: String]) async -> CheinLoad<L20RevealConfig>
    func revealSave(_ config: L20RevealConfig, params: [String: String]) async -> Bool
    /// Uploads a picked GLB / USDZ (privacy gate already agreed); the result is in review.
    func revealUpload(file: URL, params: [String: String]) async -> CheinLoad<L20RevealModel>
}

@MainActor enum L20RevealSource {
    static var data: L20RevealData? { CheinData.resolve(L20RevealData.self) }
    static func source(_ page: String) -> CheinSource<L20RevealData> { CheinData.source(L20RevealData.self, page: page) }
}

/// The prototype's 第 3 站 · 外滩信号塔 — DEBUG / previews only.
enum L20RevealSample {
    static func config(for state: String) -> L20RevealConfig {
        var mode: L20RevealMode = .plane
        var model: L20RevealModel?
        let glb = L20RevealModel(name: "xinhao-lantern.glb", size: "6.4 MB", faces: "4.8 万", texture: "2048²")
        switch state {
        case "off": mode = .none
        case "marker": mode = .marker
        case "review": model = glb
        case "usdz": model = L20RevealModel(name: "xinhao-lantern.usdz", size: "7.1 MB", faces: "5.2 万", texture: "2048²", convertedFromUSDZ: true)
        case "heavy": model = L20RevealModel(name: "stone-lion.glb", size: "9.6 MB", faces: "18.2 万", texture: "4096²", heavy: true)
        case "approved":
            mode = .marker
            model = L20RevealModel(name: glb.name, size: glb.size, faces: glb.faces, texture: glb.texture, review: .approved)
        case "rejected":
            model = L20RevealModel(name: glb.name, size: glb.size, faces: glb.faces, texture: glb.texture, review: .rejected, reason: "像是 AI 生成的模型")
        default: break
        }
        return L20RevealConfig(
            stationNumber: 3, stationName: "外滩信号塔", mode: mode, model: model,
            reply: "欢迎来到外滩信号塔。这盏灯 1907 年就挂在这里，给进港的船报时。"
        )
    }

    static let picture = "fe-night.jpg"
    static let marker = "shanghai-slice.jpg"
    static let camera = "city-camera.jpg"
}
