import CheinDesign
import CheinRoute
import SwiftUI

// Starting a self-play route without a form (US). The app answers through `L17TopicsData`; every other country, a
// merchant account and an older server get `.unchanged`, and the page draws what it always drew.

/// What the main button of a self-play route offers.
public enum L17StartOffer: Equatable, Sendable {
    case unchanged
    case start
    case getPass
}

public enum L17StartOutcome: Equatable, Sendable {
    /// The order exists: `l17StartedPage` opens the route.
    case opened
    /// The offer is another one now: read the route again.
    case refresh
    case signIn
    case failed
    /// Nothing to show (another start runs, or the person changed).
    case ignored
}

public extension L17TopicsData {
    func l17StartOffer(topicID: Int) -> L17StartOffer { .unchanged }
    func l17PassIncluded(topicID: Int) -> Bool { false }
    var l17PassHeld: Bool { false }
    func l17Start(topicID: Int) async -> L17StartOutcome { .ignored }
    func l17StartedPage(topicID: Int) -> AnyView? { nil }
}

enum L17StartCopy {
    static let start = L17Copy("开始", "Start")
    static let starting = L17Copy("正在开始", "Starting")
    static let getPass = L17Copy("购买通行证", "Get Chein Pass")
    static let included = L17Copy("包含在通行证内", "Included in Chein Pass")
    static let failed = L17Copy("路线未开始", "Route not started")
    static let retry = L17Copy("重试", "Try again")
}

/// Page states of `topic-detail` that show the start (CheinHost, previews, tests). Never used with live data.
enum L17StartSample: String, CaseIterable {
    /// The member's pass opens the route.
    case covered = "start"
    /// A free route: no pass line.
    case free = "start-free"
    case running = "start-running"
    case failed = "start-failed"
    /// The pass opens the route and is for sale.
    case getPass = "start-pass"
    /// The pass opens the route and is not for sale to this person: the button as it was.
    case included = "start-included"

    static let states = allCases.map(\.rawValue)

    var offer: L17StartOffer {
        switch self {
        case .covered, .free, .running, .failed: return .start
        case .getPass: return .getPass
        case .included: return .unchanged
        }
    }

    var passIncluded: Bool { self != .free }
}

/// The main button and the line above it, worked out from the offer. The page draws exactly this.
struct L17StartFace: Equatable {
    let title: CheinCopy
    let symbol: String?
    let working: Bool

    static let updating = L17StartFace(title: CheinCopy(zh: "更新中", en: "Updating"), symbol: nil, working: true)

    /// Nil leaves the button of the page as it is.
    static func of(_ offer: L17StartOffer, running: Bool, failed: Bool) -> L17StartFace? {
        switch offer {
        case .unchanged: return nil
        case .getPass: return L17StartFace(title: L17StartCopy.getPass, symbol: "ticket.fill", working: false)
        case .start:
            if running { return L17StartFace(title: L17StartCopy.starting, symbol: nil, working: true) }
            if failed { return L17StartFace(title: L17StartCopy.retry, symbol: nil, working: false) }
            return L17StartFace(title: L17StartCopy.start, symbol: "play.fill", working: false)
        }
    }
}

/// The line above the main button: where a price would stand, or what went wrong.
struct L17StartLine: View {
    @Environment(\.cheinLang) private var lang
    let failed: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: failed ? "exclamationmark.triangle" : "ticket")
                .accessibilityHidden(true)
            Text((failed ? L17StartCopy.failed : L17StartCopy.included).text(lang))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.chein(.subhead, weight: .medium))
        .foregroundStyle(failed ? CheinPaper.ink : CheinPaper.ink2)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(failed ? "topic.start.failed" : "topic.start.included")
    }
}

/// The label of the main button while the page offers a start or the pass.
struct L17StartLabel: View {
    @Environment(\.cheinLang) private var lang
    let face: L17StartFace

    var body: some View {
        HStack(spacing: 6) {
            if face.working {
                ProgressView().tint(CheinPaper.onPrimary)
            } else {
                if let symbol = face.symbol { Image(systemName: symbol) }
                Text(face.title.text(lang))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(face.title.text(lang)))
    }
}

/// The pass page over the route. Once the pass is active the page closes and the route is read again.
struct L17StartRouting: ViewModifier {
    let offer: L17StartOffer
    let passHeld: Bool
    let started: Int
    @Binding var showsPass: Bool
    @Binding var startFailed: Bool
    let readAgain: () -> Void

    func body(content: Content) -> some View {
        content
            .navigationDestination(isPresented: $showsPass) { CheinRoutedPage(id: "market-membership") }
            .onChange(of: passHeld) { _, held in if held { showsPass = false } }
            .onChange(of: showsPass) { _, shown in if !shown { readAgain() } }
            .onChange(of: offer) { _, _ in startFailed = false }
            .cheinHaptic(.success, trigger: started)
    }
}

#Preview("topic-detail · start") {
    L17TopicsScreen(pageID: "topic-detail", state: L17StartSample.covered.rawValue)
        .environment(\.cheinLang, .en)
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · start-pass") {
    L17TopicsScreen(pageID: "topic-detail", state: L17StartSample.getPass.rawValue)
        .environment(\.cheinLang, .en)
        .preferredColorScheme(.dark)
}

#Preview("topic-detail · start-failed") {
    L17TopicsScreen(pageID: "topic-detail", state: L17StartSample.failed.rawValue)
        .preferredColorScheme(.dark)
}
