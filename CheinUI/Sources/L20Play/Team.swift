import CheinDesign
import SwiftUI

struct PlayLeadPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: session.state == "member" ? "我的队伍" : "领队台", trailing: .chat) {
            switch session.state {
            case "not-started":
                notStarted
            case "member":
                member
            case "verify":
                verify
            case "settle", "settled":
                settle
            default:
                leader
            }
        } bottom: {
            bar
        }
    }

    @ViewBuilder private var bar: some View {
        switch session.state {
        case "not-started":
            PButton("开局", haptic: .success) {
                session.roundStarted = true
                session.report("已开局 · 第一章对全队放出")
                session.setState("leader")
            }
        case "verify":
            PButton("扫码核销") { session.open("play-scan") }
        case "settled":
            PButton("看本局回顾") { session.open("play-recap", state: "orient") }
        case "settle":
            DangerButton(zh: "结束并结算") { session.dialog = .endSession }
        default:
            EmptyView()
        }
    }

    private var map: some View {
        ZStack {
            CheinColor.surface
            ForEach(Array(Squad.people.enumerated()), id: \.offset) { index, mate in
                VStack(spacing: CheinSpace.cardGap) {
                    Text(String(mate.name.prefix(1)))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                        .background(CheinColor.secondaryFill, in: Circle())
                    Txt(mate.name, style: .caption, weight: .semibold)
                }
                .position(x: PlayMeasure.map * (0.36 + CGFloat(index) * 0.08), y: PlayMeasure.map * (0.44 + CGFloat(index) * 0.06))
            }
        }
        .frame(height: PlayMeasure.map)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(Text(L20Copy.s("队伍足迹地图").text(lang)))
    }

    private var notStarted: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            map
            PlayCard {
                Txt("还没开局", style: .title3, weight: .bold)
                Txt("4 人里 3 人已到集合点。开局后计时开始，第一章对全队放出。")
            }
            .padding(.horizontal, CheinSpace.side)
            roster(showTicket: false)
        }
    }

    private var member: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            map
            PlayCard {
                Txt("第三章 · 老码头的灯", style: .footnote, weight: .semibold, role: .success)
                Txt("领队 老周 · 4 人同行。领队放出的站会出现在你的故事里。")
            }
            .padding(.horizontal, CheinSpace.side)
            PlayCard {
                Txt("最新广播", weight: .bold)
                Txt("19:50 在老码头 3 号门集合，等齐了一起开第四章。")
                Txt("老周 · 2 分钟前", style: .footnote, role: .secondary)
            }
            .padding(.horizontal, CheinSpace.side)
            roster(showTicket: false)
        }
    }

    private var leader: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            map
            PlayCard {
                HStack {
                    Txt("外滩夜行小队 · 4 人", weight: .bold)
                    Spacer(minLength: CheinSpace.side)
                    Txt("第三章进行中", style: .caption, weight: .semibold, role: .success)
                }
                Txt("黄线是全队的足迹，绿线是你的。林野离站 240 m。")
            }
            .padding(.horizontal, CheinSpace.side)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                tile("flag.checkered", session.roundStarted ? "已开局" : "开局", on: session.roundStarted) {
                    session.roundStarted = true
                    session.report("已开局")
                }
                tile("point.topleft.down.to.point.bottomright.curvepath", "解锁第四章", on: session.chapterUnlocked) {
                    session.dialog = .unlockChapter
                }
                tile("flag", "放出站点", on: false) { session.sheet = .releaseStops }
                tile("ticket", "核销门票", on: false) { session.setState("verify") }
                tile("megaphone", "广播", on: false) { session.sheet = .broadcast }
                tile("checkmark.seal", "集体结算", on: false) { session.setState("settle") }
            }
            .padding(.horizontal, CheinSpace.side)
            PlayCard {
                ForEach(Squad.people, id: \.name) { mate in
                    HStack(spacing: CheinSpace.cardGap) {
                        avatar(mate.name)
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Txt(mate.role.isEmpty ? mate.name : "\(mate.name) · \(mate.role)", en: mate.role.isEmpty ? L20Copy.s(mate.name).en : "\(L20Copy.s(mate.name).en) · \(L20Copy.s(mate.role).en)", weight: .semibold)
                            Txt("\(mate.status) · 门票\(mate.ticket)", en: "\(L20Copy.s(mate.status).en) · ticket \(L20Copy.s(mate.ticket).en)", style: .footnote, role: .secondary)
                        }
                        Spacer(minLength: 0)
                        Tap(action: { session.report(L20Copy.both("已提醒 \(mate.name)", "Reminded \(L20Copy.s(mate.name).en)")) }, haptic: .light) {
                            Image(systemName: "bell")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .accessibilityLabel(Text(L20Copy.both("提醒 \(mate.name)", "Remind \(L20Copy.s(mate.name).en)").text(lang)))
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var verify: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt("核销门票", style: .title2, weight: .bold).padding(.horizontal, CheinSpace.side)
            Txt("扫队员的入场码，或在下面直接确认。").padding(.horizontal, CheinSpace.side)
            PlayCard {
                ForEach(Squad.people, id: \.name) { mate in
                    HStack(spacing: CheinSpace.cardGap) {
                        avatar(mate.name)
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Txt(mate.name, weight: .semibold)
                            Txt("标准票 · ¥39", style: .footnote, role: .secondary)
                        }
                        Spacer(minLength: 0)
                        if session.verified.contains(mate.name) {
                            Txt("已核销", style: .caption, weight: .semibold, role: .success)
                        } else {
                            PButton("核销", haptic: .success) {
                                session.verified.insert(mate.name)
                                session.report(L20Copy.both("已核销 \(mate.name)", "\(L20Copy.s(mate.name).en) is redeemed"))
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var settle: some View {
        let done = session.state == "settled"
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt(done ? "已集体结算" : "集体结算", style: .title2, weight: .bold).padding(.horizontal, CheinSpace.side)
            Txt(done ? "奖励已发到每个人的漫游护照。" : "结束这一局，按全队进度给每人发奖励。没走完的人会按完成的站数结算。")
                .padding(.horizontal, CheinSpace.side)
            PlayCard {
                KV(key: "全队用时", value: "1:42:05")
                KV(key: "完成站数", value: "11 / 12")
                KV(key: "每人奖励", value: "5 枚城瘾 · 120 城币")
                KV(key: "未完成", value: "林野 · 差 1 站")
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func roster(showTicket: Bool) -> some View {
        PlayCard {
            ForEach(Squad.people, id: \.name) { mate in
                HStack(spacing: CheinSpace.cardGap) {
                    avatar(mate.name)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Txt(mate.role.isEmpty ? mate.name : "\(mate.name) · \(mate.role)", en: mate.role.isEmpty ? L20Copy.s(mate.name).en : "\(L20Copy.s(mate.name).en) · \(L20Copy.s(mate.role).en)", weight: .semibold)
                        Txt(mate.status, style: .footnote, role: .secondary)
                    }
                    Spacer(minLength: 0)
                    if session.state == "not-started" {
                        Txt(mate.here ? "已到" : "路上", style: .caption, weight: .semibold, role: mate.here ? .success : .warning)
                    }
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func avatar(_ name: String) -> some View {
        Text(String(name.prefix(1)))
            .font(.chein(.caption, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .background(CheinColor.secondaryFill, in: Circle())
    }

    private func tile(_ system: String, _ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .medium) {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: system)
                    .font(.chein(.title3, weight: .semibold))
                Txt(title, style: .footnote, weight: .semibold, role: on ? .success : .primary, align: .center)
            }
            .foregroundStyle(on ? CheinColor.success : CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .padding(CheinSpace.side)
            .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .accessibilityLabel(Text(L20Copy.s(title).text(lang)))
    }
}

struct BroadcastSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    private let presets = ["集合了，快到老码头", "下一章开了", "注意安全，靠右走", "十分钟后结束"]

    @ViewBuilder var body: some View {
        SheetScaffold(title: "广播给全队", complete: !session.broadcastText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, missing: "先写下要广播的内容", onConfirm: {
            session.sheet = nil
            session.report("已广播 · 4 人收到")
        }) {
            Flow {
                ForEach(presets, id: \.self) { line in
                    CheinChip(L20Copy.s(line).text(lang), isOn: session.broadcastText == line) {
                        session.broadcastText = line
                    }
                }
            }
            Txt("内容", style: .footnote, weight: .semibold, role: .secondary)
            NoteField(prompt: "例如：19:50 在老码头 3 号门集合", text: $session.broadcastText, minHeight: CheinSpace.fieldHeight * 2)
        }
    }
}

struct ReleaseSheet: View {
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        SheetScaffold(title: "放出站点") {
            ForEach(Array(Squad.stops.enumerated()), id: \.offset) { index, name in
                let open = session.released.contains(index)
                Tap(action: {
                    if open { session.released.remove(index); session.report(L20Copy.both("已收回 \(name)", "\(L20Copy.s(name).en) is held back")) }
                    else { session.released.insert(index); session.report(L20Copy.both("已放出 \(name)", "\(L20Copy.s(name).en) is released")) }
                }, haptic: .selection) {
                    HStack {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Txt("第 \(index + 1) 站 · \(name)", en: "Stop \(index + 1) · \(L20Copy.s(name).en)", weight: .semibold)
                            Txt(open ? "已放出" : "未放出 · 队员看不到", style: .footnote, role: .secondary)
                        }
                        Spacer(minLength: CheinSpace.side)
                        Image(systemName: open ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(open ? CheinColor.success : CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
            }
        }
    }
}

struct PlaySensorPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: nav) {
            switch session.state {
            case "list": list
            case "done": done
            case "compass": CompassTask()
            case "shake": ShakeTask()
            case "quiet": QuietTask()
            case "steps": StepsTask()
            case "facedown": FacedownTask()
            case "tilt": TiltTask()
            default: list
            }
        } bottom: {
            bar
        }
    }

    private var nav: String {
        if session.state == "list" { return "体感小游戏" }
        return Sensors.kits.first { $0.id == session.state }?.title ?? "完成"
    }

    @ViewBuilder private var bar: some View {
        if session.state == "done" {
            VStack(spacing: CheinSpace.cardGap) {
                PButton("再玩一个") { session.setState("list") }
                PButton("回到故事", kind: .secondary) { session.open("play-session", state: "story", outcome: "已打开故事") }
            }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt("有的站要用手机本身来解：方向、晃动、声音、步数。原生 App 会读真实的传感器，这里用按钮和拖动模拟。")
                .padding(.horizontal, CheinSpace.side)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 2), spacing: CheinSpace.cardGap) {
                ForEach(Sensors.kits, id: \.id) { kit in
                    Tap(action: { session.setState(kit.id) }, haptic: .selection) {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Spacer(minLength: 0)
                            Txt(kit.title, weight: .semibold)
                            Txt(kit.detail, style: .footnote, role: .secondary)
                            if session.sensorDone.contains(kit.id) {
                                Txt("已完成", style: .caption, weight: .semibold, role: .success)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.sectionTop, alignment: .leading)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var done: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: "checkmark.circle.fill")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.success)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            Txt("这一关过了", style: .title2, weight: .bold, align: .center)
            Txt("线索已放进本局线索。", role: .secondary, align: .center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct CompassTask: View {
    @EnvironmentObject private var session: L20Session
    @State private var heading = 130

    @ViewBuilder var body: some View {
        let head = ((360 - heading) % 360 + 360) % 360
        let off = abs(((head + 540) % 360) - 180)
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            brief("指南针", "转到正北，找到钟楼的方向")
            ZStack {
                Circle().fill(CheinColor.surface)
                Text("北").font(.chein(.footnote, weight: .bold)).foregroundStyle(CheinColor.textSecondary).offset(y: -CheinSpace.rowHeight)
                Text("东").font(.chein(.footnote, weight: .bold)).foregroundStyle(CheinColor.textSecondary).offset(x: CheinSpace.rowHeight)
                Text("南").font(.chein(.footnote, weight: .bold)).foregroundStyle(CheinColor.textSecondary).offset(y: CheinSpace.rowHeight)
                Text("西").font(.chein(.footnote, weight: .bold)).foregroundStyle(CheinColor.textSecondary).offset(x: -CheinSpace.rowHeight)
                Capsule().fill(CheinColor.sealInk).frame(width: CheinRadius.xs, height: CheinSpace.rowHeight)
                Txt("钟楼", style: .caption, weight: .bold, role: .success).offset(y: CheinSpace.rowHeight + CheinSpace.side)
            }
            .rotationEffect(.degrees(Double(heading)))
            .frame(width: PlayMeasure.tile, height: PlayMeasure.tile)
            .frame(maxWidth: .infinity)
            .accessibilityValue(Text("\(head)"))
            Txt(off <= 10 ? "朝向正北 · 对准钟楼了" : "朝向 \(head)° · 离目标还差 \(off)°", en: off <= 10 ? "Facing north · the clock tower is ahead" : "Heading \(head)° · \(off)° off the target")
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            HStack(spacing: CheinSpace.cardGap) {
                PButton("向左转", kind: .secondary, haptic: .selection) { turn(-30, off: off) }
                PButton("向右转", kind: .secondary, haptic: .selection) { turn(30, off: off) }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func turn(_ delta: Int, off: Int) {
        heading += delta
        let head = ((360 - heading) % 360 + 360) % 360
        let next = abs(((head + 540) % 360) - 180)
        if next <= 10 { finish("找到钟楼的方向") }
    }

    private func finish(_ title: String) {
        session.sensorDone.insert("compass")
        session.report(title)
        session.setState("done")
    }
}

struct ShakeTask: View {
    @EnvironmentObject private var session: L20Session
    @State private var power = 0

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            brief("摇一摇", "用力摇，把信从瓶里摇出来")
            Circle()
                .fill(CheinColor.sealInk)
                .frame(width: CheinSpace.rowHeight + CheinSpace.sectionTop, height: CheinSpace.rowHeight + CheinSpace.sectionTop)
                .frame(maxWidth: .infinity, minHeight: PlayMeasure.tile)
            ProgressView(value: Double(power), total: 100)
                .tint(CheinColor.success)
                .frame(minHeight: CheinHit.minimum)
                .accessibilityLabel(Text(L20Copy.s("摇晃进度").zh))
            PButton("摇（连点）", haptic: .light) {
                power = min(100, power + 14)
                if power >= 100 {
                    session.sensorDone.insert("shake")
                    session.report("信摇出来了")
                    session.setState("done")
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct QuietTask: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var left = 10
    @State private var holding = false
    @State private var note = "保持安静 · 10"

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            brief("静默", "保持安静 10 秒，听见老码头的钟")
            HStack(alignment: .bottom, spacing: CheinSpace.cardGap) {
                ForEach(0..<8, id: \.self) { _ in
                    Capsule()
                        .fill(CheinColor.accent)
                        .frame(width: CheinRadius.xs, height: holding ? CheinSpace.side : CheinSpace.rowHeight)
                }
            }
            .frame(maxWidth: .infinity, minHeight: PlayMeasure.tile, alignment: .center)
            .animation(CheinMotion.press, value: holding)
            Txt(note, en: holding ? "Stay quiet · \(left)" : L20Copy.s(note).en)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            Text(L20Copy.s("按住保持安静").text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.primaryFill, in: Capsule())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if !holding { holding = true; left = 10; note = "保持安静 · 10" }
                        }
                        .onEnded { _ in
                            if left > 0 {
                                holding = false
                                left = 10
                                note = "有声音，重新开始 · 10"
                            }
                        }
                )
        }
        .padding(.horizontal, CheinSpace.side)
        .task(id: holding) {
            guard holding else { return }
            while left > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled || !holding { return }
                left -= 1
                note = "保持安静 · \(left)"
            }
            session.sensorDone.insert("quiet")
            session.report("听见了钟声")
            session.setState("done")
        }
    }
}

struct StepsTask: View {
    @EnvironmentObject private var session: L20Session
    @State private var count = 0

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            brief("数步数", "沿河走 120 步")
            VStack {
                Txt("\(count)", en: "\(count)", style: .largeTitle, weight: .bold, align: .center)
                Txt("/ 120 步", en: "/ 120 steps", role: .secondary, align: .center)
            }
            .frame(maxWidth: .infinity, minHeight: PlayMeasure.tile)
            PButton("走几步（模拟）", haptic: .light) {
                count = min(120, count + 24)
                if count >= 120 {
                    session.sensorDone.insert("steps")
                    session.report("沿河走完 120 步")
                    session.setState("done")
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct FacedownTask: View {
    @EnvironmentObject private var session: L20Session
    @State private var down = false
    @State private var left = 15
    @State private var note = "把手机扣下 · 15 秒"

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            brief("扣下手机", "把手机扣在桌上 15 秒，像在等一封信")
            Image(systemName: "iphone")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: PlayMeasure.tile)
                .rotation3DEffect(.degrees(down ? 180 : 0), axis: (x: 1, y: 0, z: 0))
                .animation(CheinMotion.pop, value: down)
            Txt(note)
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            PButton("扣下手机（模拟）", enabled: !down, haptic: .medium) { down = true }
        }
        .padding(.horizontal, CheinSpace.side)
        .task(id: down) {
            guard down else { return }
            var n = 15
            while n > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                n -= 1
                left = n
                note = n == 0 ? "信到了" : "等信中 · \(n)"
            }
            session.sensorDone.insert("facedown")
            session.report("等到一封信")
            session.setState("done")
        }
    }
}

struct TiltTask: View {
    @EnvironmentObject private var session: L20Session
    @State private var flipped = false

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            brief("翻转卡片", "把手机翻过来，看卡的背面")
            ZStack {
                CheinColor.surface
                if flipped {
                    Txt("印", style: .largeTitle, weight: .bold, role: .inverse)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(CheinColor.sealInk)
                } else {
                    Txt("正面", role: .secondary)
                }
            }
            .frame(height: PlayMeasure.tile)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
            .animation(CheinMotion.pop, value: flipped)
            PButton("翻转手机（模拟）", haptic: .rigid) {
                flipped = true
                session.sensorDone.insert("tilt")
                session.report("看见卡的背面")
                session.setState("done")
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

private func brief(_ title: String, _ detail: String) -> some View {
    PlayCard {
        Txt(title, weight: .bold)
        Txt(detail)
    }
}
