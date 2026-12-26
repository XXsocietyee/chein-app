import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A JSON request body as typed values, for contract tests that pin wire fields.
///
/// `JSONSerialization.jsonObject` cast to `[String: AnyHashable]` compares unequal on Linux
/// (swift-corelibs returns NSNumber, and its NSNumber has no custom AnyHashable representation, so
/// `AnyHashable(NSNumber(81)) != AnyHashable(81)`). This type is decoded with `JSONDecoder` on every
/// platform and is stricter than the old helper: `true` and `1` are different values here.
enum ContractWireJSON: Equatable, Decodable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([ContractWireJSON])
    case object([String: ContractWireJSON])

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if value.decodeNil() { self = .null }
        else if let bool = try? value.decode(Bool.self) { self = .bool(bool) }
        else if let int = try? value.decode(Int.self) { self = .int(int) }
        else if let double = try? value.decode(Double.self) { self = .double(double) }
        else if let string = try? value.decode(String.self) { self = .string(string) }
        else if let array = try? value.decode([ContractWireJSON].self) { self = .array(array) }
        else { self = .object(try value.decode([String: ContractWireJSON].self)) }
    }

    /// The request's JSON object body, or nil when there is no body or it is not a JSON object.
    static func object(_ request: URLRequest) -> [String: ContractWireJSON]? {
        guard let body = request.httpBody, case .object(let fields)? = try? JSONDecoder().decode(ContractWireJSON.self, from: body) else { return nil }
        return fields
    }
}

extension ContractWireJSON: ExpressibleByNilLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral,
    ExpressibleByFloatLiteral, ExpressibleByStringLiteral, ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral {
    init(nilLiteral: ()) { self = .null }
    init(booleanLiteral value: Bool) { self = .bool(value) }
    init(integerLiteral value: Int) { self = .int(value) }
    init(floatLiteral value: Double) { self = .double(value) }
    init(stringLiteral value: String) { self = .string(value) }
    init(arrayLiteral elements: ContractWireJSON...) { self = .array(elements) }
    init(dictionaryLiteral elements: (String, ContractWireJSON)...) { self = .object(Dictionary(uniqueKeysWithValues: elements)) }
}
