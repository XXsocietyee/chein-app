import Testing
@testable import L17Topics

/// A live project row's cover: the first https picture, as the topic reads take theirs; blank, relative or none: the
/// symbol tile.
@MainActor @Suite struct ProjectCoverTests {
    private func row(_ cover: String?) -> L17LiveProject {
        L17LiveProject(id: 301, kind: "topic", title: "老城厢年份线索", state: "running", stateText: "进行中",
                       when: "12月13日 – 1月31日", address: nil, signups: 46, views: 1288, invite: false, cover: cover)
    }

    @Test func aRowWithACover() {
        let address = "https://example.invalid/upload/cover.jpg"
        #expect(L17LiveCover.address(address) == address)
        let project: L17Project = L17Live.project(row(address))
        #expect(project.liveCover == address)
        #expect(project.cover == address)
    }

    @Test func aListOfPicturesTakesTheFirstUsableOne() {
        let first = "https://example.invalid/a.jpg"
        #expect(L17LiveCover.address(" upload/rel.jpg , \(first);https://example.invalid/b.jpg") == first)
    }

    @Test func aBlankOrUnusableCover() {
        #expect(L17LiveCover.address("") == nil)
        #expect(L17LiveCover.address("   ") == nil)
        #expect(L17LiveCover.address("upload/cover.jpg") == nil)
        #expect(L17LiveCover.address("http://example.invalid/cover.jpg") == nil)
        #expect(L17Live.project(row("  ")).liveCover == nil)
        #expect(L17Live.project(row("upload/cover.jpg")).liveCover == nil)
    }

    @Test func aRowWithoutACover() {
        #expect(L17LiveCover.address(nil) == nil)
        #expect(L17Live.project(row(nil)).liveCover == nil)
        #expect(L17Live.project(row(nil)).cover == nil)
    }
}
