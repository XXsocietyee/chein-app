import CheinAssets
import CheinDesign
import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The host owns authentication and supplies only the current account's approved avatar thumbnail.
public struct L01CurrentAccount: Equatable, Sendable {
    public let id: Int
    public let nickname: String
    public let avatarData: Data?
    /// The server's address of the photo, shown while there is no approved thumbnail.
    public let avatarURL: String?
    /// False until the server has told the name: an empty name is then unknown, not "not set" (QA-517).
    public let nicknameKnown: Bool

    public init(id: Int, nickname: String, avatarData: Data? = nil, avatarURL: String? = nil, nicknameKnown: Bool = true) {
        self.id = id
        self.nickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        self.avatarData = avatarData
        let address = avatarURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.avatarURL = address.isEmpty ? nil : address
        self.nicknameKnown = nicknameKnown
    }
}

/// A host binding with a nil account is distinct from an unbound prototype.
enum L01AccountSource: Equatable, Sendable {
    case preview
    case signedOut
    case signedIn(L01CurrentAccount)

    init(_ account: L01CurrentAccount?) {
        if let account, account.id > 0 {
            self = .signedIn(account)
        } else {
            self = .signedOut
        }
    }

    var account: L01CurrentAccount? {
        guard case .signedIn(let account) = self else { return nil }
        return account
    }

    func profileState(_ state: String) -> String {
        switch self {
        case .preview: state
        case .signedOut: "signed-out"
        case .signedIn: "normal"
        }
    }
}

extension EnvironmentValues {
    @Entry var l01Account: L01AccountSource = .preview
}

public extension View {
    func cheinCurrentAccount(_ account: L01CurrentAccount?) -> some View {
        let source = L01AccountSource(account)
        return environment(\.l01Account, source)
            .environment(\.cheinMe, source.account.map { CheinMe(nickname: $0.nickname, avatarData: $0.avatarData) })
    }
}

extension L01CurrentAccount {
    var displayName: CheinCopy {
        if !nickname.isEmpty { return CheinCopy(zh: nickname, en: nickname) }
        // The line keeps its height while the name is not known yet.
        return nicknameKnown ? CheinCopy(zh: "未设置昵称", en: "No nickname set") : CheinCopy(zh: " ", en: " ")
    }
}

struct L01CurrentAvatar: View {
    @Environment(\.l01Account) private var source
    let size: CGFloat

    var body: some View {
        if source == .preview {
            L01Avatar(path: L01Pictures.meAvatar, size: size)
        } else {
            portrait
                .frame(width: size, height: size)
                .clipShape(Circle())
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private var portrait: some View {
        #if canImport(UIKit)
        if let data = source.account?.avatarData, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            remote
        }
        #else
        remote
        #endif
    }

    @ViewBuilder private var remote: some View {
        if let url = source.account?.avatarURL.flatMap({ URL(string: $0) }) {
            CheinRemotePicture(url: url) { _ in placeholder }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Image(systemName: "person.crop.circle.fill")
            .resizable().scaledToFit()
            .foregroundStyle(CheinColor.textSecondary)
    }
}
