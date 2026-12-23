"""每条静态检查的小样例：bad 是故意写错的，必须被抓住；good 是写对的，必须放过。
这里的「密钥」「号码」「网址」都是现编的假形状，拼接着写，免得仓库里真的出现一串。只给 accept_static.py 自检用，不参与编译。"""
DESIGN = '''
public enum CheinHit { public static let minimum: CGFloat = 44 }
public enum CheinMotion { public static let press = 1; static let hidden = 2 }
public enum CheinTab: String { case home, city(Int) }
public struct CheinCopy { public let zh: String; public let en: String; public init(zh: String, en: String) {} }
extension View { public func cheinTapButton(action: @escaping () -> Void) -> some View { self } }
'''
V, L = 'Story/Page/StoryX.swift', 'Story/Page/Logic/StoryX.swift'
def ui(body, name=V): return {name: 'import SwiftUI\nstruct StoryX: View {\n' + body + '\n}\n'}
def tap(size, cue=''): return ui(cue + 'var body: some View { Button { go() } label: { StoryDie().frame(' + size + ') }.buttonStyle(.plain) }')
RM = '@Environment(\\.accessibilityReduceMotion) private var reduce\n'
PAGE = 'public struct StoryTextView: View { public init(%s) {} }'
FULL = {'Card/A.swift': '''public struct StoryPageView: View { public init(chapter: StoryChapter, snapshot: StoryRunSnapshot, onEvent: @escaping (StoryEvent) -> Void) {} }
public struct StoryBarView: View { public init(title: String, snapshot: StoryRunSnapshot, dragging: Bool, onEvent: @escaping (StoryEvent) -> Void) {} }
public struct StoryTextView: View { public init(text: String, revealed: Bool) {} }
public struct StoryImageView: View { public init(url: URL?, alt: String, aspect: Double, revealKey: String) {} }
public struct StoryStopMark: View { public init(stop: StoryStop) {} }
public struct StorySideRow: View { public init(side: StorySide, cued: Bool = false, onOpen: @escaping () -> Void) {} }
public struct StoryEndingView: View { public init(ending: StoryEnding, said: StorySaid?, roll: StoryRoll?, onEvent: @escaping (StoryEvent) -> Void) {} }
public struct StoryInkView: View { public init(said: StorySaid, maxSize: Double, cut: Bool, live: Bool) {} }
public struct StoryCardView: View { public init(title: String, ending: StoryEnding, said: StorySaid?, sideSaid: StorySaid?, rolls: [StoryRoll], pet: StoryPet = .peng) {} }'''}
SAMPLES = {
    'S01': {'bad': [{L: 'import SwiftUI\n'}, {L: 'import Foundation\n@preconcurrency import Combine\n'}, {L: 'public import CoreGraphics\n'}],
            'good': [{L: '// import SwiftUI\nimport Foundation // 只要这个\n'}]},
    'S02': {'bad': [{V: 'import L19Games\n'}, {V: 'import SwiftUI\nimport struct L20Play.Kit\n'}, {V: 'import SceneKit\n'}],
            'good': [{V: 'import SwiftUI\nimport CheinDesign\n@testable import CheinRoute\n'}]},
    'S03': {'bad': [ui('let capsuleWidth: CGFloat = 87'), ui('var body: some View { bar.padding(.trailing, 96) }'), ui('var body: some View { bar.padding(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 108)) }'),
                    ui('var body: some View { HStack { bar; Color.clear.frame(width: 88) } }'), ui('let trailingInset: CGFloat = 96'), ui('let r = menuButtonRect')],
            'good': [ui('var body: some View { bar.padding(.trailing, 16).background(Capsule().fill(skin.ink)).frame(height: 96) } // 原来 capsuleWidth 是 88')]},
    'S04': {'bad': [ui('var body: some View { Text(t).foregroundStyle(.white) }'), ui('let c = Color(red: 1, green: 0, blue: 0)'), ui('let c = Color.orange'), ui('let c = hex("#ff453a")'), ui('let c = UIColor(white: 0, alpha: 1)'),
                    ui('let g = LinearGradient(colors: [skin.ink, .black], startPoint: .top, endPoint: .bottom)')],
            'good': [ui('@Environment(\\.storySkin) private var skin\nvar body: some View { Text(t).foregroundStyle(skin.ink).background(skin.ground.opacity(0.6)) }') | {'Card/B.swift': '#Preview { StoryX().background(Color.black) }'},
                     ui('let m = Color.black // 验收放行 S04：遮罩只用透明度')]},
    'S05': {'bad': [ui('let t = "示例文字"'), {L: '// 示例文字\n'}], 'good': [ui('let t = "最后一件失物"')]},
    'S06': {'bad': [ui('let u = "https' + '://a.b/c"'), ui('// 找 138' + '00001111'), ui('let k = "sk' + '-ant-' + 'a1b2c3d4e5f6g7h8i9"'), ui('let h = "10.0.' + '3.17"'), ui('let apiKey = "abcd' + '1234"'), ui('let h = "files.city' + '.cn/x"'), ui('// me@mail' + '.com')],
            'good': [ui('let n = 13800; let v = "1.2.3"; let i = "chevron.right"; let u = item.url')]},
    'S07': {'bad': [{L: 'let n = Int.random(in: 1...6)'}, {L: 'let faces = 1...20'}, {L: 'let ok = roll.shown >= roll.need'}, {L: 'let ok = need <= total'}, {L: 'let p = x.shuffled()'}, {L: 'let perfect = roll.shown > 21'}],
            'good': [{L: '// 1...20 由服务器掷\nlet gap = abs(roll.shown - roll.need); let ok = roll.ok; let perfect = ending.perfect == true'}]},
    'S08': {'bad': [ui('let s = URLSession.shared'), ui('let d = try? Data(contentsOf: url)'), {L: 'var r = URLRequest(url: u)'}], 'good': [ui('let u: URL? = nil // 不用 URLSession')]},
    'S09': {'bad': [ui('func f() { withAnimation { on = true } }'), ui('var body: some View { TimelineView(.animation) { _ in x } }'), ui(RM + 'var body: some View { x.animation(.easeOut, value: on) }')],
            'good': [ui(RM + 'var body: some View { x.animation(reduce ? nil : .easeOut, value: on) }')]},
    'S10': {'bad': [ui('var body: some View { Text(t).font(.system(size: 17)) }'), ui('var body: some View { Text(t).font(.custom("A", fixedSize: 17)) }'), ui('var body: some View { Text(t).dynamicTypeSize(...DynamicTypeSize.large) }'), ui('let f = UIFont.systemFont(ofSize: 17)')],
            'good': [ui('var body: some View { Text(t).font(skin.body()) }'), ui('@ScaledMetric(relativeTo: .body) private var big = 26.0\nvar body: some View { Text(t).font(.system(size: big)) }')]},
    'S11': {'bad': [tap('width: 32, height: 32'), tap('minWidth: 44'), ui('var body: some View { VStack { x.frame(width: 60, height: 60); y.frame(width: 20, height: 20) } }\nvar z: some View { y.onTapGesture { go() } }')],
            'good': [tap('minWidth: 44, minHeight: 44'), tap('maxWidth: .infinity, minHeight: CheinHit.minimum'), ui('let hit: CGFloat = 48\nvar body: some View { x.frame(width: hit, height: hit).onTapGesture { go() } }')]},
    'S12': {'bad': [ui('let a = CheinGlow.soft'), ui('let a = CheinMotion.bounce'), ui('let a = CheinMotion.hidden'), ui('var body: some View { x.cheinSparkle() }')],
            'good': [ui('let a = CheinMotion.press; let b = CheinTab.city(1); let c = CheinCopy(zh: "回", en: "Back")\nvar body: some View { x.cheinTapButton { go() } }')]},
    'S13': {'bad': [{V: PAGE % 'text: String'}, {V: PAGE % 'text: String, revealed: Bool, extra: Int'}, {V: PAGE % 'revealed: Bool, text: String'}, {V: 'struct StoryTextView: View { init(text: String, revealed: Bool) {} }'}, {V: 'public struct StoryTextView: View { let text: String; let revealed: Bool }'}],
            'good': [FULL]},
    'S14': {'bad': [{'changed': ['CheinUI/Package.swift']}, {'changed': ['CheinUI/Checks/story/accept.sh', 'CheinUI/Sources/L22StoryRun/Dice/A.swift']}, {'changed': ['App/A.swift']}],
            'good': [{'changed': ['CheinUI/Checks/story/accept.sh', 'CheinUI/Sources/L22StoryRun/Card/A.swift', 'CheinUI/Sources/L22StoryRun/Story/Page/A.swift']}]},
    'S15': {'bad': [ui('let t = "阿蓬走了过来"'), ui('let i = Image("pet/peng-idle")'), ui('let p = StoryPet.peng'), ui('var body: some View { StoryCard(pet: .douya) }')],
            'good': [ui('var pet: StoryPet = .peng\nlet t = "\\(pet.name)走了过来"; let i = "pet/\\(pet.rawValue)-idle"'), ui('init(pet: StoryPet = StoryPet.peng) {}\n#Preview { StoryCard(t: "阿蓬", pet: .mian) }')]},
    'S16': {'bad': [tap('minWidth: 44, minHeight: 44')], 'good': [tap('minWidth: 44, minHeight: 44', 'let cued: Bool\n')]},
    'S17': {'bad': [ui('var body: some View { Text("下一章") }'), ui('var body: some View { x.accessibilityLabel("返回") }'), ui('let c = CheinCopy(zh: "返回", en: "")')],
            'good': [ui('let c = CheinCopy(zh: "返回", en: "Back")\nvar body: some View { Text(c.text(lang)) }\n#Preview { Text("最后一夜") }')]},
    'S18': {'bad': [ui('let g = UIImpactFeedbackGenerator()'), ui('func f() { AudioServicesPlaySystemSound(1) }'), ui('func f() { CheinHaptic.light.play() }'), ui('var body: some View { x.sensoryFeedback(.success, trigger: on) }')],
            'good': [ui('func f() { onEvent(.feel("stop")) }')]},
    'S19': {'bad': [{V: 'public struct StoryY: View { }'}, {V: 'public struct StoryY: View { }\n#Preview { StoryZ() }'}], 'good': [{V: 'public struct StoryY: View { }\n#Preview("一行") { StoryY() }'}]},
}
