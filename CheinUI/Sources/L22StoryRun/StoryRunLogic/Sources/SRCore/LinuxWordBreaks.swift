#if os(Linux)
import _FoundationICU

package enum LinuxWordBreaks {
    package static func starts(_ text: [Character]) -> Set<Int> {
        var at = 0, index: [Int: Int] = [:], out: Set<Int> = []
        for (i, c) in text.enumerated() { index[at] = i; at += c.utf16.count }
        // ICU reports UTF-16 offsets like CFStringTokenizer. Keep its buffer alive until close.
        Array(String(text).utf16).withUnsafeBufferPointer { buffer in
            #if compiler(>=6.3)
            let open = swift_ubrk_open, close = swift_ubrk_close
            let first = swift_ubrk_first, next = swift_ubrk_next
            #else
            let open = ubrk_open, close = ubrk_close
            let first = ubrk_first, next = ubrk_next
            #endif
            var status = U_ZERO_ERROR
            guard let words = open(UBRK_WORD, "zh-Hans", buffer.baseAddress, Int32(buffer.count), &status) else { return }
            defer { close(words) }
            var offset = first(words)
            while offset != UBRK_DONE {
                if let i = index[Int(offset)] { out.insert(i) }
                offset = next(words)
            }
        }
        return out
    }
}
#endif
