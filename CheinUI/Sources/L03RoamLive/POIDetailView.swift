import SwiftUI
import CheinDesign
import CheinAssets

enum POISheet: Identifiable, Equatable {
    case photo, featured, challenge, review, share
    var id: String { String(describing: self) }
    var tall: Bool { self == .challenge || self == .review }
}

struct POIDetailPage: View {
    var state: String
    var isRoot: Bool
    /// Prototype `RJ.poi(params.id || 'p1')`.
    var poiID: String = "p1"
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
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
    @State private var sending = false
    @State private var checking = false
    @State private var sheet: POISheet?
    @State private var menu: L03Menu?
    @State private var confirm: L03Confirm?
    @State private var starTaps = 0
    @State private var photoTaps = 0
    @State private var camTaps = 0

    private var shown: String { mode ?? state }
    private var poi: L03POI { L03Data.poi(poiID) }
    /// Prototype `gal = RJ.covers.slice(0, 4)`.
    private let plates: [String] = Array(L03Data.covers.prefix(4))
    private var interactive: Bool {
        shown != "loading" && shown != "error" && shown != "unavailable" && shown != "missing-param" && shown != "catalog"
    }
    private var reviewReady: Bool {
        stars > 0 && !reviewText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    /// `review-fail` is the completed page plus the send-failed banner.
    private var placeDone: Bool { shown == "completed" || shown == "review-fail" }

    var body: some View {
        Group {
            switch shown {
            case "loading":
                L03Skeleton(rows: 4)
            case "error":
                L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.cantOpen.text(lang), actionTitle: L03Text.retry.text(lang)) {
                    mode = "loading"
                    Task {
                        try? await Task.sleep(for: .milliseconds(700))
                        mode = "normal"
                    }
                }
            case "unavailable":
                L03StateBox(symbol: "lock", title: L03Text.offlineStop.text(lang), actionTitle: L03Text.backMap.text(lang)) { chrome.pop() }
            case "missing-param":
                L03StateBox(symbol: "mappin", title: L03Text.missingNode.text(lang), actionTitle: L03Text.backMap.text(lang)) { chrome.pop() }
            case "catalog":
                catalog
            default:
                main
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        .navigationTitle(shown == "catalog" ? poi.name.text(lang) : L03Text.spot.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot, enabled: sheet == nil)
        .toolbar {
            if sheet == nil {
                ToolbarItem(placement: .l03Trail) {
                    Button { sheet = .share } label: {
                        Image(systemName: "square.and.arrow.up")
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .accessibilityLabel(L03Text.share.text(lang))
                }
            }
        }
        .l03EdgeBack(enabled: !isRoot && sheet == nil)
        .safeAreaInset(edge: .bottom) {
            if interactive {
                cta
                    .accessibilityHidden(sheet != nil)
                    .allowsHitTesting(sheet == nil)
            }
        }
        .allowsHitTesting(sheet == nil)
        .accessibilityHidden(sheet != nil)
        .overlay {
            L03SheetStack(items: sheet.map { [$0] } ?? [], tall: { $0.tall }, onPop: { sheet = nil }) { item in
                sheetBody(item)
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal)
            }
        }
        .overlay {
            if let menu {
                L03PopMenuBox(menu: menu) { self.menu = nil }
            }
        }
        .overlay {
            if let confirm {
                L03ConfirmBox(confirm: confirm) { self.confirm = nil }
            }
        }
        .overlay(alignment: .bottom) { L03UndoBar().padding(.bottom, CheinSpace.cta) }
        .cheinHaptic(.selection, trigger: starTaps)
        .cheinHaptic(.selection, trigger: photoTaps)
        .cheinHaptic(.medium, trigger: camTaps)
    }

    private var catalog: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.titleToContent - 4) {
                VStack(alignment: .leading, spacing: L03Measure.tight) {
                    Text(L03Text.catalogAddress.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                    Button { maps(L03Text.navigate, tencent: false) } label: {
                        pill(L03Text.navigate.text(lang), symbol: "mappin", on: false)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    tagRow([L03Text.historic, L03Text.free, L03Text.photogenic])
                }
                .padding(.horizontal, CheinSpace.side)
                section(L03Text.placeAlbum.text(lang)) {
                    L03Photo(path: plates[1])
                }
                section(L03Text.placeDetails.text(lang)) {
                    Text(L03Text.catalogBody.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                    creditButton(L03Text.catalogSource.text(lang))
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var main: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.titleToContent - 2) {
                if shown == "review-fail" {
                    L03Banner(text: L03Text.reviewFail.text(lang), symbol: "exclamationmark.triangle", tone: .error)
                        .padding(.top, L03Measure.tight)
                }
                if shown != "merchant-error" {
                    hero.padding(.bottom, -L03Measure.tight / 2)
                }
                section(L03Text.album.text(lang)) { gallery }
                section(L03Text.featured.text(lang)) { featuredRow }
                challengeCard
                if shown == "merchant-error" {
                    merchantBanner
                } else {
                    section(L03Text.story.text(lang)) {
                        Text(L03Text.brandStory.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l03Fit()
                    }
                    section(L03Text.basics.text(lang)) { basics }
                }
                section(L03Text.placeDetails.text(lang)) {
                    Text(L03Text.placeBody.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                    creditButton(L03Text.photoCredit.text(lang))
                }
                section(L03Text.reviews.text(lang)) { reviewList }
                if shown == "pending" { pending }
            }
            .padding(.bottom, CheinSpace.rowHeight * 2)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPicture(L03Data.covers[0])
                .frame(maxWidth: .infinity)
                .frame(height: L03Measure.hero - L03Measure.tight / 4)
                .clipped()
            HStack(alignment: .bottom, spacing: CheinSpace.cardGap) {
                // Prototype: memoji-1 avatar, 64 pt, white fill, 3 pt black ring.
                L03Face(path: L03Data.memoji[0], size: L03Measure.tile, ring: CheinColor.ground, ringWidth: L03Measure.ring, fill: CheinColor.primaryFill)
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(poi.name.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                    Text(L03Text.open.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.success)
                        .l03Fit()
                    Text(L03Text.baseNo.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l03Fit()
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, -CheinSpace.sectionTop)
            tagRow([CheinCopy(zh: "咖啡", en: "Coffee"), L03Text.pet, L03Text.quiet])
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, L03Measure.tight * 1.25)
        }
    }

    private var gallery: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Button { sheet = .photo } label: {
                L03Photo(path: plates[photo])
                    .id(photo)
                    .transition(.opacity)
            }
            .buttonStyle(L03L03MapPressStyle())
            .accessibilityLabel(L03Text.fullPhoto.text(lang))
            Text("\(photo + 1) / \(plates.count)")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L03Measure.tight) {
                    ForEach(plates.indices, id: \.self) { index in
                        Button {
                            withAnimation(CheinMotion.glass) { photo = index }
                            photoTaps += 1
                        } label: {
                            // Prototype: 72 pt thumbs, radius 8, the unselected ones at 50 %.
                            CheinPicture(plates[index])
                                .frame(width: L03Measure.thumb, height: L03Measure.thumb)
                                .clipShape(CheinRadius.continuous(CheinRadius.xs))
                                .opacity(photo == index ? 1 : 0.5)
                                .animation(CheinMotion.glass, value: photo)
                        }
                        .buttonStyle(L03L03MapPressStyle())
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .accessibilityLabel(photoLabel(index))
                    }
                }
            }
        }
    }

    private var featuredRow: some View {
        Button { sheet = .featured } label: {
            HStack(spacing: CheinSpace.cardGap) {
                CheinPicture(L03Data.covers[2])
                    .frame(width: L03Measure.tile, height: L03Measure.tile)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                Text(L03Text.blend.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Spacer(minLength: L03Measure.tight)
                Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L03L03MapPressStyle())
    }

    private var challengeCard: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Text(CheinCopy(zh: "漫游 · 到店互动", en: "Roam · In-store interaction").text(lang))
                .font(.chein(.caption, weight: .medium))
                .foregroundStyle(CheinColor.accent)
                .l03Fit()
                .padding(.horizontal, L03Measure.tight + 1)
                .padding(.vertical, L03Measure.tight / 2)
                .background(CheinColor.accent.opacity(0.18), in: Capsule())
            Text(L03Text.coffeeTitle.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
            Text(L03Text.coffeeSub.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            Text(L03Text.coffeeBody.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
            Text(L03Text.photoNote.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l03Fit()
            Text(placeDone ? L03Text.badgeIn.text(lang) : L03Text.finishBadge.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L03Measure.tight) {
                    Button { toggleSave() } label: {
                        pill(saving ? L03Text.processing.text(lang) : (saved ? L03Text.saved.text(lang) : L03Text.save.text(lang)), symbol: nil, on: saved)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .disabled(saving)
                    Button {
                        maps(CheinCopy(zh: "导航到\(poi.name.zh)", en: "Navigate to \(poi.name.en)"), tencent: true)
                    } label: {
                        pill(L03Text.navigate.text(lang), symbol: nil, on: false)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    Button { chrome.go(CheinLink.to("city-stamp"), state: "cam") } label: {
                        pill(L03Text.drop.text(lang), symbol: nil, on: false)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var basics: some View {
        VStack(spacing: 0) {
            infoRow(L03Text.merchant.text(lang), poi.name.text(lang))
            infoRow(L03Text.category.text(lang), CheinCopy(zh: "咖啡 · 轻食", en: "Coffee · Light bites").text(lang))
            infoRow(L03Text.fee.text(lang), L03Text.inStore.text(lang))
            infoRow(L03Text.status.text(lang), L03Text.openNow.text(lang))
            Button { maps(L03Text.navigate, tencent: false) } label: {
                infoRow(L03Text.address.text(lang), L03Text.addressValue.text(lang), link: true)
            }
            .buttonStyle(L03L03MapPressStyle())
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func infoRow(_ title: String, _ value: String, link: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.cardGap) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.body))
                .foregroundStyle(link ? CheinColor.accent : CheinColor.textSecondary)
                .multilineTextAlignment(.trailing)
                .l03Fit()
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var reviewList: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.scoreLine.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            ForEach(reviews) { review in
                VStack(alignment: .leading, spacing: L03Measure.tight) {
                    Text(reviewHead(review))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                    Text(starsText(review.stars))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.warning)
                        .l03Fit()
                    Text(review.body.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                    if review.mine {
                        Button(L03Text.deleteMine.text(lang)) { confirmDelete(review) }
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.destructive, in: Capsule())
                            .buttonStyle(L03L03MapPressStyle())
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .l03SwipeDelete(L03Text.delete.text(lang)) { swipeDelete(review) }
            }
            if placeDone {
                CheinButton(L03Text.writeReview.text(lang), kind: .secondary) { sheet = .review }
            }
        }
    }

    private var pending: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(L03Text.pendingLine.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            CheinButton(L03Text.checkStatus.text(lang), kind: .secondary, enabled: !checking) {
                checking = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    checking = false
                    chrome.say(L03Text.stillChecking, lang)
                }
            }
            CheinButton(L03Text.recheck.text(lang), kind: .secondary, enabled: !checking) {
                checking = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    checking = false
                    mode = "normal"
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var merchantBanner: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Text(L03Text.merchantFail.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.destructive)
                .l03Fit()
            Spacer(minLength: L03Measure.tight)
            Button { mode = "normal" } label: {
                Text(L03Text.retry.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.destructive, in: Capsule())
            }
            .buttonStyle(L03L03MapPressStyle())
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private var cta: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: L03Measure.tight) {
                    ctaActions(unit: nil)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                GeometryReader { geo in
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        ctaActions(unit: (geo.size.width - CheinSpace.cardGap) / 2.4)
                    }
                }
                .frame(height: primaryReason == nil ? CheinSpace.cta : CheinSpace.cta + CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, L03Measure.tight)
        .background(CheinColor.ground)
    }

    @ViewBuilder private func ctaActions(unit: CGFloat?) -> some View {
        CheinButton(L03Text.navigate.text(lang), kind: .secondary) {
            maps(L03Text.navigate, tencent: false)
        }
        .frame(width: unit, alignment: .top)
        CheinButton(primaryTitle, enabled: !placeDone && shown != "pending", disabledReason: primaryReason) {
            sheet = .challenge
        }
        .frame(width: unit.map { $0 * 1.4 }, alignment: .top)
    }

    private var primaryReason: String? {
        if placeDone { return L03Text.badgeIn.text(lang) }
        if shown == "pending" { return L03Text.pendingLine.text(lang) }
        return nil
    }

    private var primaryTitle: String {
        if placeDone { return L03Text.challengeDone.text(lang) }
        if shown == "pending" { return L03Text.pending.text(lang) }
        return L03Text.startChallenge.text(lang)
    }

    @ViewBuilder private func sheetBody(_ item: POISheet) -> some View {
        switch item {
        case .share:
            L03ShareSheet { sheet = nil }
        case .photo:
            VStack(spacing: CheinSpace.cardGap) {
                L03Photo(path: L03Data.covers[0], radius: CheinRadius.m)
                    .l03Settle()
                    .accessibilityLabel(L03Text.fullPhoto.text(lang))
                CheinButton(L03Text.close.text(lang), kind: .secondary) { sheet = nil }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground.ignoresSafeArea())
        case .featured:
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.blend.text(lang)) { sheet = nil }
                    .l03HeaderDrag()
                L03Photo(path: L03Data.covers[2])
                Text(L03Text.limited.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                CheinButton(L03Text.ok.text(lang)) { sheet = nil }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground.ignoresSafeArea())
        case .challenge:
            challengeSheet
        case .review:
            reviewSheet
        }
    }

    private var challengeSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: L03Text.coffeeTitle.text(lang)) { sheet = nil }
                    .l03HeaderDrag()
                VStack(alignment: .leading, spacing: L03Measure.tight) {
                    Text(CheinCopy(zh: "① 拍一张窗边那盆龟背竹", en: "① Photograph the monstera by the window").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                    Button {
                        camTaps += 1
                        sheet = nil
                        chrome.go(CheinLink.to("p3-stamp-camera"))
                    } label: {
                        HStack(spacing: L03Measure.tight) {
                            Image(systemName: "camera")
                            Text(L03Text.takePhoto.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .l03Fit()
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L03L03MapPressStyle())
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                VStack(alignment: .leading, spacing: L03Measure.tight) {
                    Text(CheinCopy(zh: "② 观察题：吧台上方挂着几盏灯？", en: "② Observation question: how many lamps hang above the bar?").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                    ForEach(Array(L03Data.answers.enumerated()), id: \.offset) { index, choice in
                        Button {
                            answer = index
                            photoTaps += 1
                        } label: {
                            // Prototype data-pickgroup: the picked answer turns into the white pill.
                            Text(choice.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(answer == index ? CheinColor.primaryText : CheinColor.textPrimary)
                                .l03Fit()
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .padding(.horizontal, CheinSpace.side)
                                .background(answer == index ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                                .animation(CheinMotion.glass, value: answer)
                        }
                        .accessibilityAddTraits(answer == index ? .isSelected : [])
                        .buttonStyle(L03L03MapPressStyle())
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                CheinButton(L03Text.submit.text(lang), enabled: !sending) {
                    sending = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(900))
                        sending = false
                        sheet = nil
                        mode = "completed"
                    }
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var reviewSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: L03Text.rate.text(lang)) { sheet = nil }
                .l03HeaderDrag()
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
                    .buttonStyle(L03L03MapPressStyle())
                    .accessibilityLabel(lang == .en ? "\(index) Star" : "\(index)星")
                }
            }
            TextField(L03Text.reviewHint.text(lang), text: $reviewText, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(3...8)
                .padding(CheinSpace.side)
                .frame(minHeight: CheinSpace.fieldHeight, alignment: .topLeading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .onChange(of: reviewText) { _, next in
                    if next.count > 500 { reviewText = String(next.prefix(500)) }
                }
            CheinButton(L03Text.submitReview.text(lang), enabled: !sending) {
                guard reviewReady else {
                    chrome.say(stars == 0 ? L03Text.needStars : L03Text.needWords, lang)
                    return
                }
                submitReview()
            }
            .opacity(reviewReady ? 1 : 0.35)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight * 1.25) {
            Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
            content()
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tagRow(_ tags: [CheinCopy]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L03Measure.tight) {
                ForEach(tags, id: \.zh) { tag in
                    // Prototype `.chip`: 12 pt medium label, 9 × 3 padding, static.
                    Text(tag.text(lang))
                        .font(.chein(.caption, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                        .padding(.horizontal, L03Measure.tight + 1)
                        .padding(.vertical, L03Measure.tight / 2)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
        }
    }

    private func pill(_ title: String, symbol: String?, on: Bool) -> some View {
        HStack(spacing: L03Measure.tight) {
            if let symbol {
                Image(systemName: symbol)
            }
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .l03Fit()
        }
        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
    }

    private func creditButton(_ source: String) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Button { credit.toggle() } label: {
                Text(credit ? CheinCopy(zh: "资料来源 收起", en: "Source Collapse").text(lang) : L03Text.sourceMore.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(L03L03MapPressStyle())
            if credit {
                Text(source)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
        }
    }

    private func starsText(_ count: Int) -> String {
        String(repeating: "★", count: count) + String(repeating: "☆", count: 5 - count) + " \(count) / 5"
    }

    private func reviewHead(_ review: L03Review) -> String {
        if lang == .en { return review.name.en + "· " + L03Text.didChallenge.en }
        return review.name.zh + " · 已完成挑战"
    }

    private func photoLabel(_ index: Int) -> String {
        lang == .en ? "Switch to # \(index + 1) photos" : "切换第\(index + 1)张照片"
    }

    private func maps(_ title: CheinCopy, tencent: Bool) {
        var items = [
            L03MenuItem(title: L03Text.apple, destructive: false) { chrome.say(L03Text.openApple, lang) },
            L03MenuItem(title: L03Text.amap, destructive: false) { chrome.say(L03Text.openAmap, lang) }
        ]
        if tencent {
            items.append(L03MenuItem(title: L03Text.tencent, destructive: false) { chrome.say(L03Text.openTencent, lang) })
        }
        menu = L03Menu(title: title, items: items)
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

    private func submitReview() {
        sending = true
        let failed = shown == "review-fail"
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            sending = false
            if failed {
                chrome.say(L03Text.reviewFail, lang)
                return
            }
            sheet = nil
            chrome.say(L03Text.submitted, lang)
        }
    }

    private func confirmDelete(_ review: L03Review) {
        confirm = L03Confirm(title: L03Text.deleteReview, message: nil, confirm: L03Text.delete, destructive: true) {
            reviews.removeAll { $0.id == review.id }
            chrome.say(L03Text.deleted, lang)
        }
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
