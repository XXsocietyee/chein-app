#if canImport(UIKit)
import CheinAssets
import QuartzCore
import SwiftUI

/// 场景图的取、解、换、放。先把图存到手机里（不解），台上静够半秒才解，解完再静够半秒才换上；没人用了就放掉。
/// 取不到就一直用包里那张小图，不报错；下次再用到时重新取。
@MainActor final class SRSceneStore: ObservableObject {
    static let shared = SRSceneStore()
    typealias Slot = SRSceneUse.Slot

    /// 现在能画的，按叠的先后。
    @Published private(set) var shown: [Slot: [CGImage]] = [:]
    private var calm = SRSceneCalm(), use = SRSceneUse()
    private var loads: [Slot: Task<Void, Never>] = [:], fetches: [URL: Task<Bool, Never>] = [:]
    /// 换屏时旧的先走、新的后到，差一两帧：等这么久还没人用才放。
    private static let linger = 1.0

    func images(_ scene: SRScenePictures.Scene, _ part: SRScenePictures.Part) -> [CGImage]? { shown[Self.slot(scene, part)] }

    /// 台上有东西在动。
    func busy() { calm.move(at: CACurrentMediaTime()) }
    func entrance(_ isOn: Bool) {
        if calm.isEntering, !isOn { busy() }
        calm.isEntering = isOn
    }

    /// 还没进这一局就先取着，只存不解。
    func early(_ scene: SRScenePictures.Scene) {
        Task { for part in SRScenePictures.Part.allCases { _ = await fetch(scene.files(part)) } }
    }

    func hold(_ scene: SRScenePictures.Scene, _ part: SRScenePictures.Part) {
        let slot = Self.slot(scene, part)
        guard use.hold(slot), shown[slot] == nil, loads[slot] == nil else { return }
        loads[slot] = Task { [weak self] in
            for wait in [0, 1, 3, 8, 20, 60] {
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                guard let self, !Task.isCancelled else { return }
                guard await self.fetch(scene.files(part)) else { continue }
                await self.settle()
                guard !Task.isCancelled else { return }
                var images: [CGImage] = []
                for file in scene.files(part) {
                    guard let url = URL(string: file), let image = await SRPetArtLoader.image(url, detail: .full) else { break }
                    images.append(image)
                    await self.settle()
                    guard !Task.isCancelled else { return }
                }
                guard images.count == scene.files(part).count else { continue }
                self.shown[slot] = images; self.loads[slot] = nil
                // 故事和掷骰是同一个地方，另一份也先存着
                self.early(scene)
                return
            }
            if !Task.isCancelled { self?.loads[slot] = nil }
        }
    }
    func drop(_ scene: SRScenePictures.Scene, _ part: SRScenePictures.Part) {
        let slot = Self.slot(scene, part)
        guard use.drop(slot) else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.linger))
            guard let self, !self.use.slots.contains(slot) else { return }
            self.loads[slot]?.cancel(); self.loads[slot] = nil; self.shown[slot] = nil
        }
    }

    private static func slot(_ scene: SRScenePictures.Scene, _ part: SRScenePictures.Part) -> Slot { Slot(look: scene.look, palette: scene.palette, part: part) }
    private func settle() async {
        while !Task.isCancelled, !calm.isCalm(at: CACurrentMediaTime()) { try? await Task.sleep(for: .milliseconds(120)) }
    }
    /// 一张地址同时只取一次。
    private func fetch(_ files: [String]) async -> Bool {
        let urls = files.compactMap { URL(string: $0) }, tasks = urls.map { url -> Task<Bool, Never> in
            if let going = fetches[url] { return going }
            let task = Task { await SRPetArtLoader.keep(url) }
            fetches[url] = task
            return task
        }
        var isWhole = !urls.isEmpty
        for (url, task) in zip(urls, tasks) {
            if await !task.value { isWhole = false }
            fetches[url] = nil
        }
        return isWhole
    }
}

/// 掷骰那块地此刻铺着的三张，按叠的先后；还没到就是 nil。只看，不占着。
enum SRSceneShown {
    @MainActor static func ground(_ scene: SRScenePictures.Scene) -> [CGImage]? { SRSceneStore.shared.images(scene, .ground) }
}

/// 票停在屏上时先把这一套这一色的场景图取到手机里。只有开了掷骰的才叫；没有图的外观和配色什么也不做。
public enum StoryRunScene {
    @MainActor public static func early(look: String, palette: String) {
        guard let look = DGLook(rawValue: look), let scene = SRScenePictures.scene(look, DGPalette(rawValue: palette) ?? .standard) else { return }
        SRSceneStore.shared.early(scene)
    }
}

/// 一块真材质的地方。图是一层层图片，系统按屏幕真实像素贴，镜头动只挪位置，不重画。
/// 小图一直压在最上面，大图到了它才化掉：底下的大图从头到尾是实的，不闪，也不透出后面。
struct SRScenePlate: View {
    let scene: SRScenePictures.Scene, part: SRScenePictures.Part, camera: DGCamera, still: Bool
    /// 此刻看不看得见；看不见就不占着图。
    let isOn: Bool
    @ObservedObject private var store: SRSceneStore

    @MainActor init(scene: SRScenePictures.Scene, part: SRScenePictures.Part, camera: DGCamera, still: Bool, isOn: Bool = true) {
        self.scene = scene; self.part = part; self.camera = camera; self.still = still; self.isOn = isOn
        store = .shared
    }

    var body: some View {
        let layers = part == .ground ? scene.layers : [SRScenePictures.Layer(top: 0, height: SRScenePictures.height, shift: 0)]
        let place = SRScenePictures.place(layers, camera: camera, still: still || part == .story), images = store.images(scene, part)
        ZStack(alignment: .topLeading) {
            if let images, images.count == place.layers.count {
                if part == .ground { picture(Image(decorative: images[0], scale: 1), SRScenePictures.cap(over: place.layers[0]), isFlipped: true) }
                ForEach(images.indices, id: \.self) { i in picture(Image(decorative: images[i], scale: 1), place.layers[i]) }
            }
            if let small = CheinAssets.uiImage(scene.small) {
                ZStack(alignment: .topLeading) {
                    picture(Image(uiImage: small), SRScenePictures.cap(over: place.whole), isFlipped: true)
                    picture(Image(uiImage: small), place.whole)
                }
                .opacity(images == nil ? 1 : 0)
                .animation(still ? nil : .easeInOut(duration: 0.4), value: images == nil)
            }
        }
        .frame(width: camera.width, height: camera.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .modifier(SRSceneHold(scene: scene, part: part, isOn: isOn))
    }

    private func picture(_ image: Image, _ box: SRScenePictures.Box, isFlipped: Bool = false) -> some View {
        image.resizable().interpolation(.high)
            .scaleEffect(x: 1, y: isFlipped ? -1 : 1)
            .frame(width: box.width, height: box.height)
            .offset(x: box.x, y: box.y)
    }
}

/// 看得见的时候占着图，看不见就还回去。换了配色，先占新的再还旧的。
private struct SRSceneHold: ViewModifier {
    let scene: SRScenePictures.Scene, part: SRScenePictures.Part, isOn: Bool
    @State private var held: SRScenePictures.Scene?

    func body(content: Content) -> some View {
        content
            .onAppear { hold(isOn ? scene : nil) }
            .onChange(of: isOn) { _, on in hold(on ? scene : nil) }
            .onChange(of: scene) { _, next in hold(isOn ? next : nil) }
            .onDisappear { hold(nil) }
    }
    @MainActor private func hold(_ next: SRScenePictures.Scene?) {
        guard next != held else { return }
        if let next { SRSceneStore.shared.hold(next, part) }
        if let held { SRSceneStore.shared.drop(held, part) }
        held = next
    }
}

/// 没有 Metal 时图上的影子：脚底踩实的几块，静止的。
struct SRScenePlain: View {
    let scene: SRScenePictures.Scene, camera: DGCamera, light: SRGroundLight, petHeight: Double, petSeen: Double

    var body: some View {
        Canvas { context, _ in
            let foot = camera.project(light.pet), t = petHeight * foot.scale, y = foot.y - t * 0.008
            for (x, rx, ry, dark) in [(0.0, 0.56, 0.125, 0.5), (-0.16, 0.2, 0.045, 0.85), (0.16, 0.2, 0.045, 0.85), (0.0, 0.36, 0.036, 0.8)] {
                blob(context, x: foot.x + x * t, y: y, width: rx * t, height: ry * t, dark: dark * petSeen)
            }
            guard light.dieRests, let die = light.die else { return }
            let r = SRDieGeometry.radius, at = camera.project(DGGround(distance: die.distance + scene.sun.far * r * 0.75, x: die.x + scene.sun.x * r * 0.75))
            blob(context, x: at.x, y: at.y, width: r * 1.45 * at.scale, height: r * 1.16 * at.scale * DGCamera.eye / max(1, die.distance - camera.push), dark: scene.sun.dark * 0.9)
        }
    }

    private func blob(_ context: GraphicsContext, x: Double, y: Double, width: Double, height: Double, dark: Double) {
        guard width > 0.5, height > 0 else { return }
        var layer = context
        layer.translateBy(x: x, y: y); layer.scaleBy(x: 1, y: height / width)
        let stops = [(0.0, 1.0), (0.3, 0.8), (0.6, 0.32), (0.82, 0.08), (1.0, 0.0)].map { Gradient.Stop(color: .black.opacity($0.1 * dark), location: $0.0) }
        layer.fill(Path(ellipseIn: CGRect(x: -width, y: -width, width: width * 2, height: width * 2)), with: .radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: width))
    }
}
#endif
