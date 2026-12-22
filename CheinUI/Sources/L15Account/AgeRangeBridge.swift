import CheinRoute
import Foundation
#if canImport(DeclaredAgeRange) && os(iOS)
import DeclaredAgeRange
import UIKit
#endif

/// What the system Declared Age Range sheet told us (iOS 26+). Never treated as a birth date: it only lets an
/// external-game launch (App Store 4.7.5) skip the form when the person shares an 18+ range, or go straight to the
/// under-18 result. Everything else falls back to the birth-date form.
/// Gates come from the per-market age policy (`CheinAgeGate.current.declaredAgeGates`): US [13, 16, 18] (Texas SB 2420
/// categories), CN [18] (birth-date path). With teen access off only the 18 gate decides: any range below 18 is
/// `.under18`, and a declined or unknown answer is never adult (it falls back to the birth-date form).
enum L15DeclaredAge: Equatable {
    case adult
    case under18
    case unknown
}

enum L15AgeRangeBridge {
    /// Asks the system once. Returns `.unknown` below iOS 26, without the framework, or when the person declines.
    @MainActor
    static func request() async -> L15DeclaredAge {
        #if canImport(DeclaredAgeRange) && os(iOS)
        if #available(iOS 26.0, *) {
            return await L15AgeRangeRequest.run()
        }
        #endif
        return .unknown
    }
}

#if canImport(DeclaredAgeRange) && os(iOS)
@available(iOS 26.0, *)
@MainActor
private enum L15AgeRangeRequest {
    static func run() async -> L15DeclaredAge {
        guard let presenter = topController() else { return .unknown }
        do {
            let response = try await request(gates: CheinAgeGate.current.declaredAgeGates, in: presenter)
            switch response {
            case .sharing(let range):
                if let lower = range.lowerBound, lower >= 18 { return .adult }
                if let upper = range.upperBound, upper < 18 { return .under18 }
                return .unknown
            case .declinedSharing:
                return .unknown
            @unknown default:
                return .unknown
            }
        } catch {
            return .unknown
        }
    }

    /// The system takes one to three ascending gates.
    private static func request(gates: [Int], in presenter: UIViewController) async throws -> AgeRangeService.Response {
        let sorted = Array(Set(gates.filter { $0 > 0 })).sorted()
        switch sorted.count {
        case 3: return try await AgeRangeService.shared.requestAgeRange(ageGates: sorted[0], sorted[1], sorted[2], in: presenter)
        case 2: return try await AgeRangeService.shared.requestAgeRange(ageGates: sorted[0], sorted[1], in: presenter)
        case 1: return try await AgeRangeService.shared.requestAgeRange(ageGates: sorted[0], in: presenter)
        default: return try await AgeRangeService.shared.requestAgeRange(ageGates: 18, in: presenter)
        }
    }

    private static func topController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}
#endif
