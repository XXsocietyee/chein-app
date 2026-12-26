import CheinDesign
import SwiftUI

// MARK: - pickup-teams · one round table seen from above (spec r5-phones.html #tm)
//
// One view for every table on the page: size, the seats (taken, me, free) and the state come in; seat positions
// come from `L10TablesLayout.seats`. The table is a picture: hidden from VoiceOver, the button around it carries
// the full sentence. Black, white and grey; a face has colour only when it is certain.

struct L10TablesTableView: View {
    enum Center: Equatable {
        case title(String)
        /// My own team: the join code on the table.
        case code(String)
        /// After the game: the name and 散了.
        case ended(String)
        /// Start a team: the name is typed on the table (the field is drawn by the caller on top).
        case blank
    }

    let size: Int
    let seats: [L10TablesSeat]
    let center: Center
    var big = false
    /// The lamp over the table: on when I am in.
    var lit = false
    /// The lamp is off: the game is over.
    var off = false
    /// My own face (prototype path); nil in a live build, where my seat shows the first letter of 我.
    var myPicture: String? = nil

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var disc: CGFloat { big ? 224 : 106 }
    private var seat: CGFloat { big ? 82 : 39 }
    private var reach: CGFloat { disc / 2 + seat / 2 + 6 }
    private var side: CGFloat { (reach + seat / 2 + 8) * 2 }

    var body: some View {
        ZStack {
            table
            // zzz-pickup-teams.js: the name is about 4.3 em wide on a small table, so it breaks onto two lines.
            centerText
                .frame(width: big ? disc * 0.8 : disc * 0.66)
            ForEach(Array(L10TablesLayout.seats(size: size).enumerated()), id: \.offset) { index, point in
                seatView(index < seats.count ? seats[index] : .free)
                    .frame(width: seat, height: seat)
                    .offset(x: CGFloat(point.x) * reach, y: CGFloat(point.y) * reach)
                    .transition(.opacity)
            }
        }
        .frame(width: side, height: side)
        // The big table's square is wider than a phone: it takes the width it is given and never makes the page
        // wider, or the buttons under it run to the screen's edges.
        .frame(minWidth: big ? 0 : nil, maxWidth: big ? .infinity : nil)
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.82), value: size)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.6), value: seats)
        .animation(.easeInOut(duration: reduceMotion ? 0.2 : 0.6), value: lit)
        .accessibilityHidden(true)
    }

    private var table: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(white: 0.29), Color(white: 0.16), Color(white: 0.11)],
                                 center: UnitPoint(x: 0.38, y: 0.26), startRadius: 0, endRadius: disc * 0.72))
            .overlay {
                Circle().strokeBorder(Color.white.opacity(lit ? 0.55 : 0.06), lineWidth: lit ? 1.5 : 1)
            }
            .frame(width: disc, height: disc)
            .brightness(off ? -0.22 : 0)
            .shadow(color: Color.white.opacity(lit ? 0.2 : 0), radius: big ? 27 : 12)
            .shadow(color: Color.black.opacity(0.75), radius: 13, y: 14)
    }

    /// A Chinese name of 5 to 8 characters breaks in the middle, so no single character is left on a line.
    static func balanced(_ title: String) -> String {
        guard (5...8).contains(title.count), title.unicodeScalars.allSatisfy({ (0x4E00...0x9FFF).contains($0.value) }) else { return title }
        let middle = title.index(title.startIndex, offsetBy: (title.count + 1) / 2)
        return title[..<middle] + "\n" + title[middle...]
    }

    @ViewBuilder private var centerText: some View {
        switch center {
        case .title(let title):
            Text(verbatim: Self.balanced(title))
                .font(.chein(big ? .title2 : .subhead, weight: .semibold))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.7)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
        case .code(let code):
            VStack(spacing: 4) {
                Text(CheinCopy(zh: "加入码", en: "Join code").text(lang))
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.78))
                Text(verbatim: code)
                    .font(.cheinNumber(28, relativeTo: .title))
                    .monospaced()
                    .foregroundStyle(Color.white)
                    .minimumScaleFactor(0.6)
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        case .ended(let title):
            VStack(spacing: 4) {
                Text(verbatim: title)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                Text(CheinCopy(zh: "已结束", en: "Ended").text(lang))
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.6))
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        case .blank:
            EmptyView()
        }
    }

    @ViewBuilder private func seatView(_ kind: L10TablesSeat) -> some View {
        switch kind {
        case .leader(let initial):
            Text(verbatim: initial)
                .font(.chein(big ? .title1 : .subhead, weight: .semibold))
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .foregroundStyle(Color.black)
                .frame(width: seat, height: seat)
                .background(Color(white: 0.91), in: Circle())
        case .taken:
            Image(systemName: "person")
                .font(.chein(big ? .title2 : .footnote, weight: .medium))
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .foregroundStyle(Color.white)
                .frame(width: seat, height: seat)
                .background(Color(white: 0.36), in: Circle())
        case .member(let name, let picture):
            L10Avatar(name: name, diameter: seat, picture: picture)
        case .me(let waiting):
            L10Avatar(name: CheinCopy(zh: "我", en: "Me").text(lang), diameter: seat, picture: myPicture)
                // No colour before the yes.
                .grayscale(waiting ? 1 : 0)
                .brightness(waiting ? -0.25 : 0)
                .overlay {
                    if waiting {
                        Circle()
                            .strokeBorder(Color(white: 0.56), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                            .padding(-6)
                    }
                }
        case .next:
            Image(systemName: "plus")
                .font(.chein(big ? .title1 : .subhead, weight: .regular))
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .foregroundStyle(Color.white)
                .frame(width: seat, height: seat)
                .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
        case .free:
            Circle()
                .strokeBorder(Color(white: 0.42), lineWidth: 1.6)
        }
    }
}
