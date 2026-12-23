import CheinDesign
import CheinRoute
import Testing
@testable import L01Frame

/// Page standard 12-22 (E): when neither the stamp total nor the month could be read, the home card has no count
/// (it draws "—"), never a 0 it does not know.
@Test func homePassHasNoCountWhenNothingWasRead() {
    let pass = L01HomeContent.pass(month: .failed(message: ""), stamps: .failed(message: ""), city: "", nearby: [], lang: .zh)
    #expect(pass.count == nil)
    #expect(L01HomeContent.empty.pass.count == nil)
}

@Test func homePassCountIsTheStampTotalWhenItWasRead() {
    let pass = L01HomeContent.pass(month: .failed(message: ""), stamps: .loaded(7), city: "", nearby: [], lang: .zh)
    #expect(pass.count == 7)
}
