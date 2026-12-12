import SwiftUI
import CheinDesign

enum POISheet: Identifiable, Equatable {
    case photo, featured, challenge, review
    var id: String { String(describing: self) }
    var tall: Bool { self == .challenge || self == .review }
}

struct POIDetailPage: View {
    var state: String
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var mode: String?
    @State private var photo = 0
    @State private var saved = false
    @State private var saving = false
    @State private var credit = false
    @State private var reviews: [L03Review] = L03Data.reviews
    @State private var removed: L03Review?
    @State private var stars = 0
    @State private var reviewText = ""
    @State private var answer: Int?
    @State private var sheet: POISheet?
    @State private var starTaps = 0

    private var shown: String { mode ?? state }
    private var poi: L03POI { L03Data.poi("p1") }
    private let plates: [Color] = [CheinColor.warning, CheinColor.accent, CheinColor.success, CheinColor.sealInk]

    var body: some View {
        Group {
            switch shown {
            case "loading":
                L03Skeleton(rows: 4)
            case "error":
                L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.cantOpen.text(lang), detail: L03Text.network.text(lang), actionTitle: L03Text.retry.text(lang)) { mode = "normal" }
            case "unavailable":
                L03StateBox(symbol: "lock", title: L03Text.offlineStop.text(lang), actionTitle: L03Text.backMap.text(lang)) { chrome.pop() }
            case "missing-param":
                L03StateBox(symbol: "mappin.slash", title: L03Text.missingNode.text(lang), actionTitle: L03Text.backMap.text(lang)) { chrome.pop() }
            case "catalog":
                catalog
            default:
                main
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(shown == "catalog" ? poi.name.text(lang) : "")
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .toolbar {
            ToolbarItem(placement: .l03Trail) {
                ShareLink(item: poi.name.text(lang)) {
                    Image(systemName: "square.and.arrow.up")
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .accessibilityLabel(L03Text.share.text(lang))
            }
        }
        .sheet(item: $sheet) { item in
            sheetBody(item).l03DetentLarge(item.tall)
        }
        .safeAreaInset(edge: .bottom) {
            if shown != "loading" && shown != "error" && shown != "unavailable" && shown != "missing-param" && shown != "catalog" {
                cta
            }
        }
        .overlay(alignment: .bottom) { L03UndoBar().padding(.bottom, CheinSpace.cta) }
    }

    private var catalog: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(L03Text.catalogAddress.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button { chrome.maps(for: poi.name.text(lang), lang: lang) } label: {
                    Label(L03Text.navigate.text(lang), systemImage: "mappin")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
                tagRow([L03Text.historic, L03Text.free, L03Text.photogenic])
                section(L03Text.placeAlbum.text(lang)) {
                    plate(1).frame(height: L03Measure.hero).clipShape(CheinRadius.continuous(CheinRadius.m))
                }
                section(L03Text.placeDetails.text(lang)) {
                    Text(L03Text.catalogBody.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    creditButton(L03Text.catalogSource.text(lang))
                }
            }
            .padding(CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var main: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if shown != "merchant-error" {
                    hero
                    tagRow([CheinCopy(zh: "咖啡", en: "Coffee"), L03Text.pet, L03Text.quiet])
                }
                section(L03Text.album.text(lang)) { gallery }
                section(L03Text.featured.text(lang)) { featuredRow }
                challengeCard
                if shown == "merchant-error" {
                    L03Banner(text: L03Text.merchantFail.text(lang), actionTitle: L03Text.retry.text(lang)) { mode = "normal" }
                } else {
                    section(L03Text.story.text(lang)) {
                        Text(L03Text.brandStory.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    }
                    section(L03Text.basics.text(lang)) { basics }
                }
                section(L03Text.placeDetails.text(lang)) {
                    Text(L03Text.placeBody.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    creditButton(L03Text.photoCredit.text(lang))
                }
                section(L03Text.reviews.text(lang)) { reviewList }
                if shown == "pending" {
                    Text(L03Text.pendingLine.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    CheinButton(L03Text.checkStatus.text(lang), kind: .secondary) {
                        Task {
                            try? await Task.sleep(for: .milliseconds(600))
                            chrome.say(L03Text.stillChecking, lang)
                        }
                    }
                    CheinButton(L03Text.recheck.text(lang), kind: .secondary) {
                        Task {
                            try? await Task.sleep(for: .milliseconds(600))
                            mode = "normal"
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.rowHeight * 2)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            plate(0).frame(height: L03Measure.hero)
            HStack(alignment: .bottom, spacing: CheinSpace.cardGap) {
                Text(String(poi.name.zh.prefix(1)))
                    .font(.chein(.title2, weight: .bold))
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(CheinColor.primaryFill, in: Circle())
                    .foregroundStyle(CheinColor.primaryText)
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(poi.name.text(lang)).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.open.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.success).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.baseNo.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var gallery: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Button { sheet = .photo } label: {
                plate(photo).frame(height: L03Measure.hero).clipShape(CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L03Text.fullPhoto.text(lang))
            Text("\(photo + 1) / \(plates.count)")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L03Measure.tight) {
                    ForEach(plates.indices, id: \.self) { index in
                        Button { photo = index } label: {
                            plate(index)
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .clipShape(CheinRadius.continuous(CheinRadius.s))
                                .opacity(photo == index ? 1 : 0.5)
                        }
                        .buttonStyle(.plain)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .accessibilityLabel(lang == .en ? "Photo \(index + 1)" : "第\(index + 1)张照片")
                    }
                }
            }
        }
    }

    private var featuredRow: some View {
        Button { sheet = .featured } label: {
            HStack(spacing: CheinSpace.cardGap) {
                plate(2).frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight).clipShape(CheinRadius.continuous(CheinRadius.s))
                Text(L03Text.blend.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
    }

    private var challengeCard: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Text(L03Text.roamTag.text(lang)).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side).frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
            Text(L03Text.coffeeTitle.text(lang)).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(L03Text.coffeeSub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            Text(L03Text.coffeeBody.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            Text(L03Text.photoNote.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary).fixedSize(horizontal: false, vertical: true)
            Text(shown == "completed" ? L03Text.badgeIn.text(lang) : L03Text.finishBadge.text(lang))
                .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: L03Measure.tight) {
                Button { toggleSave() } label: {
                    Text(saving ? L03Text.processing.text(lang) : (saved ? L03Text.saved.text(lang) : L03Text.save.text(lang)))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(saved ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                        .foregroundStyle(saved ? CheinColor.primaryText : CheinColor.textPrimary)
                }
                .buttonStyle(.plain)
                .disabled(saving)
                Button { chrome.maps(for: poi.name.text(lang), lang: lang) } label: {
                    Text(L03Text.navigate.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
                Button { chrome.go("city-stamp") } label: {
                    Text(L03Text.drop.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var basics: some View {
        VStack(spacing: 0) {
            CheinRow(L03Text.merchant.text(lang), value: poi.name.text(lang))
            CheinRow(L03Text.category.text(lang), value: L03Text.coffeeFood.text(lang))
            CheinRow(L03Text.fee.text(lang), value: L03Text.inStore.text(lang))
            CheinRow(L03Text.status.text(lang), value: L03Text.openNow.text(lang))
            CheinRow(L03Text.address.text(lang), value: L03Text.addressValue.text(lang)) {
                chrome.maps(for: poi.name.text(lang), lang: lang)
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var reviewList: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.scoreLine.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            ForEach(reviews) { review in
                VStack(alignment: .leading, spacing: L03Measure.tight) {
                    Text(review.name.text(lang) + " · " + L03Text.didChallenge.text(lang))
                        .font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(starsText(review.stars)).font(.chein(.caption)).foregroundStyle(CheinColor.warning)
                    Text(review.body.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                    if review.mine {
                        Button(L03Text.deleteMine.text(lang)) { confirmDelete(review) }
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.destructive, in: Capsule())
                            .buttonStyle(.plain)
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .l03SwipeDelete(L03Text.delete.text(lang)) { swipeDelete(review) }
            }
            if shown == "completed" {
                CheinButton(L03Text.writeReview.text(lang), kind: .secondary) { sheet = .review }
            }
        }
    }

    private var cta: some View {
        HStack(alignment: .top, spacing: CheinSpace.cardGap) {
            CheinButton(L03Text.navigate.text(lang), kind: .secondary) {
                chrome.maps(for: poi.name.text(lang), lang: lang)
            }
            CheinButton(primaryTitle, enabled: shown != "completed" && shown != "pending", disabledReason: primaryReason) {
                sheet = .challenge
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, L03Measure.tight)
        .background(CheinColor.ground)
    }

    private var primaryTitle: String {
        if shown == "completed" { return L03Text.challengeDone.text(lang) }
        if shown == "pending" { return L03Text.pending.text(lang) }
        return L03Text.startChallenge.text(lang)
    }

    private var primaryReason: String? {
        if shown == "completed" { return L03Text.badgeIn.text(lang) }
        if shown == "pending" { return L03Text.pendingLine.text(lang) }
        return nil
    }

    @ViewBuilder private func sheetBody(_ item: POISheet) -> some View {
        switch item {
        case .photo:
            VStack(spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.fullPhoto.text(lang)) { sheet = nil }
                plate(photo).frame(height: L03Measure.mapBand).clipShape(CheinRadius.continuous(CheinRadius.m))
                CheinButton(L03Text.close.text(lang), kind: .secondary) { sheet = nil }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground.ignoresSafeArea())
        case .featured:
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.blend.text(lang)) { sheet = nil }
                plate(2).frame(height: L03Measure.hero).clipShape(CheinRadius.continuous(CheinRadius.m))
                Text(L03Text.limited.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                CheinButton(L03Text.ok.text(lang)) { sheet = nil }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground.ignoresSafeArea())
        case .challenge:
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L03SheetHeader(title: L03Text.coffeeTitle.text(lang)) { sheet = nil }
                    Text(L03Text.shootPlant.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                    CheinButton(L03Text.takePhoto.text(lang), kind: .secondary) { chrome.go("p3-stamp-camera") }
                    Text(L03Text.question.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                    ForEach(Array(L03Data.answers.enumerated()), id: \.offset) { index, choice in
                        CheinChip(choice.text(lang), isOn: answer == index) { answer = index }
                    }
                    CheinButton(L03Text.submit.text(lang)) {
                        guard answer != nil else {
                            chrome.say(L03Text.needAnswer, lang)
                            return
                        }
                        sheet = nil
                        mode = "completed"
                    }
                }
                .padding(CheinSpace.side)
            }
            .background(CheinColor.ground.ignoresSafeArea())
        case .review:
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.rate.text(lang)) { sheet = nil }
                HStack {
                    ForEach(1...5, id: \.self) { index in
                        Button {
                            stars = index
                            starTaps += 1
                        } label: {
                            Image(systemName: index <= stars ? "star.fill" : "star")
                                .font(.chein(.title2))
                                .foregroundStyle(index <= stars ? CheinColor.warning : CheinColor.textTertiary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(index)" + L03Text.starLabel.text(lang))
                    }
                }
                .cheinHaptic(.selection, trigger: starTaps)
                TextField(L03Text.reviewHint.text(lang), text: $reviewText, axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(3...6)
                    .padding(CheinSpace.side)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                CheinButton(L03Text.submitReview.text(lang)) {
                    if stars == 0 {
                        chrome.say(L03Text.needStars, lang)
                        return
                    }
                    if reviewText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        chrome.say(L03Text.needWords, lang)
                        return
                    }
                    sheet = nil
                    chrome.say(L03Text.submitted, lang)
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground.ignoresSafeArea())
        }
    }

    private func plate(_ index: Int) -> some View {
        plates[index % plates.count]
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Text(title).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            content()
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tagRow(_ tags: [CheinCopy]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L03Measure.tight) {
                ForEach(tags, id: \.zh) { tag in
                    L03Tag(text: tag.text(lang))
                }
            }
        }
    }

    private func creditButton(_ source: String) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Button(credit ? L03Text.sourceLess.text(lang) : L03Text.sourceMore.text(lang)) { credit.toggle() }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
                .buttonStyle(.plain)
            if credit {
                Text(source).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func starsText(_ count: Int) -> String {
        String(repeating: "★", count: count) + String(repeating: "☆", count: 5 - count) + " \(count) / 5"
    }

    private func toggleSave() {
        saving = true
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            saving = false
            saved.toggle()
            chrome.say(saved ? L03Text.saved : L03Text.unsaved, lang)
        }
    }

    private func confirmDelete(_ review: L03Review) {
        chrome.ask(L03Dialog(title: L03Text.deleteReview, message: nil, confirm: L03Text.delete, destructive: true) {
            reviews.removeAll { $0.id == review.id }
            chrome.say(L03Text.deleted, lang)
        })
    }

    private func swipeDelete(_ review: L03Review) {
        reviews.removeAll { $0.id == review.id }
        removed = review
        chrome.offerUndo(L03UndoBox(message: L03Text.deleted, undo: {
            if let removed, !reviews.contains(where: { $0.id == removed.id }) {
                reviews.append(removed)
            }
        }, commit: {
            removed = nil
        }))
    }
}
