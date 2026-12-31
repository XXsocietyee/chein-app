#if os(Linux)
import _FoundationICU

package enum LinuxWordBreaks {
    package static func starts(_ text: [Character]) -> Set<Int> {
        var at = 0, index: [Int: Int] = [:], out: Set<Int> = []
        for (i, c) in text.enumerated() { index[at] = i; at += c.utf16.count }
        // ICU reports UTF-16 offsets like CFStringTokenizer. Keep its buffer alive until close.
        Array(String(text).utf16).withUnsafeBufferPointer { buffer in
            var status = U_ZERO_ERROR
            guard let words = ubrk_open(UBRK_WORD, "zh-Hans", buffer.baseAddress, Int32(buffer.count), &status) else { return }
            defer { ubrk_close(words) }
            var offset = ubrk_first(words)
            while offset != UBRK_DONE {
                if let i = index[Int(offset)] { out.insert(i) }
                offset = ubrk_next(words)
            }
        }
        return out
    }
}
#endif
