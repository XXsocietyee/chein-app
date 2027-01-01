import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// All gestures edit the same board. The shell owns the sole submit control.
struct QZEditor: View {
    let model: QZQuestionModel
    let skin: Skin
    let errorID: String?
    @Environment(\.dynamicTypeSize) private var size
    @ScaledMetric(relativeTo: .title2) private var cell: CGFloat = 50
    @State private var pictures: [String: QZImagePicture] = [:]

    private var q: QZQuestion { model.shell.question }
    private var board: QZArrangement { model.board }
    private var paint: QZBoardPaint { QZBoardPaint(skin) }
    private var cardInk: Color {
        Color(skin.look == .cyber || skin.look == .paper ? paint.ink : skin.ink)
    }
    private var radius: CGFloat {
        switch skin.look {
        case .paper: 8
        case .stardust: 22
        case .survival: 14
        case .cyber: 4
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch q.body {
            case let .choice(items):
                if let table = q.table { evidence(table) }
                else if skin.look.choiceStyle == .dot, size <= .large,
                        items.allSatisfy({ $0.text.count <= 8 && !$0.text.contains("\n") }) {
                    discRows(items)
                } else {
                    VStack(spacing: skin.look.choiceStyle == .dot ? 14 : 3) {
                        ForEach(items) { item in option(item) }
                    }
                }
            case let .image(items):
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: size.isAccessibilitySize ? 1 : 2), spacing: 12) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, item in picture(item, i) }
                }
            case let .story(step): ForEach(step.options) { item in option(item) }
            case let .order(items, _):
                ForEach(Array(board.order.enumerated()), id: \.element) { i, id in
                    if let item = items.first(where: { $0.id == id }) { orderRow(item, i) }
                }
            case let .spell(slots, pool): spell(slots, pool)
            case let .match(left, right): matching(left, right)
            case let .sorting(bins, items):
                if bins.count == 2, q.rounds == 0, !size.isAccessibilitySize {
                    twoColumns(items, left: bins[0], right: bins[1])
                } else {
                    ForEach(items) { item in category(item, bins) }
                }
            }
        }.buttonStyle(.plain)
    }

    @ViewBuilder private func surface(_ id: String, selected: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let light = Color(errorID == id ? skin.textWrong : paint.mark)
        let fill = Color(selected ? skin.control : skin.card)
        ZStack {
            switch skin.look {
            case .paper:
                Color(paint.surface)
                HStack {
                    Rectangle().frame(width: 2)
                    Spacer()
                    Rectangle().frame(width: 2)
                }.padding(.horizontal, 6).foregroundStyle(light.opacity(selected ? 1 : 0.36))
            case .cyber:
                Color(paint.surface)
                Rectangle().fill(selected ? light : Color(paint.wire).opacity(0.48))
                    .frame(height: 2).shadow(color: light, radius: selected ? 6 : 2)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            case .stardust:
                fill.opacity(0.84)
                LinearGradient(colors: [Color(skin.ink).opacity(0.10), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
            case .survival:
                LinearGradient(colors: [Color(skin.ink).opacity(0.13), .clear, Color(skin.ground).opacity(0.22)],
                               startPoint: .top, endPoint: .bottom).background(fill)
                Rectangle().fill(light).frame(width: 4).frame(maxWidth: .infinity, alignment: .leading)
            }
            if selected || errorID == id { light.opacity(0.13) }
        }
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func marker(_ id: String) -> some View {
        if errorID == id {
            Image(systemName: "xmark.circle.fill").foregroundStyle(Color(skin.textWrong)).accessibilityLabel("答错了")
        }
    }

    // The discs edit exactly the same A2 draft as the expanded text layout.
    private func discRows(_ items: [QZItem]) -> some View {
        VStack(spacing: 12) {
            ForEach(Array(stride(from: 0, to: items.count, by: 2)), id: \.self) { first in
                HStack(spacing: 14) {
                    ForEach(items[first..<min(first + 2, items.count)]) { item in
                        disc(item)
                    }
                }
            }
        }.frame(maxWidth: .infinity)
    }

    private func disc(_ item: QZItem) -> some View {
        let selected = board.selection.contains(item.id)
        let lamp = QZChoiceDotPage.lamp(skin.look)
        let steel = skin.look == .survival
        let fill = Color(selected ? lamp.ground : paint.surface)
        let ink = Color(selected ? lamp.ink : paint.ink)
        return Button { model.edit { $0.select(item.id, multi: q.isMulti) } } label: {
            Circle().fill(fill)
                .overlay {
                    if steel {
                        VStack(spacing: 0) {
                            ForEach(0..<9, id: \.self) { _ in
                                LinearGradient(colors: [.white.opacity(0.16), .clear, .black.opacity(0.1)],
                                               startPoint: .top, endPoint: .bottom)
                            }
                        }.clipShape(Circle())
                    }
                    VStack(spacing: 3) {
                        Text(verbatim: item.text).font(optionFont).multilineTextAlignment(.center)
                            .minimumScaleFactor(0.74)
                        if selected { Image(systemName: "checkmark").font(.headline).accessibilityHidden(true) }
                    }.foregroundStyle(ink).padding(17)
                }
                .overlay(alignment: .topTrailing) { marker(item.id) }
                .shadow(color: fill.opacity(steel ? 0 : 0.23), radius: 8)
                .aspectRatio(1, contentMode: .fit).frame(maxWidth: 148)
                .contentShape(Circle())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .id("qz.item." + item.id)
    }

    private func option(_ item: QZItem) -> some View {
        let selected = board.selection.contains(item.id)
        let dot = skin.look.choiceStyle == .dot
        let neon = skin.look == .cyber
        let glow = Color(paint.mark)
        return Button { model.edit { $0.select(item.id, multi: q.isMulti) } } label: {
            HStack(spacing: 12) {
                Text(verbatim: item.text)
                    .font(optionFont)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(Color(paint.ink))
                    .shadow(color: neon ? glow : .clear, radius: 2)
                    .shadow(color: neon ? glow.opacity(0.76) : .clear, radius: 8)
                Spacer(minLength: 0)
                marker(item.id)
                if dot {
                    stop(selected)
                } else if selected {
                    Image(systemName: "checkmark").font(.headline).foregroundStyle(Color(paint.ink))
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .frame(minHeight: 62)
            .background {
                if dot {
                    let shape = RoundedRectangle(cornerRadius: radius)
                    if skin.look == .survival {
                        LinearGradient(colors: [Color(paint.surface), Color(paint.surface.mixed(paint.ink, 0.09)), Color(paint.surface)],
                                       startPoint: .top, endPoint: .bottom).clipShape(shape)
                    } else {
                        shape.fill(Color(paint.surface))
                    }
                } else {
                    surface(item.id, selected: selected)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .id("qz.item." + item.id)
    }

    private var optionFont: Font {
        switch skin.look {
        case .paper: SkinFont.title(24, relativeTo: .title2)
        case .survival: .title3.bold().width(.condensed)
        case .cyber, .stardust: .title3.weight(.semibold)
        }
    }

    private func stop(_ selected: Bool) -> some View {
        let lamp = QZChoiceDotPage.lamp(skin.look)
        return ZStack {
            if skin.look == .survival {
                VStack(spacing: 1) {
                    ForEach(0..<9, id: \.self) { _ in Rectangle() }
                }.clipShape(Circle())
            } else {
                Circle().shadow(color: Color(paint.mark).opacity(0.42), radius: 7)
            }
            if selected {
                Image(systemName: "checkmark").font(.headline).foregroundStyle(Color(lamp.ink))
            }
        }
        .foregroundStyle(Color(selected ? lamp.ground : paint.mark))
        .frame(width: 32, height: 32)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func evidence(_ table: QZTable) -> some View {
        ForEach(Array(table.rules.enumerated()), id: \.offset) { i, rule in
            let ruleIndex = model.shell.verdict?.rule ?? table.wrongRule
            Text(verbatim: [rule.k, rule.t].filter { !$0.isEmpty }.joined(separator: " "))
                .foregroundStyle(Color(ruleIndex == i + 1 ? skin.textWrong : skin.ink))
        }
        ForEach(table.rows, id: \.id) { row in
            let crossed = board.crossed.contains(row.id)
            let selected = board.selection.contains(row.id)
            HStack(alignment: .top) {
                Button { model.edit { $0.select(row.id, multi: false) } } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(table.columns.indices, id: \.self) { i in
                            LabeledContent(table.columns[i], value: row.cells.indices.contains(i) ? row.cells[i] : "")
                        }
                        if selected { Image(systemName: "checkmark.circle.fill").accessibilityHidden(true) }
                        marker(row.id)
                    }.strikethrough(crossed).padding(14).contentShape(Rectangle())
                }.accessibilityAddTraits(selected ? .isSelected : [])
                Button { model.edit { $0.cross(row.id) } } label: {
                    Image(systemName: crossed ? "arrow.uturn.backward" : "strikethrough").frame(minWidth: 44, minHeight: 44)
                }.accessibilityLabel(crossed ? "恢复此行" : "划掉此行")
            }
            .foregroundStyle(cardInk).tint(cardInk).background(surface(row.id, selected: selected))
            .id("qz.item." + row.id)
        }
    }

    private func picture(_ item: QZItem, _ index: Int) -> some View {
        let selected = board.selection.contains(item.id)
        let state = pictures[item.id] ?? .waiting
        let failed: Bool = { if case .failed = state { return true }; return false }()
        let title = item.text.isEmpty ? "图片 \(index + 1)" : item.text
        return Button {
            if failed { pictures[item.id] = nil }
            else { model.edit { $0.select(item.id, multi: q.isMulti) } }
        } label: {
            VStack(spacing: 10) {
                switch state {
                case let .ready(image):
                    Image(decorative: image, scale: 1).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: radius))
                case .failed: Label("重试", systemImage: "arrow.clockwise").frame(minHeight: 90)
                case .waiting: ProgressView().frame(minHeight: 90)
                case .plain: EmptyView()
                }
                HStack {
                    if selected { Image(systemName: "checkmark.circle.fill").accessibilityHidden(true) }
                    Text(verbatim: title)
                    marker(item.id)
                }
            }
            .padding(10).frame(maxWidth: .infinity, minHeight: 48)
            .foregroundStyle(cardInk).tint(cardInk).background(surface(item.id, selected: selected))
        }
        .disabled(pictures[item.id] == nil)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .id("qz.item." + item.id)
        .task(id: pictures[item.id] == nil) {
            guard pictures[item.id] == nil else { return }
            let picture = await QZImageShelf.load(item)
            if !Task.isCancelled { pictures[item.id] = picture }
        }
    }

    private func orderRow(_ item: QZItem, _ i: Int) -> some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return layout {
            HStack {
                Text("\(i + 1)").monospacedDigit()
                Text(verbatim: item.text).frame(maxWidth: .infinity, alignment: .leading)
                if let peek = q.peek, !model.shell.phase.isOver, peek.fits(board.order), let at = peek.at[item.id] {
                    // Each row carries only its server-assigned slice of the word.
                    let count = CGFloat(board.order.count)
                    Text(verbatim: peek.text)
                        .font(.system(size: 64, weight: .bold))
                        .lineLimit(1).minimumScaleFactor(0.15)
                        .frame(width: 66, height: count * 16)
                        .offset(y: -CGFloat(at) * 16)
                        .frame(width: 66, height: 16, alignment: .top)
                        .clipped().accessibilityHidden(true)
                }
                marker(item.id)
            }
            HStack(spacing: 0) {
                Button { model.edit { $0.move(i, by: -1) } } label: {
                    Image(systemName: "chevron.up").frame(minWidth: 44, minHeight: 44)
                }.disabled(i == 0).accessibilityLabel("上移 \(item.text)")
                Button { model.edit { $0.move(i, by: 1) } } label: {
                    Image(systemName: "chevron.down").frame(minWidth: 44, minHeight: 44)
                }.disabled(i + 1 == board.order.count).accessibilityLabel("下移 \(item.text)")
            }
        }
        .padding(10).foregroundStyle(cardInk).tint(cardInk).background(surface(item.id))
        .id("qz.item." + item.id)
    }

    @ViewBuilder private func spell(_ slots: [QZSlot], _ pool: [String]) -> some View {
        let columns = [GridItem(.adaptive(minimum: cell), spacing: 8)]
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Array(slots.enumerated()), id: \.element.index) { i, slot in
                let tile = board.tiles[slot.index]
                let text = tile.flatMap { pool.indices.contains($0) ? pool[$0] : nil } ?? ""
                let id = String(slot.index)
                if slot.isFillable {
                    Button { model.edit { $0.clear(slot.index) } } label: {
                        VStack(spacing: 2) {
                            if text.isEmpty, let stub = slot.stub {
                                QZFragment(stub: stub).fill(style: FillStyle(eoFill: true))
                                    .frame(width: cell * 0.72, height: cell * 0.72)
                            } else { Text(verbatim: text.isEmpty ? "＿" : text).font(.title2) }
                            marker(id)
                        }
                        .frame(maxWidth: .infinity, minHeight: cell)
                        .foregroundStyle(cardInk).tint(cardInk).background(surface(id, selected: slot.index == board.activeSlot))
                    }
                    .accessibilityLabel("第 \(i + 1) 格，\(text.isEmpty ? "空" : text)")
                    .accessibilityValue(errorID == id ? "答错了" : "")
                    .id("qz.item." + id)
                } else { Text(verbatim: slot.char).font(.title2) }
            }
        }
        Divider().padding(.vertical, 8)
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(pool.indices, id: \.self) { i in
                let used = board.tiles.values.contains(i)
                Button { model.edit { $0.fill(i, in: q) } } label: {
                    Text(verbatim: pool[i]).font(.title2.bold())
                        .frame(maxWidth: .infinity, minHeight: cell)
                        .foregroundStyle(cardInk).tint(cardInk).background(surface("pool.\(i)"))
                }.disabled(used).opacity(used ? 0.3 : 1)
            }
        }
    }

    // Same left and right headings as the two-bin board. Buttons edit the draft
    // and remain reversible. More bins and larger type use the native menu.
    private func twoColumns(_ items: [QZItem], left: QZItem, right: QZItem) -> some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 18) {
                Text(verbatim: left.text).frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: right.text).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .fixedSize(horizontal: false, vertical: true)
            .font(.headline)
            ForEach(items) { item in
                let placed = board.placement[item.id]
                HStack(spacing: 4) {
                    direction(item, bin: left, symbol: "arrow.left")
                    VStack(spacing: 2) {
                        Text(verbatim: item.text).fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.center)
                        marker(item.id)
                    }.frame(maxWidth: .infinity)
                    direction(item, bin: right, symbol: "arrow.right")
                }
                .padding(.horizontal, 6).padding(.vertical, 8)
                .foregroundStyle(cardInk).tint(cardInk).background(surface(item.id, selected: placed != nil))
                .accessibilityElement(children: .contain)
                .id("qz.item." + item.id)
            }
        }
    }

    private func direction(_ item: QZItem, bin: QZItem, symbol: String) -> some View {
        let selected = board.placement[item.id] == bin.id
        let locked: Bool = {
            if case let .placement(done)? = q.confirmed { return done[item.id] != nil }
            return false
        }()
        return Button {
            model.edit { $0.place(item.id, in: selected ? nil : bin.id) }
        } label: {
            Image(systemName: selected ? "checkmark.circle.fill" : symbol)
                .font(.title3).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .disabled(locked)
        .accessibilityLabel(Text(verbatim: "\(item.text)，\(bin.text)"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func category(_ item: QZItem, _ bins: [QZItem]) -> some View {
        let bin = bins.first { $0.id == board.placement[item.id] }
        let locked: Bool = {
            if case let .placement(done)? = q.confirmed { return done[item.id] != nil }
            return false
        }()
        return Menu {
            ForEach(Array(bins.dropFirst(max(0, q.rounds)))) { choice in
                Button { model.edit { $0.place(item.id, in: choice.id) } } label: {
                    if bin == choice { Label(choice.text, systemImage: "checkmark") }
                    else { Text(verbatim: choice.text) }
                }
            }
            if bin != nil { Button("撤回") { model.edit { $0.place(item.id, in: nil) } } }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: item.text)
                HStack {
                    Text(verbatim: bin?.text ?? "分类").font(.headline)
                    Spacer()
                    marker(item.id)
                    Image(systemName: locked ? "checkmark" : "chevron.up.chevron.down")
                }
            }.padding(14).foregroundStyle(cardInk).tint(cardInk).background(surface(item.id, selected: bin != nil))
        }
        .disabled(locked)
        .id("qz.item." + item.id)
    }

    @ViewBuilder private func matching(_ left: [QZItem], _ right: [QZItem]) -> some View {
        let done: [QZPair] = {
            if case let .pairs(pairs)? = q.confirmed { return pairs }
            return []
        }()
        HStack(alignment: .top, spacing: 40) {
            VStack(spacing: 16) {
                ForEach(left) { item in
                    let peer = board.pairs.first { $0.left == item.id }?.right
                    let value = right.first { $0.id == peer }?.text ?? ""
                    endpoint(item, left: true, on: board.activeLeft == item.id, value: value)
                        .disabled(done.contains { $0.left == item.id })
                        .id("qz.item." + item.id)
                }
            }
            VStack(spacing: 16) {
                ForEach(right) { item in
                    let peer = board.pairs.first { $0.right == item.id }?.left
                    let value = left.first { $0.id == peer }?.text ?? ""
                    endpoint(item, left: false, on: peer != nil, value: value)
                        .disabled(board.activeLeft == nil || done.contains { $0.right == item.id })
                }
            }
        }
        .overlayPreferenceValue(QZEndpoints.self) { anchors in
            GeometryReader { geo in
                ForEach(board.pairs, id: \.left) { pair in
                    if let a = anchors["l" + pair.left], let b = anchors["r" + pair.right] {
                        Path { path in
                            path.move(to: geo[a])
                            path.addLine(to: geo[b])
                        }.stroke(Color(errorID == pair.left ? skin.textWrong : skin.ink), lineWidth: 2)
                    }
                }
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    private func endpoint(_ item: QZItem, left: Bool, on: Bool, value: String) -> some View {
        Button {
            model.edit { board in
                if left { board.chooseLeft(item.id) } else { board.link(item.id) }
            }
        } label: {
            VStack {
                Text(verbatim: item.text).fixedSize(horizontal: false, vertical: true)
                if left { marker(item.id) }
            }
            .padding(10).frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(cardInk).tint(cardInk).background(surface(left ? item.id : "right." + item.id, selected: on))
        }
        .accessibilityValue(value.isEmpty ? "未连接" : "已连接 \(value)")
        .accessibilityAddTraits(on ? .isSelected : [])
        .anchorPreference(key: QZEndpoints.self, value: left ? .trailing : .leading) {
            [(left ? "l" : "r") + item.id: $0]
        }
    }
}

private struct QZEndpoints: PreferenceKey {
    static var defaultValue: [String: Anchor<CGPoint>] { [:] }
    static func reduce(value: inout [String: Anchor<CGPoint>], nextValue: () -> [String: Anchor<CGPoint>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private struct QZFragment: Shape {
    let stub: QZStub
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let box = stub.box
        let scale = min(rect.width / (box[2] - box[0]), rect.height / (box[3] - box[1]))
        for ring in stub.d {
            for i in stride(from: 0, to: ring.count - 1, by: 2) {
                let point = CGPoint(x: rect.midX + (ring[i] - (box[0] + box[2]) / 2) * scale,
                                    y: rect.midY + (ring[i + 1] - (box[1] + box[3]) / 2) * scale)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
        }
        return path
    }
}
