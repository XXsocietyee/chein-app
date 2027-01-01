#if DEBUG
import CheinDesign
import SRCore
import SwiftUI

extension StoryRunGallery {
    static func base(_ shot: StoryRunShot, _ p: PartContext) -> AnyView? {
        switch shot.view {
        case "PetPicture": AnyView(StoryRunPets(context: p))
        case "PetPickPanel": AnyView(PetPickPanel(using: p.pet) { _ in }.background(CheinColor.sheet))
        case "SkinBackdrop": AnyView(StoryRunPalette(context: p))
        default: nil
        }
    }
}

/// 一套配色里的字压在背景上看得清不清。
private struct StoryRunPalette: View {
    let context: PartContext

    var body: some View {
        let skin = context.skin
        VStack(alignment: .leading, spacing: 20) {
            Text("最后一夜").font(.chein(.largeTitle, weight: .bold)).foregroundStyle(Color(skin.ink))
            Text("今晚是失物招领处的最后一夜。").font(.chein(.body)).foregroundStyle(Color(skin.ink))
            Text("白塔渡口").font(.chein(.footnote)).foregroundStyle(Color(skin.dim))
            Text("第一章").font(.chein(.footnote, weight: .semibold)).foregroundStyle(Color(skin.accent))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(28)
        .background { SkinBackdrop(skin: skin, reducedMotion: context.reducedMotion) }
    }
}

/// 五只排在一起，看脚底齐不齐。每只一个自己的图库：同一个图库只留一只宠物的图。
private struct StoryRunPets: View {
    let context: PartContext

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())]) {
                ForEach(Pet.allCases, id: \.self) { StoryRunPet(pet: $0, still: context.reducedMotion, ink: Color(context.skin.ink)) }
            }
            .padding(16)
        }
        .background(Color(context.skin.ground).ignoresSafeArea())
    }
}

private struct StoryRunPet: View {
    let pet: Pet, still: Bool, ink: Color
    @State private var store = PetSheetStore()
    @State private var act = PetAct.idle
    @State private var since = Date.now

    var body: some View {
        VStack {
            TimelineView(.animation(paused: still)) { time in
                PetPicture(store: store, sheet: PetSheet(pet, act, .small), seconds: time.date.timeIntervalSince(since), reduced: still)
            }
            Text(pet.name).foregroundStyle(ink)
            Picker(pet.name, selection: $act) { ForEach(PetAct.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
        }
        .onChange(of: act) { since = .now }
        .onDisappear { store.leave() }
    }
}
#endif
