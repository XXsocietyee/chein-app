import CheinDesign
import SRCore
import SRPetPick
import SwiftUI

/// 「我的」页里的一张卡：正在用的伙伴站在里面，点开选。整行，底色和圆角跟同一页的列表一样。
public struct PetPickCard: View {
    private let pets: PetChoice
    private let onUnsaved: () -> Void
    @State private var pet: Pet
    @State private var open = false
    @State private var taps = 0

    /// `onUnsaved`：选好了但还没存到账号，外面用一条提示说「已换好，联网后再存到账号」。没登录不会叫。
    public init(pets: PetChoice, onUnsaved: @escaping () -> Void) {
        self.pets = pets
        self.onUnsaved = onUnsaved
        _pet = State(initialValue: pets.current)
    }

    public var body: some View {
        Button {
            taps += 1
            pet = pets.current
            open = true
        } label: { PetPickCardFace(pet: pet) }
        .buttonStyle(CheinPaperA1RowPress())
        .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
        .cheinHaptic(.selection, trigger: taps)
        .accessibilityLabel(Text(verbatim: "我的伙伴，\(pet.name)"))
        .accessibilityIdentifier("me.pet")
        .padding(.horizontal, CheinPaperMetric.side)
        .onAppear { pet = pets.current }
        .cheinSheet(isPresented: $open) {
            NavigationStack {
                PetPickPanel(using: pet) { next in
                    pet = next
                    open = false
                    Task { if await !pets.choose(next), pets.signedIn { onUnsaved() } }
                }
                .cheinSheetBody()
                .cheinSheetBar("我的伙伴") { open = false }
                .petPickInlineTitle()
            }
        }
    }
}

struct PetPickCardFace: View {
    let pet: Pet

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(verbatim: "我的伙伴")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
            }
            .padding([.horizontal, .top], 16)
            PetStill(pet: pet, size: .small)
                .frame(width: 80, height: 84.7)
                .padding(.top, -14)
                .padding(.leading, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.card)
        .contentShape(Rectangle())
    }
}

extension View {
    /// 标题居中的小标题栏；Mac 预览没有这一项。
    @ViewBuilder func petPickInlineTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}
