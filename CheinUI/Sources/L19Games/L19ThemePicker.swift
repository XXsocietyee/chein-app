import CheinDesign
import SwiftUI

struct L19ThemePicker: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    private var themes: [L19Theme] { L19Content.themes }
    private var selected: L19Theme { L19Content.theme(model.selectedTheme) }

    var body: some View {
        VStack(spacing: 0) {
            L19TopBar(
                title: L19Games.title(for: "theme-picker"),
                trailing: L19Copy.library.text(lang),
                trailingAction: {
                    model.go("play-kit", outcome: CheinCopy(zh: "已打开组件库", en: "Opened the component library"))
                },
                back: { model.back() }
            )
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if model.state == "offline" {
                        L19Banner(text: L19Copy.offline.text(lang))
                    }
                    content
                }
                .padding(CheinSpace.side)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cheinGround(.content)
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case "loading":
            L19BlockSkeleton(height: CheinSpace.rowHeight * 6)
            ForEach(0..<4, id: \.self) { _ in
                L19BlockSkeleton()
            }
        case "empty":
            L19Empty(
                title: L19Copy.noThemes.text(lang),
                detail: L19Copy.noThemesDetail.text(lang),
                actionTitle: L19Copy.changeCity.text(lang)
            ) {
                model.go("city-picker", outcome: CheinCopy(zh: "去换一座城市", en: "Choosing another city"))
            }
        case "error":
            L19Empty(
                title: L19Copy.themeFailed.text(lang),
                detail: L19Copy.networkBlip.text(lang),
                actionTitle: L19Copy.retry.text(lang)
            ) {
                model.show("normal")
                model.report(L19Copy.reloaded, haptic: .success)
            }
        default:
            hero(selected, index: model.selectedTheme)
            ForEach(Array(themes.enumerated()), id: \.offset) { index, theme in
                if index != model.selectedTheme {
                    strip(theme, index: index) {
                        model.selectTheme(index)
                    }
                }
            }
            L19SectionTitle(text: L19Copy.cityGames.text(lang))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinSpace.cardGap), GridItem(.flexible(), spacing: CheinSpace.cardGap)], spacing: CheinSpace.cardGap) {
                gameTile(title: L19Games.title(for: "xmas-intro"), detail: L19Copy.xmasBlurb.text(lang)) {
                    model.openXmas(city: "sh", state: "normal", outcome: CheinCopy(zh: "已进入圣诞寻树", en: "Entered the Christmas tree hunt"))
                }
                gameTile(title: L19Games.title(for: "monopoly"), detail: L19Copy.monopolyBlurb.text(lang)) {
                    model.go("monopoly", outcome: CheinCopy(zh: "已进入城市大富翁", en: "Entered City Monopoly"))
                }
                gameTile(title: L19Games.title(for: "city-fog"), detail: L19Copy.fogBlurb.text(lang)) {
                    model.go("city-fog", outcome: CheinCopy(zh: "已进入城市迷雾", en: "Entered City Mist"))
                }
                gameTile(title: L19Games.title(for: "orienteering"), detail: L19Copy.orientBlurb.text(lang)) {
                    model.go("orienteering", outcome: CheinCopy(zh: "已进入城市定向", en: "Entered City Orienteering"))
                }
            }
            L19SectionTitle(text: L19Copy.freeExplore.text(lang))
            stripTitle(L19Copy.nearbyFinds.text(lang), detail: L19Copy.cardPack.text(lang)) {
                model.packOpen = false
                model.go("play-session", state: "free", outcome: CheinCopy(zh: "已进入城市附近发现", en: "Entered nearby finds"))
            }
            stripTitle(L19Copy.perks.text(lang), detail: L19Copy.perksDetail.text(lang)) {
                model.go("free-explore", outcome: CheinCopy(zh: "已打开自由探索权益", en: "Opened Free Explore perks"))
            }
        }
    }

    private func hero(_ theme: L19Theme, index: Int) -> some View {
        L19Card {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: String(format: "No.%03d", index + 1), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                L19Text(text: theme.name.text(lang), style: .title2, weight: .bold)
                L19Text(text: "\(theme.city.text(lang)) · \(L19LookTable.familyName(theme.family).text(lang))", style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
            .padding(CheinSpace.side)
            .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
            .onTapGesture {
                model.go("template-detail", outcome: CheinCopy(zh: "已打开\(theme.name.zh)", en: "Opened \(theme.name.en)"))
            }
            L19Text(text: theme.subtitle.text(lang), style: .footnote, color: CheinColor.textSecondary)
            HStack(alignment: .top, spacing: CheinSpace.side) {
                L19Stat(value: "\(theme.minutes)", label: L19Copy.minutes.text(lang))
                L19Stat(value: theme.kilometers, label: L19Copy.kilometers.text(lang))
                L19Stat(value: "\(theme.playable.count)", label: L19Copy.chapters.text(lang))
                Button {
                    model.editTheme(index)
                } label: {
                    L19Stat(value: L19LookTable.familyName(theme.family).text(lang), label: "\(L19Copy.appearance.text(lang)) ›")
                }
                .buttonStyle(.plain)
            }
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L19Text(text: L19Format.people(theme.live, lang), style: .footnote, weight: .semibold, color: CheinColor.success)
                    L19Text(text: "\(L19Copy.walkingRoute.text(lang)) · \(theme.city.text(lang))", style: .caption, color: CheinColor.textSecondary)
                }
                CheinButton(L19Copy.choose.text(lang), haptic: .success) {
                    model.pickTheme(index)
                }
            }
        }
    }

    private func strip(_ theme: L19Theme, index: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: theme.name.text(lang), style: .body, weight: .semibold)
                L19Text(text: "\(theme.city.text(lang)) · \(L19LookTable.familyName(theme.family).text(lang))", style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
    }

    private func stripTitle(_ title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: title, style: .body, weight: .semibold)
                L19Text(text: detail, style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
    }

    private func gameTile(title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Spacer(minLength: 0)
                L19Text(text: title, style: .body, weight: .bold)
                L19Text(text: detail, style: .caption, color: CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
    }
}
