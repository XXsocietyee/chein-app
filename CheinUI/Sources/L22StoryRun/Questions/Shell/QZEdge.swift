import SwiftUI

extension DragGesture.Value {
    /// 从左边缘 24 以内起手，那是系统和故事页的「返回」：东西不跟着动，点一下照样算。
    var steady: CGPoint { startLocation.x < 24 ? startLocation : location }
}
