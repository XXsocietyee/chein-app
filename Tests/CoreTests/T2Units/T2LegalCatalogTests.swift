import Foundation
import Testing
@testable import QuestifyCore

/// T2 (wave-1224): market, approval and age gating of the bundled legal catalog, plus the reader/coordinator state machine.
@Suite("T2 legal catalog")
struct T2LegalCatalogTests {
    @Test("No market fails closed for every document")
    func missingMarket() {
        for type in SettingsLegalType.allCases {
            #expect(SettingsSourceLegalCatalog.document(type: type, market: nil) == .missing(.missingMarket))
            #expect(SettingsSourceLegalCatalog.document(type: type, market: nil, privacyPolicyApproved: true) == .missing(.missingMarket))
        }
    }

    @Test("US market never receives the China source text, even when the privacy policy is approved")
    func usMarketHasNoRegionalText() {
        for type in SettingsLegalType.allCases {
            #expect(SettingsSourceLegalCatalog.document(type: type, market: .unitedStates) == .missing(.regionalTextNotProvided))
            #expect(SettingsSourceLegalCatalog.document(type: type, market: .unitedStates, privacyPolicyApproved: true)
                    == .missing(.regionalTextNotProvided))
        }
    }

    @Test("China: agreement and cancellation notice always ship; privacy policy only once approved")
    func chinaMarket() {
        #expect(SettingsSourceLegalCatalog.document(type: .userAgreement, market: .china) == .sourceDocument(SettingsSourceLegalCatalog.userAgreement))
        #expect(SettingsSourceLegalCatalog.document(type: .cancellationNotice, market: .china) == .sourceDocument(SettingsSourceLegalCatalog.cancellationNotice))
        #expect(SettingsSourceLegalCatalog.document(type: .privacyPolicy, market: .china) == .missing(.pendingSourceText))
        #expect(SettingsSourceLegalCatalog.document(type: .privacyPolicy, market: .china, privacyPolicyApproved: true)
                == .sourceDocument(SettingsSourceLegalCatalog.privacyPolicy))
        // Approval of the privacy policy does not swap the other documents.
        #expect(SettingsSourceLegalCatalog.document(type: .userAgreement, market: .china, privacyPolicyApproved: true)
                == .sourceDocument(SettingsSourceLegalCatalog.userAgreement))
    }

    static let documents = [SettingsSourceLegalCatalog.userAgreement, SettingsSourceLegalCatalog.privacyPolicy,
                            SettingsSourceLegalCatalog.cancellationNotice]

    @Test("Each document carries its own type, zh-Hans, a version, a civil effective date and is never release-approved",
          arguments: documents)
    func documentShape(_ document: SettingsLegalDocument) throws {
        #expect(document.languageCode == "zh-Hans")
        #expect(!document.isReleaseApproved)
        #expect(document.version.range(of: #"^v\d+\.\d+$"#, options: .regularExpression) != nil)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd"
        #expect(formatter.date(from: document.effectiveDate) != nil)
        #expect(!document.title.isEmpty && !document.intro.isEmpty && !document.sections.isEmpty)
        for section in document.sections {
            #expect(!section.heading.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!section.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        #expect(SettingsSourceLegalCatalog.document(type: document.type, market: .china, privacyPolicyApproved: true)
                == .sourceDocument(document))
    }

    @Test("Section headings are numbered 一、二、… without gaps", arguments: documents)
    func headingsAreSequential(_ document: SettingsLegalDocument) {
        let numerals = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二", "十三", "十四", "十五"]
        for (index, section) in document.sections.enumerated() {
            #expect(section.heading.hasPrefix(numerals[index] + "、"), "\(document.type): \(section.heading)")
        }
    }

    @Test("Age gating: the agreement and privacy policy both refuse users under eighteen")
    func minorsAreRefused() throws {
        let agreement = try #require(SettingsSourceLegalCatalog.userAgreement.sections.first { $0.heading.contains("未成年人") })
        #expect(agreement.body.contains("未满十八周岁"))
        #expect(agreement.body.contains("请勿注册"))
        let privacy = try #require(SettingsSourceLegalCatalog.privacyPolicy.sections.first { $0.heading.contains("未成年人") })
        #expect(privacy.body.contains("未满十八周岁"))
        #expect(privacy.body.contains("删除"))
    }

    @Test("Cancellation: seven-day cooling-off and the blockers list are stated")
    func cancellationTerms() {
        let notice = SettingsSourceLegalCatalog.cancellationNotice
        #expect(notice.sections.contains { $0.body.contains("七日冷静期") })
        let conditions = notice.sections[0]
        let lines = SettingsLegalLine.lines(in: conditions.body)
        #expect(lines.compactMap(\.marker) == ["1. ", "2. ", "3. ", "4. ", "5. "])
        #expect(lines.first?.marker == nil)
    }

    @Test("Operator contact details agree across all documents")
    func contactConsistency() {
        let phone = "15229020419"
        for document in Self.documents {
            #expect(document.sections.contains { $0.body.contains(phone) }, "\(document.type)")
            #expect((document.intro + document.sections.map(\.body).joined()).contains("西安吾令文化传媒有限公司"))
        }
    }

    @Test("Legal effective dates match the consent versions the client agrees to")
    func consentVersionsMatchDocuments() {
        #expect(SettingsSourceLegalCatalog.privacyPolicy.version == UsageConsentDocument.privacyPolicy.currentVersion)
        #expect(SettingsSourceLegalCatalog.userAgreement.version == UsageConsentDocument.userServiceAgreement.currentVersion)
    }

    @Test("Unknown legal-route keys fall back to the user agreement; known keys round-trip")
    func typeResolution() {
        for type in SettingsLegalType.allCases { #expect(SettingsLegalType.resolve(type.rawValue) == type) }
        #expect(SettingsLegalType.resolve("") == .userAgreement)
        #expect(SettingsLegalType.resolve("PRIVACY_POLICY") == .userAgreement)
        #expect(SettingsLegalType.resolve("terms_of_sale") == .userAgreement)
    }

    @Test("Hanging-indent markers: digits, bullets and Chinese ordinals; plain text untouched")
    func lineMarkers() {
        #expect(SettingsLegalLine.lines(in: "1. 一\n2、二\n· 三\n十一、四\n普通文字") == [
            .init(marker: "1. ", text: "一"), .init(marker: "2、", text: "二"), .init(marker: "· ", text: "三"),
            .init(marker: "十一、", text: "四"), .init(marker: nil, text: "普通文字"),
        ])
        #expect(SettingsLegalLine.lines(in: "") == [.init(marker: nil, text: "")])
        #expect(SettingsLegalLine.lines(in: "2026年8月12日") == [.init(marker: nil, text: "2026年8月12日")])
    }
}

@MainActor
@Suite("T2 legal coordinator state machine")
struct T2LegalCoordinatorTests {
    final class GatedReader: SettingsLegalReading {
        var continuations: [CheckedContinuation<SettingsLegalAvailability, Error>] = []
        func document(type: SettingsLegalType, market: RegionalMarket?) async throws -> SettingsLegalAvailability {
            try await withCheckedThrowingContinuation { continuations.append($0) }
        }
    }
    struct Boom: Error {}

    @Test("idle → loading → loaded, notifying each transition")
    func loads() async {
        let coordinator = SettingsLegalCoordinator(reader: SettingsBundledLegalReader(privacyPolicyApproved: false))
        var seen: [SettingsLegalState] = []
        coordinator.onChange = { seen.append($0) }
        #expect(coordinator.state == .idle)
        await coordinator.load(type: .userAgreement, market: .china)
        #expect(coordinator.state == .loaded(.sourceDocument(SettingsSourceLegalCatalog.userAgreement)))
        #expect(seen == [.loading, .loaded(.sourceDocument(SettingsSourceLegalCatalog.userAgreement))])
    }

    @Test("Missing text is a loaded state (empty), not a failure")
    func emptyIsLoaded() async {
        let coordinator = SettingsLegalCoordinator(reader: SettingsBundledLegalReader(privacyPolicyApproved: false))
        await coordinator.load(type: .privacyPolicy, market: .china)
        #expect(coordinator.state == .loaded(.missing(.pendingSourceText)))
        await coordinator.load(type: .privacyPolicy, market: nil)
        #expect(coordinator.state == .loaded(.missing(.missingMarket)))
    }

    @Test("A reader error becomes .failed; a retry recovers")
    func failsThenRecovers() async throws {
        let reader = GatedReader()
        let coordinator = SettingsLegalCoordinator(reader: reader)
        let first = Task { await coordinator.load(type: .userAgreement, market: .china) }
        while reader.continuations.isEmpty { await Task.yield() }
        #expect(coordinator.state == .loading)
        reader.continuations.removeFirst().resume(throwing: Boom())
        await first.value
        #expect(coordinator.state == .failed)
        let second = Task { await coordinator.load(type: .userAgreement, market: .china) }
        while reader.continuations.isEmpty { await Task.yield() }
        reader.continuations.removeFirst().resume(returning: .missing(.regionalTextNotProvided))
        await second.value
        #expect(coordinator.state == .loaded(.missing(.regionalTextNotProvided)))
    }

    @Test("A superseded load cannot overwrite the newer result or the invalidated state")
    func staleResultsAreDropped() async {
        let reader = GatedReader()
        let coordinator = SettingsLegalCoordinator(reader: reader)
        let old = Task { await coordinator.load(type: .userAgreement, market: .china) }
        while reader.continuations.count < 1 { await Task.yield() }
        let new = Task { await coordinator.load(type: .cancellationNotice, market: .china) }
        while reader.continuations.count < 2 { await Task.yield() }
        reader.continuations[1].resume(returning: .sourceDocument(SettingsSourceLegalCatalog.cancellationNotice))
        await new.value
        reader.continuations[0].resume(returning: .sourceDocument(SettingsSourceLegalCatalog.userAgreement))
        await old.value
        #expect(coordinator.state == .loaded(.sourceDocument(SettingsSourceLegalCatalog.cancellationNotice)))

        reader.continuations.removeAll()
        let pending = Task { await coordinator.load(type: .userAgreement, market: .china) }
        while reader.continuations.isEmpty { await Task.yield() }
        coordinator.invalidate()
        reader.continuations[0].resume(throwing: Boom())
        await pending.value
        #expect(coordinator.state == .idle)
    }

    @Test("A cancelled task never starts loading")
    func cancelledBeforeStart() async {
        let coordinator = SettingsLegalCoordinator(reader: SettingsBundledLegalReader())
        let task = Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            await coordinator.load(type: .userAgreement, market: .china)
        }
        await task.value
        #expect(coordinator.state == .idle)
    }

    @Test("The bundled reader uses its default approval only when none is passed")
    func bundledReaderApproval() async throws {
        let saved = SettingsBundledLegalReader.defaultPrivacyPolicyApproved
        defer { SettingsBundledLegalReader.defaultPrivacyPolicyApproved = saved }
        SettingsBundledLegalReader.defaultPrivacyPolicyApproved = true
        #expect(try await SettingsBundledLegalReader().document(type: .privacyPolicy, market: .china)
                == .sourceDocument(SettingsSourceLegalCatalog.privacyPolicy))
        #expect(try await SettingsBundledLegalReader(privacyPolicyApproved: false).document(type: .privacyPolicy, market: .china)
                == .missing(.pendingSourceText))
    }
}
