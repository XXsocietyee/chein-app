import SwiftUI
import CheinDesign
import UniformTypeIdentifiers

@MainActor struct StudioRouteSurvey: View {
    let story: StudioStory

    var body: some View {
        Group {
            if let issue = story.issue {
                Text(verbatim: issue)
            } else {
                SurveyForm(story: story, paths: StudioRehearsalPlan(story: story).routes)
                    .id(try? Worksheet(story).digest)
            }
        }
        .navigationTitle("路线与实测")
        .privacySensitive()
    }
}

private typealias Worksheet = StudioRouteSurveyRecord

private struct SurveyFile: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    let text: String
    init(_ text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws { throw CocoaError(.fileReadUnsupportedScheme) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

@MainActor private struct SurveyForm: View {
    let story: StudioStory
    let paths: [Worksheet.Path]
    @State private var sheet: Worksheet?
    @State private var index = 0
    @State private var message = ""
    @State private var document: SurveyFile?
    @State private var exporting = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Form {
            if let value = Binding($sheet), paths.indices.contains(index) {
                Section {
                    Picker("可达路线", selection: $index) {
                        ForEach(paths.indices, id: \.self) { offset in
                            Text(verbatim: paths[offset].id.title).tag(offset)
                        }
                    }
                    SurveyDigits(title: "出发时刻", text: value.start)
                    SurveyDigits(title: "全程目标分钟", text: value.goal)
                } footer: {
                    Text("按现场当地同一天填写四位时刻，如 0930、2400。转场从前一处现场计起，不计去程和返程。共同场次与同向步行段共用样本。")
                }
                let path = paths[index]
                TimelineView(.periodic(from: .now, by: 60)) { tick in
                    summary(value.wrappedValue.report(path, now: tick.date))
                }
                Section {
                    ForEach(Worksheet.rows(path)) { row in
                        SurveyRow(row: row, story: story, sample: Binding(
                            get: { value.wrappedValue.samples[row.id] ?? .init() },
                            set: { value.wrappedValue.samples[row.id] = $0; message = "记录已修改，请保存。" }
                        ))
                    }
                } header: { Text("按行程填写") }
                footer: { Text("请停稳后记录。现场关闭、过街危险或天气恶劣时停止实走，改查档或更换地点。仅作自查，不改变发布状态。") }
                Section {
                    Button("保存本机记录") {
                        do {
                            try value.wrappedValue.save()
                            message = "已保存本版草稿的记录。"
                        } catch { message = "保存失败，请解锁后检查本机空间。" }
                    }.accessibilityIdentifier("studio.survey.save")
                    Button("导出全部路线核对清单") {
                        document = SurveyFile(value.wrappedValue.checklist(paths))
                        exporting = true
                    }.accessibilityIdentifier("studio.survey.export")
                    if !message.isEmpty { Text(verbatim: message) }
                } footer: { Text("清单只列场号、测量数值与核对项。改稿后需重新采样。") }
            } else if !message.isEmpty { Text(verbatim: message) }
        }.cheinListSkin()
        .opacity(phase == .active ? 1 : 0)
        .onAppear {
            guard sheet == nil else { return }
            message = ""
            do { sheet = try Worksheet.load(story) }
            catch { message = "无法读取此次草稿核对单，请检查草稿和本机存储。" }
        }
        .onChange(of: sheet?.start) { old, _ in if old != nil { message = "记录已修改，请保存。" } }
        .onChange(of: sheet?.goal) { old, _ in if old != nil { message = "记录已修改，请保存。" } }
        .fileExporter(isPresented: $exporting, document: document, contentType: .plainText,
                      defaultFilename: "route-checklist") { result in
            document = nil
            if case .failure(let error) = result, (error as? CocoaError)?.code != .userCancelled {
                message = "清单未导出，请检查存储空间。"
            }
        }
    }

    private func summary(_ report: Worksheet.Report) -> some View {
        Section {
            Text(verbatim: report.summary).font(.headline)
            DisclosureGroup("风险 \(report.risks.count) · 待核 \(report.pending.count)") {
                ForEach(report.risks + report.pending, id: \.self) { item in Text(verbatim: item) }
            }
            DisclosureGroup("逐场到离与来源") {
                ForEach(report.details.indices, id: \.self) { i in
                    Text(verbatim: String(report.details[i].prefix { !$0.isNewline }))
                }
            }
        }
    }
}

@MainActor private struct SurveyDigits: View {
    let title: String
    @Binding var text: String
    var bound = 4

    var body: some View {
        LabeledContent {
            TextField("未知", text: Binding(get: { text }, set: { next in
                text = next.count <= bound && next.utf8.allSatisfy({ (48...57).contains($0) }) ? next : ""
            }))
            .multilineTextAlignment(.trailing).keyboardType(.numberPad)
        } label: { Text(verbatim: title) }
    }
}

@MainActor private struct SurveyRow: View {
    let row: Worksheet.Row
    let story: StudioStory
    @Binding var sample: Worksheet.Sample

    /// Changing observations invalidates the previous manual attestation.
    private func edit<T>(_ key: WritableKeyPath<Worksheet.Sample, T>) -> Binding<T> {
        Binding(get: { sample[keyPath: key] }, set: {
            sample[keyPath: key] = $0
            sample.measuredAt = nil
            sample.reviewThrough = nil
        })
    }

    var body: some View {
        DisclosureGroup(row.heading) {
            if row.archive {
                Text("仅查档。若改为实地，请先在编辑器替换地标、证据与答案，重新核验。")
            } else if row.field {
                Text(verbatim: story.scenes[row.number - 1].clueA)
                SurveyDigits(title: "开放", text: edit(\.opens))
                SurveyDigits(title: "闭场", text: edit(\.closes))
            }
            if let from = row.from {
                StudioRouteSurveyMap(origin: story.scenes[from - 1].clueA,
                                     destination: story.scenes[row.number - 1].clueA, estimate: $sample.estimate)
                if let estimate = sample.estimate {
                    Text("Apple 地图估计 \(estimate.metres) 米 · \(estimate.minutes) 分钟。手填数据优先。")
                }
                SurveyDigits(title: "步行米数", text: edit(\.metres), bound: 6)
            }
            SurveyDigits(title: row.from == nil ? "停留或游玩分钟" : "步行分钟", text: edit(\.minutes))
            if row.field || row.from != nil {
                Picker("实测环境", selection: edit(\.weather)) {
                    ForEach(Worksheet.Weather.allCases, id: \.self) { option in Text(verbatim: option.rawValue).tag(option) }
                }
            }
            ForEach(row.checks, id: \.self) { item in
                Picker(item.rawValue, selection: Binding(
                    get: { sample.checks[item] ?? .unknown },
                    set: { next in
                        var checks = sample.checks
                        checks[item] = next
                        edit(\.checks).wrappedValue = checks
                    }
                )) {
                    ForEach(Worksheet.Finding.allCases, id: \.self) { option in Text(verbatim: option.rawValue).tag(option) }
                }
            }
            if let date = sample.measuredAt {
                DatePicker("采样时间", selection: Binding(get: { date }, set: { sample.measuredAt = $0 }), in: ...Date())
                DatePicker("复核期限", selection: Binding(get: { sample.reviewThrough ?? date },
                           set: { sample.reviewThrough = $0 }), in: date...)
                Button("撤销实测标记") { sample.measuredAt = nil; sample.reviewThrough = nil }
            } else {
                Button(row.field || row.from != nil ? "确认本人现场实测" : "确认本人试玩计时") {
                    sample.measuredAt = Date()
                }
                .disabled(Worksheet.quantity(sample.minutes) == nil ||
                          (row.from != nil && Worksheet.quantity(sample.metres, limit: 999_999) == nil))
            }
            if sample.measuredAt != nil && sample.reviewThrough == nil { Text("请指定复核期限，未填按待核处理。") }
        }
        .accessibilityIdentifier("studio.survey.row.\(row.id)")
    }
}
