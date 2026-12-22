import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - lead-group (带队) — stop first
//
// Hold the circle 0.8 s and the whole group gets 原地等我; 继续走 ends it. With VoiceOver, Switch Control or Reduce
// Motion the circle is a normal button that asks for confirmation instead. A haptic marks the end of the hold; no
// sound. The phone numbers are always on this screen and do not need the stop: the emergency numbers of the event's region
// (one table, never guessed) and the club's duty phone. Calling opens the phone app. The page never says that a
// message was read or that help is coming.

struct LeadGroupStopView: View {
    @ObservedObject var store: LeadGroupStore
    /// Sample state `holding`: the circle shows part of a hold.
    var holding = false

    @State private var progress: CGFloat = 0
    @State private var completed = false
    @State private var confirming = false
    @State private var holdTick = 0
    @State private var resultTick = 0
    @State private var resumeFailed = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @ScaledMetric(relativeTo: .largeTitle) private var ring: CGFloat = 216
    @ScaledMetric(relativeTo: .body) private var callRow: CGFloat = 58

    /// The hold is replaced by a button with a confirmation.
    private var confirmsInstead: Bool { reduceMotion || voiceOver || switchControl }

    private var stopped: Bool {
        if case .stopped = store.stop { return true }
        return false
    }

    /// Stopped turns the screen white, as in the drawing.
    private var ground: Color { stopped ? CheinColor.primaryFill : CheinColor.ground }
    private var ink: Color { stopped ? CheinColor.primaryText : CheinColor.textPrimary }
    private var ink2: Color { stopped ? CheinColor.primaryText.opacity(0.62) : CheinColor.textSecondary }
    private var card: Color { stopped ? CheinColor.primaryText.opacity(0.06) : CheinColor.surface }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    circle
                        .padding(.top, 30)
                    message
                        .padding(.top, 22)
                        .padding(.horizontal, CheinSpace.side)
                    action
                        .padding(.top, 24)
                        .padding(.horizontal, 14)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) { calls }
            .background(ground.ignoresSafeArea())
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: stopped)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .tint(ink)
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                }
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
        .environment(\.colorScheme, stopped ? .light : .dark)
        .cheinPageColorScheme(stopped ? .light : .dark)
        .cheinRoleBoundary()
        .preferredColorScheme(stopped ? .light : .dark)
        .cheinHaptic(.heavy, trigger: holdTick)
        .cheinHaptic(stopped ? .success : .error, trigger: resultTick)
        .confirmationDialog(
            CheinCopy(zh: "让全队停下？", en: "Stop the whole group?").text(lang),
            isPresented: $confirming,
            titleVisibility: .visible
        ) {
            Button(CheinCopy(zh: "全队停下", en: "Stop everyone").text(lang), role: .destructive) { send() }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "「原地等我」会发给 \(store.total) 个人", en: "“Wait where you are” goes to \(store.total) people").text(lang))
        }
        .onAppear { if holding { progress = 0.55 } }
        .leadGroupKeepsAwake()
    }

    // MARK: circle

    private var titles: (String, String) {
        switch store.stop {
        case .ready:
            return progress > 0
                ? (CheinCopy(zh: "按住", en: "Hold").text(lang), CheinCopy(zh: "松开就取消", en: "Let go to cancel").text(lang))
                : (confirmsInstead ? CheinCopy(zh: "全队停下", en: "Stop all").text(lang) : CheinCopy(zh: "按住", en: "Hold").text(lang),
                   confirmsInstead ? CheinCopy(zh: "轻点确认", en: "Tap to confirm").text(lang) : CheinCopy(zh: "全队停下", en: "Stop everyone").text(lang))
        case .sending:
            return (CheinCopy(zh: "正在发", en: "Sending").text(lang), "")
        case .stopped(let at, _):
            return (CheinCopy(zh: "停下了", en: "Stopped").text(lang), at)
        case .failed:
            return (CheinCopy(zh: "没发出去", en: "Not sent").text(lang), "")
        }
    }

    private var face: some View {
        ZStack {
            Circle().fill(stopped ? CheinColor.primaryText : CheinColor.surface)
            Circle().stroke(CheinColor.raised, lineWidth: 8).padding(4)
            Circle()
                .trim(from: 0, to: stopped ? 1 : progress)
                .stroke(stopped ? CheinColor.primaryFill : CheinColor.textPrimary, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(4)
            VStack(spacing: 2) {
                Text(titles.0)
                    .font(.chein(.title1, weight: .heavy))
                    .foregroundStyle(stopped ? CheinColor.primaryFill : CheinColor.textPrimary)
                if !titles.1.isEmpty {
                    Text(titles.1)
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(24)
        }
        .frame(width: ring, height: ring)
        .contentShape(Circle())
    }

    @ViewBuilder private var circle: some View {
        if stopped || store.stop == .sending {
            face
                .accessibilityElement(children: .combine)
        } else if confirmsInstead {
            Button { confirming = true } label: { face }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "全队停下", en: "Stop everyone").text(lang)))
                .accessibilityHint(Text(CheinCopy(zh: "会先问一次", en: "Asks to confirm first").text(lang)))
        } else {
            face
                .onLongPressGesture(minimumDuration: LeadGroupHold.duration, maximumDistance: 60, perform: {
                    completed = true
                    progress = 1
                    holdTick += 1
                    send()
                }, onPressingChanged: { pressing in
                    if pressing {
                        completed = false
                        withAnimation(.linear(duration: LeadGroupHold.duration)) { progress = 1 }
                    } else {
                        // Let go early: the ring springs back. A finished hold keeps it full.
                        Task { @MainActor in
                            if !completed { withAnimation(.easeOut(duration: 0.2)) { progress = 0 } }
                        }
                    }
                })
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "按住 0.8 秒，全队停下", en: "Hold 0.8 seconds to stop everyone").text(lang)))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { confirming = true }
        }
    }

    // MARK: message and action

    private var message: some View {
        let text: String
        switch store.stop {
        case .ready, .sending:
            text = CheinCopy(zh: "「原地等我」会发给 \(store.total) 个人", en: "“Wait where you are” goes to \(store.total) people").text(lang)
        case .stopped(_, let recipients):
            text = recipients.map { n in
                CheinCopy(zh: "「原地等我」已发给 \(n) 个人", en: "“Wait where you are” went to \(n) people").text(lang)
            } ?? CheinCopy(zh: "「原地等我」已发出", en: "“Wait where you are” was sent").text(lang)
        case .failed:
            text = CheinCopy(zh: "消息没发出去\n先大声喊大家停下", en: "The message was not sent.\nCall out to the group now.").text(lang)
        }
        return Text(text)
            .font(.chein(.body))
            .foregroundStyle(ink2)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder private var action: some View {
        switch store.stop {
        case .stopped:
            VStack(spacing: 8) {
                Button {
                    Task {
                        resumeFailed = !(await store.resume())
                        if !resumeFailed { progress = 0; completed = false }
                    }
                } label: {
                    Text(CheinCopy(zh: "继续走", en: "Walk on").text(lang))
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .environment(\.colorScheme, .light)
                if resumeFailed {
                    Text(CheinCopy(zh: "「继续走」没发出去，再试一次", en: "“Walk on” was not sent. Try again.").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(ink2)
                        .multilineTextAlignment(.center)
                }
            }
        case .failed:
            Button {
                send()
            } label: {
                Text(CheinCopy(zh: "再发一次", en: "Send again").text(lang))
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        case .ready, .sending:
            EmptyView()
        }
    }

    private func send() {
        Task {
            await store.sendStop()
            if case .failed = store.stop { progress = 0; completed = false }
            resultTick += 1
        }
    }

    // MARK: phone numbers

    /// The event's region only; the phone's region setting says nothing about where the group is.
    private var region: String? { store.evening?.region }

    private var calls: some View {
        let numbers = LeadGroupEmergency.numbers(region: region)
        return VStack(spacing: 0) {
            ForEach(Array(numbers.enumerated()), id: \.offset) { index, number in
                if index > 0 { divider }
                callButton(title: number.digits, detail: number.label.text(lang), phone: number.digits)
            }
            if numbers.isEmpty {
                Text(LeadGroupEmergency.localLine.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(ink2)
                    .frame(maxWidth: .infinity, minHeight: callRow, alignment: .leading)
            }
            divider
            if let phone = store.evening?.dutyPhone, LeadGroupEmergency.telURL(phone) != nil {
                callButton(title: store.evening?.dutyName ?? CheinCopy(zh: "值班", en: "Duty").text(lang),
                           detail: CheinCopy(zh: "俱乐部值班", en: "Club duty phone").text(lang), phone: phone)
            } else {
                HStack {
                    Text(CheinCopy(zh: "没有值班电话", en: "No duty phone").text(lang))
                    Spacer(minLength: 8)
                    Text(CheinCopy(zh: "俱乐部没留", en: "Club left none").text(lang))
                        .font(.chein(.subhead))
                }
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(minHeight: callRow)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .background(card, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    private var divider: some View {
        Rectangle().fill(ink.opacity(0.12)).frame(height: 1).accessibilityHidden(true)
    }

    private func callButton(title: String, detail: String, phone: String) -> some View {
        Button {
            if let url = LeadGroupEmergency.telURL(phone) { openURL(url) }
        } label: {
            HStack(spacing: 13) {
                Image(systemName: "phone")
                    .font(.chein(.body))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                Spacer(minLength: 8)
                Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(ink2)
            }
            .foregroundStyle(ink)
            .frame(minHeight: callRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(CheinCopy(zh: "打给 \(title)，\(detail)", en: "Call \(title), \(detail)").text(lang)))
    }
}
