import Foundation
#if canImport(DeclaredAgeRange) && os(iOS)
import DeclaredAgeRange
import UIKit
#endif

/// The system's answer to an age range request. Memory only: never stored, logged or sent.
public enum CheinAgeRangeReply: Equatable, Sendable {
    /// The upper bound is the next gate above the person's age: 16–17 arrives as 16...18.
    case range(lower: Int?, upper: Int?)
    case declined
    /// An error, an older system, a missing permission.
    case unavailable
}

public enum CheinAgeEligibility: Equatable, Sendable {
    case applies, doesNotApply, unavailable
}

/// The one place that talks to the system's Declared Age Range. The system draws its own sheet and remembers the choice.
@MainActor public enum CheinAgeRangeBridge {
    private static var running: Task<CheinAgeRangeReply, Never>?

    /// Whether the system says age features apply to this person. `isEligibleForAgeFeatures` is iOS 26.2+ and needs the
    /// 26.2 SDK (Xcode 26.2, Swift 6.2.3); without either the answer is `.unavailable`.
    public static func eligibility() async -> CheinAgeEligibility {
        #if canImport(DeclaredAgeRange) && os(iOS) && compiler(>=6.2.3)
        if #available(iOS 26.2, *) {
            do {
                return try await AgeRangeService.shared.isEligibleForAgeFeatures ? .applies : .doesNotApply
            } catch {
                return .unavailable
            }
        }
        #endif
        return .unavailable
    }

    /// Asks the system (iOS 26+). A second call while its sheet is open waits for the same answer.
    public static func request(gates: [Int]) async -> CheinAgeRangeReply {
        if let running { return await running.value }
        let task = Task { await ask(gates) }
        running = task
        let reply = await task.value
        running = nil
        return reply
    }

    /// Returns once the app is in front and no alert or running transition is in the way of the system's sheet.
    public static func waitUntilPresentable() async {
        #if canImport(DeclaredAgeRange) && os(iOS)
        while !Task.isCancelled {
            if let top = topController(), !top.isBeingPresented, !top.isBeingDismissed, !(top is UIAlertController) { return }
            try? await Task.sleep(for: .milliseconds(500))
        }
        #endif
    }

    private static func ask(_ gates: [Int]) async -> CheinAgeRangeReply {
        #if canImport(DeclaredAgeRange) && os(iOS)
        if #available(iOS 26.0, *) {
            guard let presenter = topController() else { return .unavailable }
            do {
                switch try await response(gates: gates, in: presenter) {
                case .sharing(let range): return .range(lower: range.lowerBound, upper: range.upperBound)
                case .declinedSharing: return .declined
                @unknown default: return .unavailable
                }
            } catch {
                return .unavailable
            }
        }
        #endif
        return .unavailable
    }

    #if canImport(DeclaredAgeRange) && os(iOS)
    /// The system takes one to three ascending gates.
    @available(iOS 26.0, *)
    private static func response(gates: [Int], in presenter: UIViewController) async throws -> AgeRangeService.Response {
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
    #endif
}
