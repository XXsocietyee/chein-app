#if canImport(UIKit)
import ImageIO
import SwiftUI
import UIKit

/// 取图：先看手机里有没有，没有再下载，解码都在后台。写法和 SRPetLoader 一样，多一步：只解到要画的大小。
enum SRPetArtLoader {
    private static let folder: URL? = {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let at = caches.appendingPathComponent("story-run-pet-art", isDirectory: true)
        try? FileManager.default.createDirectory(at: at, withIntermediateDirectories: true)
        return at
    }()
    /// 前缀也写进名字里：换了一批图，旧的不会被当成新的。
    private static func file(_ url: URL) -> URL? { folder?.appendingPathComponent(url.path.split(separator: "/").suffix(3).joined(separator: "-")) }

    static func image(_ url: URL, detail: SRPetArtDetail) async -> CGImage? {
        await Task.detached(priority: .userInitiated) {
            if let file = file(url), let data = try? Data(contentsOf: file) {
                if let image = decode(data, detail) { return image }
                try? FileManager.default.removeItem(at: file)   // 存坏了，重新下
            }
            guard let data = await download(url), let image = decode(data, detail) else { return nil }
            if let file = file(url) { try? data.write(to: file, options: .atomic) }
            return image
        }.value
    }
    /// 提前下好不解码：要用的时候不等网络，也不占内存。
    static func warm(_ url: URL) async {
        await Task.detached(priority: .utility) {
            guard let file = file(url), !FileManager.default.fileExists(atPath: file.path), let data = await download(url), decode(data, .quarter) != nil else { return }
            try? data.write(to: file, options: .atomic)
        }.value
    }
    /// 只存到手机里，不解图：台上有东西在动时也能叫。返回手机里有没有。
    static func keep(_ url: URL) async -> Bool {
        await Task.detached(priority: .utility) {
            guard let file = file(url) else { return false }
            if FileManager.default.fileExists(atPath: file.path) { return true }
            guard let data = await download(url), SRScenePictures.isWhole(data) else { return false }
            return (try? data.write(to: file, options: .atomic)) != nil
        }.value
    }
    private static func download(_ url: URL) async -> Data? {
        guard let (data, response) = try? await URLSession.shared.data(from: url), (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
    private static func decode(_ data: Data, _ detail: SRPetArtDetail) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetStatus(source) == .statusComplete else { return nil }
        if detail != .full, let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let w = info[kCGImagePropertyPixelWidth] as? Int, let h = info[kCGImagePropertyPixelHeight] as? Int {
            // 细长的层（指针、绳子）再缩就没了，最长边留 48。
            let long = max(min(48, max(w, h)), max(w, h) / detail.rawValue)
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: long]
            if let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) { return small }
        }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}

/// 一屏里用到的图。画的时候问它要，没有就去取，取到了叫画面重画一次；取不到就一直不画，流程照走。
@MainActor final class SRPetArtStore: ObservableObject {
    struct Picture { var image: Image, ratio: Double, detail: SRPetArtDetail }

    let look: DGLook, lighting: SRPetArtSource.Lighting
    /// 又到了几张。
    @Published private(set) var arrived = 0
    private var pictures: [String: Picture] = [:], cache = SRPetArtCache(), frame = 0
    private var loads: [String: (detail: SRPetArtDetail, task: Task<Void, Never>)] = [:], warming: Task<Void, Never>?
    /// 连着几次都取不到：歇到这个时候再试，不一直占着网。
    private var resting: [String: Date] = [:]
    private var memory: NSObjectProtocol?

    init(look: DGLook) {
        self.look = look; lighting = SRPetArtSource.lighting(look)
        memory = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.trim() }
        }
    }
    deinit { if let memory { NotificationCenter.default.removeObserver(memory) }; warming?.cancel(); loads.values.forEach { $0.task.cancel() } }

    /// 这几样马上要用（零件、纸、球、饼干），先下到手机里。
    func warm(_ codes: [String]) {
        warming?.cancel()
        let urls = codes.flatMap { SRPetArtSource.files($0) }.compactMap { SRPetArtSource.url($0, lighting) }
        warming = Task { for url in urls where !Task.isCancelled { await SRPetArtLoader.warm(url) } }
    }
    /// 一帧开始画以前叫一次。哪几张正在用、哪几张能放，靠它数。
    func beginFrame() { frame &+= 1 }

    /// 只问到没到，不去取。
    func has(_ file: String) -> Bool { pictures[file] != nil }
    /// 要一张图。走近了要更清楚的，旧的先顶着，新的到了再换。
    func picture(_ file: String, detail: SRPetArtDetail) -> Picture? {
        let now = pictures[file]
        if now != nil { cache.use(file, frame: frame) }
        if now.map({ $0.detail < detail }) ?? true { load(file, detail) }
        return now
    }
    /// 会动的层先不画也要先取，免得按下去那一刻灯才开始下。
    func prepare(_ code: String, detail: SRPetArtDetail) {
        guard let n = SRPetArtSource.names[code] else { return }
        for file in n.layers { _ = picture(file, detail: detail) }
    }
    /// 离开这一屏：全部放掉，没下完的不下了。
    func close() {
        warming?.cancel(); warming = nil
        loads.values.forEach { $0.task.cancel() }
        loads = [:]; pictures = [:]; resting = [:]; cache.clear()
    }

    private func load(_ file: String, _ detail: SRPetArtDetail) {
        if let going = loads[file] {
            guard going.detail < detail else { return }
            going.task.cancel()
        }
        if let until = resting[file] { guard until < .now else { return }; resting[file] = nil }
        guard let url = SRPetArtSource.url(file, lighting) else { return }
        let task = Task { [weak self] in
            for wait in [0, 1, 3, 8, 20] {
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                guard !Task.isCancelled else { return }
                let image = await SRPetArtLoader.image(url, detail: detail)
                guard let self, !Task.isCancelled else { return }
                if let image { self.keep(file, image, detail); return }
            }
            guard let self, !Task.isCancelled else { return }
            self.loads[file] = nil; self.resting[file] = Date.now.addingTimeInterval(60)
        }
        loads[file] = (detail, task)
    }
    private func keep(_ file: String, _ image: CGImage, _ detail: SRPetArtDetail) {
        loads[file] = nil
        guard image.width > 0, image.height > 0 else { return }
        pictures[file] = Picture(image: Image(decorative: image, scale: 1), ratio: Double(image.width) / Double(image.height), detail: detail)
        for old in cache.add(file, bytes: image.bytesPerRow * image.height, frame: frame) { pictures[old] = nil }
        arrived += 1
    }
    private func trim() { for old in cache.trim(frame: frame) { pictures[old] = nil } }
}
#endif
