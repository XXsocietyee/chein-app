import CheinDesign
import SRCore
import SRPetPick
import SwiftUI

/// 五个站一排，中间那个大、会动。左右拨，点两边的换到中间，点中间的有反应。
struct PetPickPanel: View {
    let using: Pet
    let onPick: (Pet) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var store = PetSheetStore()
    @State private var at: Pet
    @State private var pos: Double
    @State private var from: Double?
    @State private var act = PetAct.idle
    @State private var wanted: PetAct?
    @State private var began = Date.now
    @State private var turns = 0
    @State private var pokes = 0

    init(using: Pet, onPick: @escaping (Pet) -> Void) {
        self.using = using
        self.onPick = onPick
        _at = State(initialValue: using)
        _pos = State(initialValue: Double(Pet.allCases.firstIndex(of: using) ?? 0))
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { box in row(unit: min(box.size.width, 460) / 686).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom) }
                .aspectRatio(686 / PetRow.cell.height, contentMode: .fit)
                .frame(maxHeight: 460 / 686 * PetRow.cell.height)
                .contentShape(Rectangle())
                .clipped()
            HStack(spacing: 6) {
                Text(verbatim: at.name).font(.chein(.title3, weight: .semibold))
                if at == using { Image(systemName: "checkmark.circle").font(.chein(.subhead, weight: .semibold)) }
            }
            .foregroundStyle(CheinPaper.ink)
            .frame(minHeight: 44)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: at == using ? "\(at.name)，正在用" : at.name))
            CheinButton("就它了", enabled: at != using, identifier: "pet.pick") { onPick(at) }
                .padding(.top, 12)
                .padding(.bottom, 16)
        }
        .padding(.horizontal, CheinPaperMetric.side)
        .cheinHaptic(.selection, trigger: turns)
        .cheinHaptic(.light, trigger: pokes)
        .task(id: at) { if !reduced { store.load(PetSheet(at, .idle, .stage)) } }
        .task(id: began) { await backToIdle() }
        .onChange(of: ready) { _, now in if now, let wanted { play(wanted) } }
        .onDisappear { store.leave() }
    }

    private func row(unit: Double) -> some View {
        ZStack {
            ForEach(Array(Pet.allCases.enumerated()), id: \.element) { i, pet in
                let place = PetRow.place(i, pos: pos)
                figure(pet)
                    .frame(width: PetRow.cell.width * unit, height: PetRow.cell.height * unit)
                    .scaleEffect(place.scale, anchor: UnitPoint(x: 0.5, y: PetRow.foot))
                    .offset(x: place.x * unit)
                    .opacity(place.opacity)
                    .zIndex(place.front)
                    .onTapGesture { tap(i, pet) }
                    .accessibilityElement()
                    .accessibilityLabel(Text(verbatim: pet == using ? "\(pet.name)，正在用" : pet.name))
                    .accessibilityAddTraits(pet == at ? [.isButton, .isSelected] : .isButton)
            }
        }
        .gesture(DragGesture(minimumDistance: 8)
            .onChanged { drag in
                let start = from ?? pos
                from = start
                pos = start - drag.translation.width / (PetRow.step * unit)
            }
            .onEnded { drag in
                let start = from ?? pos
                from = nil
                settle((start - drag.predictedEndTranslation.width / (PetRow.step * unit)).rounded().clamped(start - 2, start + 2))
            })
    }

    @ViewBuilder private func figure(_ pet: Pet) -> some View {
        if pet == at, from == nil, !reduced, let hit = store.image(PetSheet(pet, act, .stage)) {
            TimelineView(.animation(paused: phase != .active)) { now in
                PetFrame(sheet: hit.sheet, image: hit.image, frame: frame(hit.sheet.act, now.date))
            }
        } else {
            PetStill(pet: pet, size: .stage)
        }
    }

    /// 待机从第 12 帧开始放：前几帧闭着眼，和静止图也接得上。
    private func frame(_ shown: PetAct, _ now: Date) -> Int {
        let t = now.timeIntervalSince(began)
        return shown == .idle ? shown.frame(at: t + 1) : min(shown.clip.frames - 1, shown.frame(at: min(t, length(shown) - 0.001)))
    }
    private func length(_ act: PetAct) -> Double { Double(act.clip.frames) / act.clip.fps }

    private var ready: Bool { wanted.map { store.image(PetSheet(at, $0, .stage))?.sheet.act == $0 } ?? false }

    private func perform(_ next: PetAct) {
        guard !reduced else { return }
        wanted = next
        store.load(PetSheet(at, next, .stage))
        if ready { play(next) }
    }
    private func play(_ next: PetAct) { wanted = nil; act = next; began = .now }

    private func backToIdle() async {
        guard act != .idle else { return }
        try? await Task.sleep(for: .seconds(length(act)))
        if !Task.isCancelled { play(.idle) }
    }

    private func tap(_ i: Int, _ pet: Pet) {
        guard pet != at else { pokes += 1; return perform(.poke) }
        settle(PetRow.target(i, from: pos))
    }

    private func settle(_ to: Double) {
        withAnimation(reduced ? nil : .easeOut(duration: 0.32)) { pos = to }
        let next = Pet.allCases[PetRow.index(to)]
        guard next != at else { return }
        at = next
        turns += 1
        act = .idle
        began = .now
        store.load(PetSheet(next, .idle, .stage))
        perform(.cheer)
    }
}

private extension Double {
    func clamped(_ low: Double, _ high: Double) -> Double { Swift.min(Swift.max(self, low), high) }
}

#Preview("面板") { PetPickPanel(using: .peng) { _ in }.background(CheinColor.sheet) }
#Preview("卡片") { PetPickCardFace(pet: .mashu).padding().background(CheinPaper.ground) }
