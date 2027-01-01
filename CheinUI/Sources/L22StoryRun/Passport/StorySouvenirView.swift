#if canImport(UIKit)
import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 页面和数据同时交接。此后刷新、迟到的背包和切后台都不会把书换成空白。
public struct StorySouvenirView: View {
    private let trip: StoryTrip
    private let page: StoryRunPage
    private let ending: StoryEnding
    private let wallet: () -> Void
    private let event: (StoryEvent) -> Void
    private let key: String?
    @State private var flow: StoryPassportFlow
    @State private var record = false
    @State private var ticket = false
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.scenePhase) private var phase

    public init(trip: StoryTrip, page: StoryRunPage, ending: StoryEnding, sessionID: String? = nil,
                wallet: @escaping () -> Void,
                event: @escaping (StoryEvent) -> Void) {
        self.trip = trip
        self.page = page
        self.ending = ending
        self.wallet = wallet
        self.event = event
        // 普通活动的 page.run 可能只是活动号，不拿它当局号。
        let id = StoryPlaceScope(account: page.account, run: trip.read.run?.sessionId ?? sessionID).map { "story.passport." + $0.key }
        key = id
        let sealed = id.map { UserDefaults.standard.bool(forKey: $0) } ?? false
        _flow = State(initialValue: StoryPassportFlow(book: trip.book, hasMap: !trip.positions.isEmpty, sealed: sealed))
    }

    private var still: Bool { reduced || voiceOver }
    private var fade: Animation { .easeInOut(duration: still ? 0.15 : 0.3) }
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    private var passport: String { lang == .en ? "Passport" : "护照" }
    private var title: String { trip.read.topic }
    private var extras: StoryCardExtras {
        var value = page.card
        value.serial = trip.read.run?.card?.serial ?? value.serial
        return value
    }

    public var body: some View {
        ZStack {
            skin.ground.ignoresSafeArea()
            switch flow.stage {
            case .map:
                VStack(spacing: 16) {
                    ScrollView {
                        VStack(spacing: 16) {
                            Text(verbatim: title).font(.title.bold()).accessibilityAddTraits(.isHeader)
                            StoryTripMap(trip: trip)
                        }.padding(.horizontal, 20)
                    }
                    primary(lang == .en ? "Continue" : "继续") { advance(from: .map) }
                }
                .task(id: phase) {
                    guard phase == .active, !still, (try? await Task.sleep(for: .milliseconds(4620))) != nil else { return }
                    advance(from: .map)
                }
            case .card:
                StoryCardView(title: title, ending: ending, said: page.said, sideSaid: page.sideSaid,
                              rolls: trip.recap.dice, pet: trip.read.pet, extras: extras,
                              onRecord: { record = true }, onPassport: { advance(from: .card) }, onEvent: event)
                    .environment(\.storyStill, true)
            case .book: book
            case .closing, .wallet: filing
            }
        }
        .foregroundStyle(skin.ink)
        .sheet(isPresented: $record) {
            StoryToolsSheet(kind: .recap, data: trip.read, onClose: { record = false })
                .presentationDetents([.large])
        }
    }

    private func advance(from stage: StoryPassportFlow.Stage) {
        guard flow.stage == stage else { return }
        event(.feel("light"))
        withAnimation(fade) { flow.advance() }
    }

    private var book: some View {
        VStack(spacing: 12) {
            HStack {
                Text(passport).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                if flow.sealed {
                    Button { record = true } label: {
                        Image(systemName: "list.bullet.rectangle").frame(width: 44, height: 44)
                    }.accessibilityLabel(Text(StoryCardCopy.record.text(lang)))
                }
            }.padding(.horizontal, 24)
            ScrollView {
                VStack(spacing: 22) {
                    Text(verbatim: title).font(.title.bold()).multilineTextAlignment(.center)
                    spread(trip.book.pages[flow.page])
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(skin.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 20))
                .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(skin.ink.opacity(0.18)) }
                .padding(.horizontal, 16)
            }
            .id(flow.page)
            .transition(.opacity)
            if flow.sealed {
                HStack {
                    turn(-1)
                    Text("\(flow.page + 1) / \(trip.book.pages.count)").font(.body.monospacedDigit())
                    turn(1)
                }
                primary(lang == .en ? "Back to tickets" : "回到票夹") {
                    withAnimation(fade) { flow.close(at: now) }
                }
            } else {
                primary(lang == .en ? "Stamp" : "盖章") {
                    guard withAnimation(fade, { flow.stamp(at: now) }) else { return }
                    if let key { UserDefaults.standard.set(true, forKey: key) }
                    event(.feel("medium"))
                }
            }
        }
    }

    @ViewBuilder private func spread(_ page: StoryPassportBook.Page) -> some View {
        switch page {
        case .stops(let indices):
            ForEach(indices, id: \.self) { index in
                let stamp = trip.stamps[index]
                StoryStampView(stamp: stamp, isBig: true, topic: title).accessibilityHidden(true)
                Text(verbatim: stamp.name).font(.headline)
                if let time = trip.arrival(stamp.id) { Text(verbatim: time).font(.body.monospacedDigit()) }
            }
        case .seal:
            if let last = trip.stamps.last {
                if flow.sealed {
                    StoryStampView(stamp: last, isBig: true, topic: title).transition(.opacity)
                } else if let photo = last.photo {
                    StoryThingPicture(url: photo) { StoryStampRow(stamps: trip.stamps) }
                        .frame(maxHeight: 220)
                } else {
                    StoryStampRow(stamps: trip.stamps)
                }
                Text(verbatim: last.name).font(.headline)
                if let time = trip.arrival(last.id) { Text(verbatim: time).font(.body.monospacedDigit()) }
            }
            if let date = extras.date, !date.isEmpty {
                Text(verbatim: String(date.prefix(10)).replacingOccurrences(of: "-", with: ".")).font(.body.monospacedDigit())
            }
            if let serial = extras.serial, !serial.isEmpty { Text(verbatim: serial).font(.body.monospacedDigit()) }
        case .medals:
            ForEach(Array(trip.read.medals.enumerated()), id: \.offset) { _, name in
                Label(name, systemImage: "medal").font(.headline)
            }
        case .summary:
            if let km = trip.read.kilometres {
                Text(verbatim: km + (lang == .en ? " km" : " 公里")).font(.largeTitle.bold().monospacedDigit())
            }
            if let seconds = trip.read.seconds, seconds > 0 {
                Text(verbatim: "\(StoryRecordRow.minutes(seconds))" + (lang == .en ? " min" : " 分钟")).font(.title)
            }
            rolls
        case .route: StoryTripMap(trip: trip)
        case .inventory:
            if trip.items.isEmpty { StoryStampRow(stamps: trip.stamps) }
            ForEach(trip.items) { thing in Label(thing.name, systemImage: "bag").font(.headline) }
            if !trip.clue.isEmpty { Text(verbatim: trip.clue).font(skin.body()) }
            rolls
            if let quote = StoryCardWords.lastSentence(of: ending) ?? pageSaid {
                Text(verbatim: quote).font(skin.body()).multilineTextAlignment(.center)
            }
        }
    }

    private var pageSaid: String? { page.said?.text ?? trip.recap.ending }

    @ViewBuilder private var rolls: some View {
        if !trip.recap.dice.isEmpty {
            HStack(spacing: 16) {
                ForEach(trip.recap.dice, id: \.kind) { die in
                    StoryDie(roll: die, size: 44)
                        .accessibilityHidden(false)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(StoryEndingCopy.rolled(die).text(lang)))
                }
            }
        }
    }

    private func turn(_ by: Int) -> some View {
        Button {
            withAnimation(fade) { flow.turn(by) }
            event(.feel("light"))
        } label: {
            Image(systemName: by < 0 ? "chevron.backward" : "chevron.forward").frame(width: 54, height: 44)
        }
        .accessibilityLabel(Text(by < 0 ? (lang == .en ? "Previous page" : "上一页") : (lang == .en ? "Next page" : "下一页")))
        .disabled(!trip.book.pages.indices.contains(flow.page + by))
    }

    private func primary(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(.headline).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 50).padding(.horizontal, 12)
                .foregroundStyle(skin.ground).background(skin.ink, in: Capsule())
        }
        .buttonStyle(.plain).padding(.horizontal, 24).padding(.bottom, 8)
    }

    private var filing: some View {
        ZStack {
            if ticket {
                Color.black.ignoresSafeArea()
                VStack(spacing: 20) {
                    Image(systemName: "ticket.fill").font(.largeTitle)
                    Text(verbatim: title).font(.title2.bold())
                    if let serial = extras.serial { Text(verbatim: serial).font(.body.monospacedDigit()) }
                }
                .multilineTextAlignment(.center).foregroundStyle(.black).padding(32)
                .background(.white, in: RoundedRectangle(cornerRadius: 20)).padding(24)
            } else {
                Label(title, systemImage: "book.closed.fill").font(.title2.bold()).padding(24)
            }
        }
        .task(id: phase) {
            guard phase == .active, flow.stage == .closing else { return }
            let duration = StoryPassportFlow.duration(skin.look, reduced: still)
            let reveal = still ? 0 : 1048
            do {
                try await Task.sleep(for: .milliseconds(reveal))
                withAnimation(fade) { ticket = true }
                try await Task.sleep(for: .milliseconds(duration - reveal))
            } catch { return }
            if flow.finish() { wallet() }
        }
    }
}
#endif
