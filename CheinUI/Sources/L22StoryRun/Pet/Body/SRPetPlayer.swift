import CheinAssets
import ImageIO
import SwiftUI

/// 取图：先看手机里有没有，没有再下载，解码都在后台。同一个地址的图永远不变，所以存下来就一直用。
enum SRPetLoader {
    private static let folder: URL? = {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let at = caches.appendingPathComponent("story-run-pet", isDirectory: true)
        try? FileManager.default.createDirectory(at: at, withIntermediateDirectories: true)
        return at
    }()
    private static func file(_ url: URL) -> URL? { folder?.appendingPathComponent(url.path.split(separator: "/").suffix(3).joined(separator: "-")) }

    static func image(_ url: URL) async -> CGImage? {
        await Task.detached(priority: .userInitiated) {
            if let file = file(url), let data = try? Data(contentsOf: file) {
                if let image = decode(data) { return image }
                try? FileManager.default.removeItem(at: file)   // 存坏了，重新下
            }
            guard let data = await download(url), let image = decode(data) else { return nil }
            if let file = file(url) { try? data.write(to: file, options: .atomic) }
            return image
        }.value
    }
    /// 提前下好不解码：要用的时候不等网络，也不占内存。
    static func warm(_ url: URL) async {
        await Task.detached(priority: .utility) {
            guard let file = file(url), !FileManager.default.fileExists(atPath: file.path), let data = await download(url) else { return }
            try? data.write(to: file, options: .atomic)
        }.value
    }
    private static func download(_ url: URL) async -> Data? {
        guard let (data, response) = try? await URLSession.shared.data(from: url), (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
    private static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetStatus(source) == .statusComplete else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}

/// 放动作：现在哪张图、第几格、换动作时两张各多浓。走路和站着的宠物都用它。
@MainActor final class SRPetPlayer {
    struct Layer { var image: CGImage, unit: CGRect, alpha: Double, cell = SRPetCell.narrow }

    let pet: DGPet, size: SRPetSource.Size
    var reduced = false
    /// 换动作直接切，不叠。较量和恢复球这样；宠物模式叠 0.14 秒。
    var cuts = false
    /// 图到了，外面该重画一次。
    var onImage: () -> Void = {}
    private(set) var clip = DGPetClip.idle
    private var elapsed = 0.0, fixed: Int?, old: (clip: DGPetClip, elapsed: Double, fixed: Int?)?, fading = SRPetClock.fade
    private var cache: SRPetCache, images: [DGPetClip: CGImage] = [:], loads: [DGPetClip: Task<Void, Never>] = [:], still: CGImage?, warming: Task<Void, Never>?
    private let clock = SRPetClock()
    private var memory: NSObjectProtocol?

    init(pet: DGPet, size: SRPetSource.Size) {
        self.pet = pet; self.size = size
        cache = size == .stage ? SRPetCache(pet: pet) : SRPetCache(pet: pet, cellWidth: 240, cellHeight: 254)
        #if canImport(UIKit)
        memory = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.trim() }
        }
        #endif
        #if canImport(UIKit)
        if pet == .peng { still = CheinAssets.uiImage("story-run/peng-still.webp")?.cgImage }
        #endif
        load(.idle)
        Task { [weak self] in
            let image = await SRPetLoader.image(SRPetSource.still(pet, size))
            guard let self, let image else { return }
            self.still = image; if self.images.isEmpty { self.onImage() }
        }
    }
    deinit { if let memory { NotificationCenter.default.removeObserver(memory) }; warming?.cancel(); loads.values.forEach { $0.cancel() } }

    func set(_ next: DGPetClip, frame: Int? = nil) {
        defer { fixed = frame }
        guard next != clip else { return }
        loads.removeValue(forKey: clip)?.cancel()   // 还没等到就换走了，不等它
        // 旧的那张图还在才叠化；连着换两次时，从看得见的那张叠过去。
        if images[clip] != nil { old = (clip, elapsed, fixed) }
        clip = next; elapsed = 0; fading = 0
        load(next)
    }
    /// 这几个动作马上要用，先把图下到手机里。
    func warm(_ clips: [DGPetClip]) {
        warming?.cancel()
        warming = Task { [pet, size] in for c in clips where !Task.isCancelled { await SRPetLoader.warm(SRPetSource.url(pet, c, size)) } }
    }
    func step(_ dt: Double, rate: Double = 1) {
        elapsed += dt * rate
        if let was = old { old?.elapsed = was.elapsed + dt }
        guard images[clip] != nil else { return }   // 新图没到，旧的接着动，到了才开始叠
        fading += dt
        if old != nil, fading >= SRPetClock.fade || reduced || cuts { old = nil; prune() }
    }
    /// 从下往上画的几层。空的就是什么图都还没有。
    var layers: [Layer] {
        guard let now = images[clip] else {
            if let old, let image = images[old.clip] { return [layer(image, old.clip, old.elapsed, old.fixed, 1)] }
            return still.map { [Layer(image: $0, unit: CGRect(x: 0, y: 0, width: 1, height: 1), alpha: 1)] } ?? []
        }
        guard let old, let image = images[old.clip], !reduced, !cuts else { return [layer(now, clip, elapsed, fixed, 1)] }
        let mix = clock.blend(elapsed: fading)
        return [layer(image, old.clip, old.elapsed, old.fixed, mix.old), layer(now, clip, elapsed, fixed, mix.new)]
    }

    private func layer(_ image: CGImage, _ clip: DGPetClip, _ elapsed: Double, _ fixed: Int?, _ alpha: Double) -> Layer {
        let r = SRPetSheet.info(clip).rect(frame: fixed ?? clock.frame(clip, elapsed: elapsed, reduced: reduced), imageWidth: image.width, imageHeight: image.height), w = Double(image.width), h = Double(image.height)
        return Layer(image: image, unit: CGRect(x: Double(r.x) / w, y: Double(r.y) / h, width: Double(r.width) / w, height: Double(r.height) / h), alpha: alpha, cell: .of(width: Double(r.width), height: Double(r.height)))
    }
    private func load(_ clip: DGPetClip) {
        let next = cache.want(clip)
        prune()
        guard next.load != nil || images[clip] == nil && loads[clip] == nil else { return }
        loads[clip] = Task { [weak self, pet, size] in
            // 网不好就隔一会儿再试；这时候旧的动作接着放，不会空着。
            for wait in [0, 1, 3, 8, 20] {
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                guard !Task.isCancelled else { return }
                let image = await SRPetLoader.image(SRPetSource.url(pet, clip, size))
                guard let self, !Task.isCancelled else { return }
                if let image { self.images[clip] = image; self.loads[clip] = nil; self.onImage(); return }
            }
            self?.loads[clip] = nil
        }
    }
    /// 看得见的那张绝不先放：新图没到之前还靠它撑着，叠化完了再放。
    private func prune() { for c in images.keys where c != clip && c != old?.clip && !cache.held.contains(c) { images[c] = nil } }
    private func trim() { _ = cache.trim(); if images[clip] != nil { old = nil }; prune() }
}
