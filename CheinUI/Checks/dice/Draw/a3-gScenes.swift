// 只给 Mac 上的画图程序用，不进产品。要带 DEBUG 编译；和 L22StoryRun 编在一起或者单独编都行。
#if DEBUG && canImport(UIKit)
import SRCore
import SRSamples
import SwiftUI
import UIKit
@testable import L22StoryRun

/// 掷骰、恢复、反馈的场景表：文件名、等几秒再存、界面。文件名是「编号-主题」，编号和 `shots.md` 一样。
/// 画布 402 × 874，安全区上 62 下 34 由画图程序给。
@MainActor enum A3GScenes {
    struct Scene { let name: String, seconds: Double, view: () -> AnyView }

    /// 先画的几格排在前面，每格先星尘。
    static let first = ["dice-ready", "dice-start-big", "dice-points", "dice-mid-ready", "dice-mid-edge", "dice-mid-ask", "dice-end-ready", "heal-hp", "feel-lose"]

    static func all(looks: [Look] = Look.allCases, palette: Palette = .standard, pet: Pet = .peng) -> [Scene] {
        let mine = StoryRunShot.all.filter { seconds($0.id) != nil }
        let shots = first.compactMap { id in mine.first { $0.id == id } } + mine.filter { !first.contains($0.id) }
        return shots.flatMap { shot in
            looks.map { look in Scene(name: "\(shot.id)-\(look.rawValue)", seconds: seconds(shot.id)!) { view(shot, look, palette, pet) } }
        }
    }

    private static func seconds(_ id: String) -> Double? {
        if let cell = StoryRunDuelCell.all.first(where: { $0.id == id }) { return cell.seconds }
        return ["heal-hp": 2, "heal-sta": 2, "heal-fill": 6, "heal-hand": 7, "heal-done": 8, "feel-lose": 1, "feel-last": 3, "feel-luck": 1][id]
    }

    private static func view(_ shot: StoryRunShot, _ look: Look, _ palette: Palette, _ pet: Pet) -> AnyView {
        A3GSheets.seed()
        let context = PartContext(look: look, palette: palette, pet: pet, run: Samples.run(shot.sample, pet: pet), reducedMotion: shot.still, send: { _ in })
        guard let cell = StoryRunDuelCell.all.first(where: { $0.id == shot.id }) else { return StoryRunGallery.dice(shot, context) ?? AnyView(Color.red) }
        return AnyView(StoryRunDuelView(cell: cell, context: context, layers: isFallback ? plain : nil))
    }

    /// 平时就是产品那一整场，返回栏也在。只有带 `FALLBACK` 才换成退路画法，存出来的文件名带「退路」。
    private static let isFallback = ProcessInfo.processInfo.environment["FALLBACK"] != nil

    /// 四层里换掉三层画法，都是产品自己在没有 Metal 时用的那几个，读的是同一份数。宠物是真的。
    private static let plain: StoryRunDuelView.Layers = { run, kit, director, isHolding in
        let tone = SRGroundTone.make(look: DGLook(run.context.look), palette: DGPalette(rawValue: run.context.palette.rawValue)!)
        return AnyView(SRDuelStage(director: director, isHolding: isHolding) { scene in
            ZStack(alignment: .topLeading) {
                SRGroundPlain(tone: tone, seed: 20, camera: scene.camera, scroll: 0, light: scene.light)
                SRGroundTopShade(tone: tone)
            }
            .frame(width: scene.camera.width, height: scene.camera.height).winLens(kit.win)
        } win: { _ in
            SRWinPlain(stage: kit.win, part: .back)
                .onAppear { kit.win.appear() }.onDisappear { kit.win.disappear() }
                .winLens(kit.win)
        } pet: { _ in
            StoryRunDuelPet(kit: kit)
        } die: { _ in
            ZStack {
                A3GDie(stage: kit.dice)
                SRWinPlain(stage: kit.win, part: .front)
            }
            .winLens(kit.win)
        })
    }
}

/// 骰子替身：用 `SRDieStill`（`SRDieGeometry` 的面、`SRQuat` 的姿势、`SRDieSkin` 的颜色，CoreGraphics 画），再替显卡那一头走表。
/// 点数一到就直接摆好，中间减速翻的那一段看不到；等点数时照样在滚。
private struct A3GDie: View {
    let stage: SRDieStage

    var body: some View {
        SRDieStill(stage: stage)
            .task {
                var last = ProcessInfo.processInfo.systemUptime
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(16))
                    let now = ProcessInfo.processInfo.systemUptime
                    _ = stage.advance(min(0.05, max(0.001, now - last)))
                    last = now
                    stage.objectWillChange.send()
                }
            }
    }
}

/// 宠物的动作图：从 `PET_SHEETS` 那个文件夹（`<宠物>-<动作>.webp`）放进它自己的缓存，不用网络，界面一行不改。
@MainActor private enum A3GSheets {
    private static var isDone = false
    static func seed() {
        guard !isDone else { return }
        isDone = true
        let files = FileManager.default
        guard let from = ProcessInfo.processInfo.environment["PET_SHEETS"], let caches = files.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
        let to = caches.appendingPathComponent("story-run-pet", isDirectory: true)
        try? files.createDirectory(at: to, withIntermediateDirectories: true)
        for pet in DGPet.allCases {
            for clip in DGPetClip.allCases {
                // 名字和 SRPetLoader 存的一样：地址最后三段用横线连起来。
                let name = SRPetSource.url(pet, clip, .stage).path.split(separator: "/").suffix(3).joined(separator: "-")
                let source = URL(fileURLWithPath: from).appendingPathComponent("\(pet.rawValue)-\(clip.rawValue).webp"), target = to.appendingPathComponent(name)
                guard files.fileExists(atPath: source.path) else { continue }
                try? files.removeItem(at: target)
                try? files.copyItem(at: source, to: target)
            }
        }
    }
}
#endif
