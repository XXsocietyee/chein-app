import Foundation
import SwiftUI
import CheinDesign

private func studioBranchMapNumbers(_ numbers: [Int]) -> String {
    numbers.isEmpty ? "无" : numbers.map { String($0) }.joined(separator: "、")
}

private extension StudioStory.Route {
    var studioBranchMapTitle: String {
        switch self {
        case .both: return "共同"
        case .first: return "路线一"
        case .second: return "路线二"
        }
    }
}

struct StudioBranchMapModel {
    typealias Path = StudioRehearsalPlan.Path

    struct Links: Equatable {
        var incoming = Set<Int>()
        var outgoing = Set<Int>()
        var endsHere = false

        var isSplit: Bool { outgoing.count + (endsHere ? 1 : 0) > 1 }
        var isMerge: Bool { incoming.count > 1 }

        var summary: String {
            let left = incoming.isEmpty ? "起点" : studioBranchMapNumbers(incoming.sorted())
            var right = outgoing.isEmpty ? "终点" : studioBranchMapNumbers(outgoing.sorted())
            if endsHere && !outgoing.isEmpty { right += "、终点" }
            return "入边 \(left)　出边 \(right)"
        }
    }

    struct Estimate {
        let characters: Int
        let tasks: Int
        let longestLoad: [Int]
        let gestures: [Int]
        let skipped: [Int]

        var density: Double? {
            characters > 0 ? Double(tasks) * 1000 / Double(characters) : nil
        }

        var summary: String {
            let value = density.map { String(format: "%.1f", $0) } ?? "无法计算"
            return "阅读约 \(characters) 字 · \(tasks) 次任务 · 每千字任务数 \(value)"
        }
    }

    let story: StudioStory
    let paths: [Path]
    let links: [Int: Links]
    let issues: [String]
    private let lengths: [Int]

    static func connect(_ paths: [Path]) -> [Int: Links] {
        var result = [Int: Links]()
        for path in paths {
            for (from, to) in zip(path.numbers, path.numbers.dropFirst()) {
                result[from, default: Links()].outgoing.insert(to)
                result[to, default: Links()].incoming.insert(from)
            }
            if let last = path.numbers.last {
                result[last, default: Links()].endsHere = true
            }
        }
        return result
    }

    init(_ story: StudioStory) {
        self.story = story
        let routes = StudioRehearsalPlan(story: story).routes
        let graph = Self.connect(routes)
        paths = routes
        links = graph
        lengths = story.scenes.map { $0.prompt.count + $0.payoff.count }

        var problems = [String]()
        var firstNumber = [UUID: Int]()
        var hasFork = false
        if story.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            problems.append("请填写主题名称")
        }
        if story.scenes.isEmpty { problems.append("请添加一个场景") }
        if let issue = story.routeIssue { problems.append("路线冲突 · " + issue) }
        if routes.isEmpty {
            problems.append("共同分支超过上限 \(StudioStory.maximumForks)，暂时无法计算可达性。")
        }
        for (index, scene) in story.scenes.enumerated() {
            let number = index + 1
            let prefix = "第 \(number) 场 · "
            if let first = firstNumber[scene.id] {
                problems.append(prefix + "与第 \(first) 场编号重复")
            } else {
                firstNumber[scene.id] = number
            }
            if scene.game == .fork {
                if scene.route == .both { hasFork = true }
                else { problems.append(prefix + "错支，分支选择必须设为共同") }
            } else if !hasFork && scene.route != .both {
                problems.append(prefix + "缺少前置的共同分支选择")
            }
            if !routes.isEmpty && graph[number] == nil {
                problems.append(prefix + "所有路径均不可达")
            }
            if let issue = scene.issue { problems.append(prefix + issue) }
            if scene.game == .partners || (scene.game == .field && scene.items == "director") {
                if [scene.clueA, scene.clueB].contains(where: {
                    $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                }) {
                    problems.append(prefix + "漏证风险，双线线索尚未填全")
                }
            }
        }
        issues = problems
    }

    func estimate(_ path: Path) -> Estimate {
        let numbers = path.numbers.filter { $0 > 0 && $0 <= story.scenes.count }
        let visited = Set(numbers)
        let demanding = Set(path.cooperative + path.spatial + path.fieldCandidates)
        var characters = 0
        var gestures = [Int]()
        var run = [Int]()
        var longest = [Int]()
        for number in numbers {
            characters += lengths[number - 1]
            let game = story.scenes[number - 1].game
            let gesture = game == .shake || game == .scratch || game == .find
            if gesture { gestures.append(number) }
            if demanding.contains(number) || gesture || game == .order {
                run.append(number)
                if run.count > longest.count { longest = run }
            } else {
                run.removeAll(keepingCapacity: true)
            }
        }
        return Estimate(characters: characters, tasks: numbers.count,
                        longestLoad: longest.count > 1 ? longest : [], gestures: gestures,
                        skipped: links.keys.filter { !visited.contains($0) }.sorted())
    }
}

struct StudioBranchMapEdit {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    let number: Int
    let before: StudioStory
    let after: StudioStory

    init(_ story: StudioStory, number: Int, to route: StudioStory.Route) throws {
        guard number > 0, number <= story.scenes.count else {
            throw Failure(message: "场景编号无效，请重新选择。")
        }
        let index = number - 1
        let scene = story.scenes[index]
        guard story.scenes.filter({ $0.id == scene.id }).count == 1 else {
            throw Failure(message: "该场景编号重复，请先在编辑器修正重号。")
        }
        guard scene.route != route else {
            throw Failure(message: "该场景已经属于所选路线。")
        }
        var candidate = story
        candidate.scenes[index].route = route
        if let issue = candidate.routeIssue { throw Failure(message: issue) }
        self.number = number
        before = story
        after = candidate
    }

    func undo(in current: StudioStory) throws -> StudioStory {
        guard current == after else {
            throw Failure(message: "草稿已发生其他修改，无法安全撤回本次改线。")
        }
        return before
    }
}

@MainActor
struct StudioBranchMap: View {
    @Binding var story: StudioStory

    var body: some View {
        StudioBranchMapPanel(story: $story, map: StudioBranchMapModel(story))
            .navigationTitle("剧情路线图")
            .navigationBarTitleDisplayMode(.inline)
    }
}

@MainActor
private struct StudioBranchMapPanel: View {
    @Binding var story: StudioStory
    let map: StudioBranchMapModel
    @State private var filter: StudioRouteKey?
    @State private var selected = 1
    @State private var lastEdit: StudioBranchMapEdit?
    @State private var failure: String?
    @State private var showIssues = false

    var body: some View {
        let current = map.paths.first { $0.id == filter }
        let graph = current.map { StudioBranchMapModel.connect([$0]) } ?? map.links
        let numbers = current?.numbers ?? map.story.scenes.indices.map { $0 + 1 }
        ScrollViewReader { proxy in
            List {
                Section("路径与检查") {
                    Picker("查看路径", selection: Binding<StudioRouteKey?>(
                        get: { current?.id }, set: { filter = $0 }
                    )) {
                        Text("全部路径").tag(StudioRouteKey?.none)
                        ForEach(map.paths) { path in
                            Text(verbatim: path.id.title + " · " + path.name).tag(Optional(path.id))
                        }
                    }
                    if map.issues.isEmpty {
                        Label("未发现结构冲突", systemImage: "checkmark.circle")
                    } else {
                        DisclosureGroup(isExpanded: $showIssues) {
                            ForEach(map.issues.indices, id: \.self) { index in
                                Text(verbatim: map.issues[index])
                            }
                        } label: {
                            Label {
                                Text(verbatim: "全图诊断 \(map.issues.count) 项")
                            } icon: { Image(systemName: "exclamationmark.triangle") }
                        }
                    }
                    if !map.paths.isEmpty && !map.story.scenes.isEmpty {
                        DisclosureGroup("路径明细与编辑估算") {
                            Text("按剧情和回应的字符数估算阅读量，每场计一次任务。合作、到场候选、空间互动、排序、找物、刮卡和摇动计入高负荷段。估算不代表实际难度。")
                                .font(.footnote)
                            ForEach(current.map { [$0] } ?? map.paths) { path in
                                report(path)
                            }
                        }
                    }
                }
                if !map.story.scenes.isEmpty {
                    editor(min(max(1, selected), map.story.scenes.count), current: current)
                }
                Section("剧情图 · 按原场景编号排列") {
                    ForEach(numbers, id: \.self) { number in
                        Button {
                            selected = number
                            failure = nil
                            proxy.scrollTo("studioBranchMapEditor", anchor: .top)
                        } label: {
                            node(number, links: graph[number])
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("选择此场景并查看改线选项")
                    }
                }
            }.cheinListSkin()
        }
    }

    private func node(_ number: Int, links: StudioBranchMapModel.Links?) -> some View {
        let scene = map.story.scenes[number - 1]
        let split = links?.isSplit == true ? " · 分叉" : ""
        let merge = links?.isMerge == true ? " · 汇合" : ""
        return VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: "第 \(number) 场 · \(scene.game.label) · \(scene.route.studioBranchMapTitle)" + split + merge)
                .font(.headline)
            Text(verbatim: links?.summary ?? (map.paths.isEmpty ? "可达性待检查" : "不可达"))
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected == number ? .isSelected : [])
    }

    private func editor(_ number: Int, current: StudioBranchMapModel.Path?) -> some View {
        let scene = map.story.scenes[number - 1]
        return Section("场景改线") {
            Picker("选择场景", selection: Binding(
                get: { number }, set: { selected = $0; failure = nil }
            )) {
                ForEach(map.story.scenes.indices, id: \.self) { index in
                    Text(verbatim: "第 \(index + 1) 场").tag(index + 1)
                }
            }
            .id("studioBranchMapEditor")
            node(number, links: map.links[number])
            if let current, !current.numbers.contains(number) {
                Text("当前路径不经过此场，上方显示全图关系。").font(.footnote)
            }
            HStack {
                ForEach(StudioStory.Route.allCases, id: \.self) { route in
                    Button {
                        do {
                            guard story == map.story else {
                                throw StudioBranchMapEdit.Failure(message: "草稿已更新，请重新选择场景。")
                            }
                            let edit = try StudioBranchMapEdit(story, number: number, to: route)
                            story = edit.after
                            lastEdit = edit
                            failure = nil
                        } catch { failure = error.localizedDescription }
                    } label: {
                        Text(verbatim: route.studioBranchMapTitle)
                    }
                    .disabled(scene.route == route || (scene.game == .fork && route != .both))
                    .accessibilityLabel(Text(verbatim: "改为" + route.studioBranchMapTitle))
                }
            }
            .buttonStyle(.cheinSecondary)
            if scene.game == .fork { Text("分支选择只能设为共同。").font(.footnote) }
            if let edit = lastEdit {
                Button {
                    do {
                        story = try edit.undo(in: story)
                        selected = edit.number
                        lastEdit = nil
                        failure = nil
                    } catch { failure = error.localizedDescription }
                } label: {
                    Text(verbatim: "撤回第 \(edit.number) 场的本次改线")
                }
            }
            if let failure {
                Text(verbatim: failure).foregroundStyle(.red)
                Button("重新检查草稿") {
                    self.failure = story.issue
                    showIssues = !map.issues.isEmpty
                }
            }
        }
    }

    private func report(_ path: StudioBranchMapModel.Path) -> some View {
        let value = map.estimate(path)
        return VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: path.id.title + " · " + path.name).font(.headline)
            Text(verbatim: path.numbers.map { String($0) }.joined(separator: " → "))
                .accessibilityLabel(Text(verbatim: "依次经过场景 " + studioBranchMapNumbers(path.numbers)))
            Text(verbatim: value.summary)
            Text(verbatim: "合作场 " + studioBranchMapNumbers(path.cooperative))
            Text(verbatim: "最长连续高负荷段 " + studioBranchMapNumbers(value.longestLoad))
            Text(verbatim: "到场候选 " + studioBranchMapNumbers(path.fieldCandidates)
                 + " · 仅档案 " + studioBranchMapNumbers(path.archiveOnly))
            Text(verbatim: "空间互动 " + studioBranchMapNumbers(path.spatial)
                 + " · 动作或视觉操作 " + studioBranchMapNumbers(value.gestures))
            if !path.cooperative.isEmpty { Text("请核对双人协作条件。") }
            if !path.fieldCandidates.isEmpty || !path.spatial.isEmpty {
                Text("请核对通行条件和空间提示的可及性。")
            }
            if !value.gestures.isEmpty { Text("请核对点按替代、读屏说明和操作负担。") }
            if value.skipped.isEmpty {
                Text("漏证复核 · 此路径经过全部可达场景。")
            } else {
                Text(verbatim: "漏证复核 · 未经过第 " + studioBranchMapNumbers(value.skipped)
                     + " 场。请核对后文是否依赖这些场景的证据。")
            }
            Text("当前数据没有证据依赖声明，跨场漏证需人工确认。")
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
        .padding(.vertical, 4)
    }
}
