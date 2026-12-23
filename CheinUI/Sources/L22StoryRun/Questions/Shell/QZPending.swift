import SRCore
import SRQuestions
import SwiftUI

// 还没合进来的题先用空画面占位，让外壳能编译。哪种题合进来，就删哪一段；删完这个文件也删。

public struct QZChoiceDotView: View {
    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {}
    public var body: some View { Color.clear }
}
public struct QZChoiceDotKeepsake: View {
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {}
    public var body: some View { Color.clear.frame(height: 1) }
}

public struct QZChoiceBambooView: View {
    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {}
    public var body: some View { Color.clear }
}
public struct QZChoiceBambooKeepsake: View {
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {}
    public var body: some View { Color.clear.frame(height: 1) }
}

public struct QZImageView: View {
    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {}
    public var body: some View { Color.clear }
}
public struct QZImageKeepsake: View {
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {}
    public var body: some View { Color.clear.frame(height: 1) }
}

public struct QZSpellView: View {
    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {}
    public var body: some View { Color.clear }
}
public struct QZSpellKeepsake: View {
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {}
    public var body: some View { Color.clear.frame(height: 1) }
}

public struct QZOrderView: View {
    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {}
    public var body: some View { Color.clear }
}
public struct QZOrderKeepsake: View {
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {}
    public var body: some View { Color.clear.frame(height: 1) }
}

public struct QZMatchView: View {
    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {}
    public var body: some View { Color.clear }
}
public struct QZMatchKeepsake: View {
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {}
    public var body: some View { Color.clear.frame(height: 1) }
}

public struct QZSortingView: View {
    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {}
    public var body: some View { Color.clear }
}
public struct QZSortingKeepsake: View {
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {}
    public var body: some View { Color.clear.frame(height: 1) }
}

public struct QZStoryView: View {
    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {}
    public var body: some View { Color.clear }
}
public struct QZStoryKeepsake: View {
    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {}
    public var body: some View { Color.clear.frame(height: 1) }
}
