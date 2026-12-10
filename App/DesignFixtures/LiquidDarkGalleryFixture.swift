#if DEBUG
import SwiftUI

/// Every Liquid Dark component (design system v3 §11, docs/cloud-1209/std-refs.md) on one dark page, with synthetic
/// copy from the catalog, for Maestro screenshots in both languages.
///
/// `--design-fixture liquid-dark-gallery` shows the page; the `-dialog`, `-sheet`, `-search` and `-keypad` variants open
/// that pop-up (or scroll to the keypad) on launch.
struct LiquidDarkGalleryFixture: View {
    enum Opening: String {
        case none, dialog, sheet, search, keypad
    }

    let opening: Opening

    @Environment(\.locale) private var locale
    @State private var name = "Chein"
    @State private var phone = ""
    @State private var email = "player@"
    @State private var city = ""
    @State private var month = "6"
    @State private var day = "26"
    @State private var year = ""
    @State private var amount = ""
    @State private var code = "128"
    @State private var note = ""
    @State private var query = ""
    @State private var cityQuery = ""
    @State private var pickedCity = "shanghai"
    @State private var tab = "home"
    @State private var showsDialog = false
    @State private var showsSheet = false
    @State private var showsSearch = false

    init(opening: Opening = .none) {
        self.opening = opening
    }

    init(route: String) {
        let suffix = route.replacingOccurrences(of: "liquid-dark-gallery", with: "").replacingOccurrences(of: "-", with: "")
        self.opening = Opening(rawValue: suffix) ?? .none
    }

    private struct GalleryCity: Identifiable {
        let id: String
        let key: LocalizedStringKey
        let code: String
    }

    private static let cities: [GalleryCity] = [
        GalleryCity(id: "shanghai", key: "liquid.gallery.city.shanghai", code: "SH"),
        GalleryCity(id: "beijing", key: "liquid.gallery.city.beijing", code: "BJ"),
        GalleryCity(id: "hangzhou", key: "liquid.gallery.city.hangzhou", code: "HZ"),
        GalleryCity(id: "chengdu", key: "liquid.gallery.city.chengdu", code: "CD"),
        GalleryCity(id: "shenzhen", key: "liquid.gallery.city.shenzhen", code: "SZ"),
    ]

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                CYLargeTitleScroll("liquid.gallery.title", subtitle: "liquid.gallery.subtitle", onLink: { _ in showsSheet = true }) {
                    chrome
                    fields
                    buttons
                    cards
                    layout
                    popups
                    keypad
                        .id(Opening.keypad.rawValue)
                    CYLiquidEmptyState(
                        systemImage: "pin.fill",
                        title: "liquid.gallery.empty.title",
                        message: "liquid.gallery.empty.body",
                        actionTitle: "liquid.gallery.empty.action"
                    ) {}
                    .frame(minHeight: 380)
                }
                .onAppear {
                    switch opening {
                    case .none: break
                    case .dialog: showsDialog = true
                    case .sheet: showsSheet = true
                    case .search: showsSearch = true
                    case .keypad: proxy.scrollTo(Opening.keypad.rawValue, anchor: .top)
                    }
                }
            }
            .cyLiquidCanvas()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CYFloatingBottomBar(
                    selection: $tab,
                    tabs: [
                        CYFloatingBarTab(id: "home", systemImage: "house.fill", label: "liquid.gallery.bar.home"),
                        CYFloatingBarTab(id: "map", systemImage: "map.fill", label: "liquid.gallery.bar.map"),
                    ],
                    secondary: CYFloatingBarAction(systemImage: "sparkles", label: "liquid.gallery.bar.assistant") {},
                    primary: CYFloatingBarAction(systemImage: "plus", label: "liquid.gallery.bar.create") { showsSheet = true }
                )
            }
            .navigationTitle(Text("liquid.gallery.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .cyFloatingDialog(isPresented: $showsDialog) {
            CYFloatingDialog(
                systemImage: "phone",
                title: "liquid.gallery.dialog.title",
                message: "liquid.gallery.dialog.body",
                primaryTitle: "liquid.gallery.dialog.confirm",
                secondaryTitle: "liquid.gallery.dialog.edit",
                onPrimary: { showsDialog = false },
                onSecondary: { showsDialog = false }
            )
        }
        .cyInsetSheet(isPresented: $showsSheet) {
            CYInsetSheet("liquid.gallery.sheet.title", message: "liquid.gallery.sheet.body") { showsSheet = false }
        }
        .cySearchSheet(isPresented: $showsSearch, query: $cityQuery, prompt: "liquid.gallery.search.cityPrompt") {
            searchResults
        }
        .cyPlayerRoot()
    }

    // MARK: Sections

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Liquid.fieldGap) {
            Text(title)
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private var chrome: some View {
        section("liquid.gallery.section.chrome") {
            HStack(spacing: CYDS.Space.x3) {
                CYCircleButton.back {}
                    .accessibilityIdentifier("liquid.gallery.back")
                Spacer(minLength: 0)
                CYCircleButton.help {}
                CYCircleButton.more {}
                CYCircleButton.close {}
            }
        }
    }

    private var fields: some View {
        section("liquid.gallery.section.fields") {
            CYPillField("liquid.gallery.field.name", text: $name, helper: "liquid.field.optional", maxLength: 24)
            CYPillField("liquid.gallery.field.phone", text: $phone, kind: .phone)
            CYPillField("liquid.gallery.field.email", text: $email, kind: .email, error: "liquid.gallery.field.emailError")
            CYPillField("liquid.gallery.field.city", text: $city)
                .disabled(true)
            CYSearchPill("liquid.gallery.search.prompt", text: $query)
            CYSegmentedPillFields {
                CYPillField("liquid.gallery.field.month", text: $month, kind: .number)
                CYPillField("liquid.gallery.field.day", text: $day, kind: .number)
                CYPillField("liquid.gallery.field.year", text: $year, kind: .number)
            }
            CYPillField("liquid.gallery.field.amount", text: $amount, kind: .money, valueTrailing: true, prefix: "¥")
            CYCodeField(code: $code, autoFocus: false)
            CYCodeField(code: .constant("4821"), error: "liquid.gallery.code.error", autoFocus: false)
        }
    }

    private var buttons: some View {
        section("liquid.gallery.section.buttons") {
            CYPrimaryButton("liquid.gallery.button.continue") {}
            CYPrimaryButton("liquid.gallery.button.continue") {}
                .disabled(true)
            CYPrimaryButton("liquid.gallery.button.continue", isLoading: true) {}
            CYSecondaryButton("liquid.gallery.button.notNow") {}
            CYSecondaryButton("liquid.gallery.button.notNow", isLoading: true) {}
            CYSecondaryButton("liquid.gallery.button.signOut", destructive: true) {}
        }
    }

    private var cards: some View {
        section("liquid.gallery.section.cards") {
            CYGroupedCard {
                CYGroupedRow("liquid.gallery.row.terms", systemImage: "doc.text") {}
                CYGroupedRow("liquid.gallery.row.privacy", systemImage: "lock.shield") {}
                CYGroupedRow("liquid.gallery.row.city", systemImage: "building.2", value: Text("liquid.gallery.city.shanghai")) {}
                CYGroupedRow("liquid.gallery.row.selected", systemImage: "checkmark.circle", chevron: false, isSelected: true) {}
            }
            CYGroupedCard {
                CYInfoRow(systemImage: "umbrella", title: "liquid.gallery.info.title", message: "liquid.gallery.info.body") { _ in
                    showsSheet = true
                }
                CYInfoRow(systemImage: "ticket", title: "liquid.gallery.info2.title", message: "liquid.gallery.info2.body")
            }
            CYGroupedCard {
                CYChecklistRow("liquid.gallery.check.one")
                CYChecklistRow("liquid.gallery.check.two")
                CYChecklistRow("liquid.gallery.check.three")
            }
        }
    }

    private var layout: some View {
        section("liquid.gallery.section.layout") {
            CYTilePair {
                CYTile("liquid.gallery.tile.tickets", systemImage: "ticket") {}
                CYTile("liquid.gallery.tile.backpack", systemImage: "backpack") {}
            }
            CYRangeCapsule(
                start: Text(verbatim: LocaleDisplay.monthDay(month: 12, day: 24, locale: locale) ?? ""),
                middle: Text("liquid.gallery.range.nights \(2)"),
                end: Text(verbatim: LocaleDisplay.monthDay(month: 12, day: 26, locale: locale) ?? "")
            )
            VStack(alignment: .leading, spacing: 0) {
                CYTimelineNode("liquid.gallery.timeline.one", subtitle: "liquid.gallery.timeline.oneSub", systemImage: "mappin") {
                    CYTimelineAddButton {}
                }
                CYTimelineNode("liquid.gallery.timeline.two", systemImage: "mappin")
                CYTimelineNode("liquid.gallery.timeline.three", systemImage: "flag.checkered", isLast: true)
            }
            CYCapsuleActionRow("liquid.gallery.action.location", systemImage: "location.fill", actionTitle: "liquid.gallery.action.openMap") {}
            CYCapsuleActionRow("liquid.gallery.action.date", systemImage: "calendar", actionTitle: "liquid.gallery.action.addDate", actionSystemImage: "plus") {}
            CYCapsuleFieldCard("liquid.gallery.action.note", systemImage: "text.alignleft") {
                CYPillField("liquid.gallery.field.note", text: $note, maxLength: 80)
            }
        }
    }

    private var popups: some View {
        section("liquid.gallery.section.popups") {
            CYSecondaryButton("liquid.gallery.open.dialog") { showsDialog = true }
            CYSecondaryButton("liquid.gallery.open.sheet") { showsSheet = true }
            CYSecondaryButton("liquid.gallery.open.search") { showsSearch = true }
        }
    }

    private var keypad: some View {
        section("liquid.gallery.section.keypad") {
            CYPillField("liquid.gallery.field.amount", text: $amount, kind: .money, valueTrailing: true, prefix: "¥")
                .disabled(true)
            CYKeypad(text: $amount, showsOperators: true)
        }
    }

    @ViewBuilder
    private var searchResults: some View {
        let needle = cityQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = Self.cities.filter { needle.isEmpty || $0.id.contains(needle) || $0.code.lowercased().contains(needle) }
        if needle.isEmpty {
            CYSearchPromptRow()
        }
        if matches.isEmpty {
            CYSearchPromptRow("liquid.search.noResults")
        } else {
            CYGroupedCard {
                ForEach(matches) { city in
                    CYGroupedRow(city.key, value: Text(verbatim: city.code), chevron: false, isSelected: city.id == pickedCity) {
                        pickedCity = city.id
                        showsSearch = false
                    }
                }
            }
            .padding(.top, needle.isEmpty ? CYDS.Space.x3 : 0)
        }
    }
}

#Preview("Liquid Dark gallery") { LiquidDarkGalleryFixture() }
#Preview("Liquid Dark dialog") { LiquidDarkGalleryFixture(opening: .dialog) }
#Preview("Liquid Dark inset sheet") { LiquidDarkGalleryFixture(opening: .sheet) }
#endif
