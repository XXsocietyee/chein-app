#if canImport(UIKit) && DEBUG
import SwiftUI

/// 答题以后它怎么来：每种题一个，四秒多重来一遍。下面那条假的「继续」只为看站没站对。
private struct SRPetVisitDemo: View {
    enum Way { case right, again, wrong, hint, last, quiet }
    let pet: DGPet, way: Way
    var right = SRPetFlourish.Kind.hops, wrong = SRPetFlourish.Kind.none, spot = SRPetVisitSpot.standard, room = 150.0, dark = true
    @State private var stage: SRPetVisitStage?
    var body: some View {
        ZStack(alignment: .bottom) {
            (dark ? Color(white: 0.07) : Color(red: 0.93, green: 0.9, blue: 0.82)).ignoresSafeArea()
            Capsule().fill(dark ? .white : .black).frame(height: 52).padding(.leading, 24).padding(.trailing, way == .right && SRPetVisitView.isLow(room: room) ? 98 : 24).padding(.bottom, 44)
                .opacity(way == .right || way == .again || way == .quiet ? 1 : 0)
            if let stage { SRPetVisitView(stage: stage, room: room, spot: spot) }
        }
        .ignoresSafeArea()
        .environment(\.srPetBubble, .of(dark ? .stardust : .paper))
        .task {
            let s = SRPetVisitStage(pet: pet)
            stage = s
            while !Task.isCancelled {
                var words = SRPetVisit.Words(); words.right = right; words.wrong = wrong
                s.open(words: words)
                switch way {
                case .right: s.solved(firstTry: true)
                case .again: s.solved(firstTry: false)
                case .wrong: s.missed(livesLeft: 3, hasHint: false)
                case .hint: s.missed(livesLeft: 3, hasHint: true); s.missed(livesLeft: 3, hasHint: true)
                case .last: s.missed(livesLeft: 1, hasHint: false)
                case .quiet: s.keepCompany()
                }
                try? await Task.sleep(for: .seconds(way == .hint ? 9 : 6.5))
                s.close(); try? await Task.sleep(for: .seconds(0.6))
            }
        }
    }
}

#Preview("星尘-默认-一次答对") { SRPetVisitDemo(pet: .peng, way: .right) }
#Preview("星尘-默认-试过才对") { SRPetVisitDemo(pet: .douya, way: .again) }
#Preview("纸本-默认-答对回复太长") { SRPetVisitDemo(pet: .gudu, way: .right, room: 60, dark: false) }
#Preview("星尘-默认-答错") { SRPetVisitDemo(pet: .mashu, way: .wrong) }
#Preview("星尘-默认-再错给提示") { SRPetVisitDemo(pet: .mian, way: .hint) }
#Preview("星尘-默认-只剩一颗心") { SRPetVisitDemo(pet: .peng, way: .last) }
#Preview("星尘-默认-选择题压扁弹起") { SRPetVisitDemo(pet: .peng, way: .right, right: .press) }
#Preview("星尘-默认-选择题句号答错") { SRPetVisitDemo(pet: .peng, way: .wrong, spot: .dot) }
#Preview("纸本-默认-选择题竹简答错") { SRPetVisitDemo(pet: .peng, way: .wrong, spot: .bamboo, dark: false) }
#Preview("星尘-默认-选图转一圈") { SRPetVisitDemo(pet: .douya, way: .right, right: .spin(clockwise: true)) }
#Preview("纸本-默认-选图答错") { SRPetVisitDemo(pet: .douya, way: .wrong, spot: .image(spare: 60), dark: false) }
#Preview("星尘-默认-连线回头看") { SRPetVisitDemo(pet: .gudu, way: .right, right: .glance) }
#Preview("纸本-默认-连线答错地方小") { SRPetVisitDemo(pet: .gudu, way: .wrong, spot: .match(spare: 30), dark: false) }
#Preview("星尘-默认-排序答错") { SRPetVisitDemo(pet: .mashu, way: .wrong, spot: .order(spare: 120)) }
#Preview("纸本-默认-排序太满给提示") { SRPetVisitDemo(pet: .mashu, way: .hint, spot: .order(spare: 40), dark: false) }
#Preview("星尘-默认-分类拽两下") { SRPetVisitDemo(pet: .mian, way: .wrong, wrong: .tug, spot: .sorting(spare: 90)) }
#Preview("纸本-默认-选字答错") { SRPetVisitDemo(pet: .mian, way: .wrong, spot: .spell(trailing: 30, top: 330), dark: false) }
#Preview("星尘-默认-剧情选择陪看") { SRPetVisitDemo(pet: .peng, way: .quiet) }
#endif
