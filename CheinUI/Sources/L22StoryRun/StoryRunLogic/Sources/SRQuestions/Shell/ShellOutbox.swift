import Foundation

/// 交上去之前先存一份：断网、杀掉重进都还在。只存玩家交了什么，不存对错。
public struct QZSavedRequest: Codable, Equatable, Sendable {
    private enum Kind: String, Codable, Sendable { case pick, picks, slots, order, pairs, placement, round, branch }
    public private(set) var version = 1
    /// 哪个账号的哪一局。换了账号、换了一局，读不到别人的。
    public let scope: String, questionID: String, requestID: String
    /// 剧情选择是在哪一段交的。服务器已经走到下一段，就说明这份收到了。
    public let stepID: String?
    /// 逐项判的第几次。服务器已经判过这一次，就说明这份收到了。
    public let seq: Int?
    private let kind: Kind
    private var index: Int?, option: String?, slots: [String: String]?, ids: [String]?, pairs: [QZPair]?, placement: [String: String]?, bin: String?, rows: [String]?

    public init(_ request: QZSession.Request, scope: String, stepID: String?) {
        self.scope = scope; questionID = request.questionID; requestID = request.id; self.stepID = stepID; seq = request.seq
        switch request.payload {
        case let .pick(i, id): kind = .pick; index = i; option = id
        case let .picks(list): kind = .picks; ids = list
        case let .slots(map):
            kind = .slots
            var text: [String: String] = [:]
            for (k, v) in map { text[String(k)] = v }
            slots = text
        case let .order(list): kind = .order; ids = list
        case let .pairs(list): kind = .pairs; pairs = list
        case let .placement(map): kind = .placement; placement = map
        case let .round(b, r, inside): kind = .round; bin = b; rows = r; ids = inside
        case let .branch(i, id): kind = .branch; index = i; option = id
        }
    }

    public var payload: QZPayload? {
        switch kind {
        case .pick:
            guard let index, let option else { return nil }
            return .pick(index: index, optionID: option)
        case .picks: return ids.map { QZPayload.picks($0) }
        case .branch:
            guard let index, let option else { return nil }
            return .branch(index: index, optionID: option)
        case .slots:
            guard let slots else { return nil }
            var map: [Int: String] = [:]
            for (k, v) in slots { guard let i = Int(k) else { return nil }; map[i] = v }
            return .slots(map)
        case .order: return ids.map { QZPayload.order($0) }
        case .pairs: return pairs.map { QZPayload.pairs($0) }
        case .round:
            guard let bin, let rows, let ids else { return nil }
            return .round(bin: bin, rows: rows, inside: ids)
        case .placement: return placement.map { QZPayload.placement($0) }
        }
    }
}

/// 存在哪由主机给。默认 `QZFileOutbox`；预览和测试用 `QZMemoryOutbox`。
public protocol QZOutbox: AnyObject {
    func load(scope: String, questionID: String) -> QZSavedRequest?
    /// 返回 false 就是没存上（磁盘满）。照样会交，只是杀掉重进找不回来。
    @discardableResult func save(_ value: QZSavedRequest) -> Bool
    /// 只删这一次的：后来又交了新的，不能被旧回执删掉。
    func remove(scope: String, questionID: String, requestID: String)
}

public final class QZMemoryOutbox: QZOutbox {
    private var values: [String: QZSavedRequest] = [:]
    public init() {}
    private func key(_ scope: String, _ id: String) -> String { "\(scope.utf8.count):\(scope)\(id)" }
    public func load(scope: String, questionID: String) -> QZSavedRequest? { values[key(scope, questionID)] }
    @discardableResult public func save(_ value: QZSavedRequest) -> Bool { values[key(value.scope, value.questionID)] = value; return true }
    public func remove(scope: String, questionID: String, requestID: String) {
        let k = key(scope, questionID)
        if values[k]?.requestID == requestID { values[k] = nil }
    }
}

/// 一道题一个小文件，写的时候整份替换，不会写一半。
public final class QZFileOutbox: QZOutbox {
    private let folder: URL
    public init(folder: URL) { self.folder = folder }
    public static func standard() -> QZFileOutbox {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return QZFileOutbox(folder: base.appendingPathComponent("StoryRunOutbox", isDirectory: true))
    }

    /// 文件名用散列，题号里有什么字符都不怕；读的时候再核对原文。
    static func name(scope: String, questionID: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in "\(scope.utf8.count):\(scope)\(questionID)".utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        return String(hash, radix: 16) + ".json"
    }
    private func url(_ scope: String, _ id: String) -> URL { folder.appendingPathComponent(QZFileOutbox.name(scope: scope, questionID: id)) }

    public func load(scope: String, questionID: String) -> QZSavedRequest? {
        guard let data = try? Data(contentsOf: url(scope, questionID)),
              let value = try? JSONDecoder().decode(QZSavedRequest.self, from: data),
              value.version == 1, value.scope == scope, value.questionID == questionID else { return nil }
        return value
    }
    @discardableResult public func save(_ value: QZSavedRequest) -> Bool {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let to = url(value.scope, value.questionID), draft = to.appendingPathExtension("new")
            try JSONEncoder().encode(value).write(to: draft)
            return rename(draft.path, to.path) == 0
        } catch { return false }
    }
    public func remove(scope: String, questionID: String, requestID: String) {
        guard load(scope: scope, questionID: questionID)?.requestID == requestID else { return }
        try? FileManager.default.removeItem(at: url(scope, questionID))
    }
}
