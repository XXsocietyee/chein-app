import CheinDesign
import SRCore
import SRStory
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// 纪念卡：这一局的背景上一张卡。大字和矮屏可以滚动。卡上只有传进来的东西，点数和结局都是服务器定的。
///
/// 约定的五个参数不变；`pet` 和后面几个都有默认值。`onAgain`、`onRecord` 不传就没有那颗按钮。
public struct StoryCardView: View {
    private let title: String, ending: StoryEnding
    private let said: StorySaid?, sideSaid: StorySaid?
    private let rolls: [DieResult]
    private let pet: Pet
    private let extras: StoryCardExtras
    private let onAgain: (() -> Void)?, onRecord: (() -> Void)?, onPassport: (() -> Void)?
    private let titleSpace: Namespace.ID?
    private let onEvent: (StoryEvent) -> Void

    public init(title: String, ending: StoryEnding, said: StorySaid?, sideSaid: StorySaid?, rolls: [DieResult], pet: Pet = .peng,
                extras: StoryCardExtras = StoryCardExtras(), onAgain: (() -> Void)? = nil, onRecord: (() -> Void)? = nil, onPassport: (() -> Void)? = nil,
                titleSpace: Namespace.ID? = nil, onEvent: @escaping (StoryEvent) -> Void = { _ in }) {
        self.title = title; self.ending = ending; self.said = said; self.sideSaid = sideSaid; self.rolls = rolls; self.pet = pet
        self.extras = extras; self.onAgain = onAgain; self.onRecord = onRecord; self.onPassport = onPassport; self.titleSpace = titleSpace; self.onEvent = onEvent
    }

    /// 主机没给宠物的图，就用公用的那张静止图；没下来之前卡上写它的名字。
    @State private var stills = PetStills.shared
    private var dressed: StoryCardExtras {
        var all = extras
        if all.petPicture == nil { all.petPicture = stills.images[PetSheet.still(pet, .stage)].map { Image(decorative: $0, scale: 1) } }
        return all
    }

    public var body: some View {
        StoryCardPage(title: title, endingName: StoryCardWords.endingName(ending.name), hero: StoryCardWords.hero(said: said, ending: ending),
                      side: sideSaid.flatMap { StoryCardWords.clean($0.text).isEmpty ? nil : $0 }, rolls: Array(rolls.prefix(3)),
                      pet: pet, extras: dressed, onAgain: onAgain, onRecord: onRecord, onPassport: onPassport, titleSpace: titleSpace, onEvent: onEvent)
            .task(id: pet) { if extras.petPicture == nil { await stills.load(PetSheet.still(pet, .stage)) } }
    }
}

enum StoryCardCopy {
    static let done = CheinCopy(zh: "通关", en: "Complete")
    static let share = CheinCopy(zh: "分享这张卡", en: "Share this card")
    static let retry = CheinCopy(zh: "重新生成", en: "Make it again")
    static let again = CheinCopy(zh: "再走一条线", en: "Walk another")
    static let record = CheinCopy(zh: "看这一趟的记录", en: "See this run")
    static func keep(_ title: String) -> CheinCopy { CheinCopy(zh: "收下《\(title)》的纪念", en: "A keepsake from \(title)") }
}

private struct StoryCardPage: View {
    let title: String, endingName: String
    let hero: StoryCardWords.Hero?
    let side: StorySaid?
    let rolls: [DieResult]
    let pet: Pet
    let extras: StoryCardExtras
    let onAgain: (() -> Void)?, onRecord: (() -> Void)?, onPassport: (() -> Void)?
    let titleSpace: Namespace.ID?
    let onEvent: (StoryEvent) -> Void

    @State private var picture = StoryCardPicture.State.making
    @State private var tries = 0
    @State private var titled = false
    @ScaledMetric(relativeTo: .body) private var titleSize: CGFloat = 24
    @ScaledMetric(relativeTo: .body) private var hundred: CGFloat = 100
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.storyStill) private var storyStill
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var still: Bool { reduceMotion || storyStill }
    private var english: Bool { lang == .en }
    var body: some View {
        GeometryReader { geo in
            let heading = extras.heading ?? StoryCardCopy.keep(title).text(lang)
            let more = secondary
            let ts = Double(hundred) / 100
            let scroll = typeSize.isAccessibilitySize || geo.size.height < 480 || ts > 1.25
            let plan = StoryCardLayout(width: geo.size.width, height: geo.size.height, textScale: ts,
                                       headingUnits: StoryCardLayout.units(heading), secondaryUnits: more.map { StoryCardLayout.units($0.title) })
            let content = VStack(spacing: 0) {
                VStack(spacing: 6) {
                    Text(StoryCardCopy.done.text(lang)).font(.system(.caption, weight: .semibold)).tracking(english ? 0 : 3.6)
                        .foregroundStyle(Color(skin.base.mute))
                    Text(verbatim: heading).font(.system(size: titleSize, weight: .bold)).foregroundStyle(skin.ink)
                        .lineLimit(scroll ? nil : plan.headingLines).minimumScaleFactor(0.5).multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                        .storyHeadingMove(StoryEndingCopy.moveID, in: still ? nil : titleSpace)
                }
                .opacity(titled || still ? 1 : 0).offset(y: titled || still ? 0 : 10)
                .padding(.horizontal, 52)
                .frame(maxWidth: .infinity)
                .frame(height: scroll ? nil : CGFloat(plan.headingText))
                .frame(height: scroll ? nil : CGFloat(plan.heading), alignment: .bottom)
                .overlay(alignment: .topLeading) { CheinBackButton { onEvent(.leave) }.environment(\.cheinPalette, skin.isLight ? .merchant : .player).padding(.leading, 4) }
                .padding(.top, plan.top)
                .zIndex(1)

                StoryCardTurner(scale: scroll ? min(1.0, max(0.1, (Double(geo.size.width) - 48) / StoryCardLayout.cardWidth)) : plan.scale,
                                spokenFront: StoryCardWords.spokenFront(title: title, hero: hero, ending: endingName, rolls: rolls, pet: pet, english: english),
                                spokenBack: StoryCardWords.spokenBack(title: title, chapters: extras.chapters, side: side, english: english),
                                onFeel: { onEvent(.feel($0)) }) {
                    face(shared: false)
                } back: {
                    StoryCardBack(title: title, side: side, extras: extras)
                }
                .padding(.top, plan.above)
                .padding(.bottom, plan.below)

                VStack(spacing: StoryCardLayout.gap) {
                    shareButton.frame(height: plan.button)
                    if plan.paired && !scroll {
                        HStack(spacing: StoryCardLayout.gap) { rows(more, plan.button) }
                    } else {
                        rows(more, plan.button)
                    }
                }
                .padding(.horizontal, StoryCardLayout.side)
            }
            if scroll {
                ScrollView { content.padding(.vertical, 12) }
            } else {
                content.frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            }
        }
        .background { SkinBackdrop(skin: skin.base, reducedMotion: still, place: BackdropPlace(chapter: 2, credited: false)) }
        .onAppear {
            guard !titled else { return }
            // 标题晚 0.4 秒浮上来；从结局那行字走过来的时候不再藏一次。
            if still || titleSpace != nil { titled = true } else { withAnimation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.9).delay(0.4)) { titled = true } }
        }
        .task(id: key) {
            picture = .making
            picture = StoryCardPicture.make(face(shared: true), title: title, skin: skin, lang: lang)
        }
    }

    private func face(shared: Bool) -> StoryCardFront {
        StoryCardFront(title: title, ending: endingName, hero: hero, dice: StoryCardDice.place(rolls), pet: pet, extras: extras, shared: shared)
    }

    /// 卡面上任何一样变了就重画分享图。
    private var key: String {
        let numbers = rolls.map { "\($0.shown)/\($0.need)/\($0.ok)/\($0.lucky)" }.joined(separator: ",")
        let more = [extras.place, extras.date, extras.serial].map { $0 ?? "" }.joined(separator: "|")
        return [title, endingName, hero?.text ?? "", numbers, more, pet.rawValue, skin.look.rawValue, skin.pal.rawValue, lang.rawValue,
                "\(extras.cover != nil)\(extras.petPicture != nil)\(skin.handFont ?? "")\(tries)"].joined(separator: "\u{1}")
    }

    // MARK: 按钮

    private struct More: Identifiable { let id: Int, title: String, action: () -> Void }
    private var secondary: [More] {
        [onPassport.map { More(id: 2, title: lang == .en ? "Passport" : "护照", action: $0) }
            ?? onAgain.map { More(id: 0, title: StoryCardCopy.again.text(lang), action: $0) },
         onRecord.map { More(id: 1, title: StoryCardCopy.record.text(lang), action: $0) }].compactMap { $0 }
    }

    @ViewBuilder private func rows(_ more: [More], _ height: Double) -> some View {
        ForEach(more) { item in
            Button(action: item.action) { Text(verbatim: item.title) }  // 验收放行 S16：结束以后没有下一步，分享是这一屏唯一的亮按钮
                .buttonStyle(StoryCardCapsule(fill: Color(skin.base.glass), text: skin.ink, line: Color(skin.base.line)))
                .frame(height: height)
        }
    }

    /// 这一屏最显眼的一件事。图没画好时暗着等，画不出来就换成能再试的按钮。
    @ViewBuilder private var shareButton: some View {
        let style = StoryCardCapsule(fill: skin.ink, text: skin.ground)
        switch picture {
        case .ready(let image):
            ShareLink(item: image, preview: SharePreview(title, image: image)) { Text(StoryCardCopy.share.text(lang)) }.buttonStyle(style)  // 验收放行 S11：StoryCardCapsule 里宽铺满、高不小于 CheinHit
        case .making:
            Button {} label: { Text(StoryCardCopy.share.text(lang)) }.buttonStyle(style).disabled(true)  // 验收放行 S11：同上
        case .failed:
            Button { tries += 1 } label: { Text(StoryCardCopy.retry.text(lang)) }
                .buttonStyle(StoryCardCapsule(fill: Color(skin.base.glass), text: skin.ink, line: Color(skin.base.line)))
        }
    }
}

private struct StoryCardCapsule: ButtonStyle {
    let fill: Color, text: Color
    var line: Color?

    func makeBody(configuration: Configuration) -> some View { Face(fill: fill, text: text, line: line, configuration: configuration) }

    private struct Face: View {
        let fill: Color, text: Color, line: Color?
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .font(.system(.subheadline, weight: .heavy))
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, maxHeight: .infinity)
                .foregroundStyle(text)
                .background(fill, in: Capsule())
                .overlay { if let line { Capsule().strokeBorder(line, lineWidth: 0.5) } }
                .contentShape(Capsule())
                .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
                .animation(reduceMotion ? nil : CheinMotion.press, value: configuration.isPressed)
        }
    }
}

/// 分享图：就是卡的正面，直角铺满，没有反光，1080 × 1512 像素，只有像素没有附带信息。做法照 L19SharePicture。
enum StoryCardPicture {
    enum State { case making, failed, ready(Image) }
    static let pixelWidth = 1080.0

    @MainActor
    static func make(_ card: StoryCardFront, title: String, skin: StorySkin, lang: CheinLang) -> State {
        // ImageRenderer 不继承环境：皮肤、语言、字号都在这里给定。
        let renderer = ImageRenderer(content: card
            .background(skin.ground)
            .dynamicTypeSize(.large)  // 验收放行 S10：分享图是一张固定尺寸的图片
            .environment(\.storySkin, skin)
            .environment(\.cheinLang, lang)
            .environment(\.colorScheme, skin.isLight ? .light : .dark))
        renderer.scale = pixelWidth / StoryCardLayout.cardWidth
        renderer.isOpaque = true
        #if os(iOS)
        guard let png = renderer.uiImage?.pngData(), let clean = UIImage(data: png) else { return .failed }
        return .ready(Image(uiImage: clean))
        #else
        return renderer.cgImage.map { .ready(Image(decorative: $0, scale: 1)) } ?? .failed
        #endif
    }
}
