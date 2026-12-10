@testable import CHALLADesignSystem
import SwiftUI
import Testing

struct CHALLAColorParsedTests {

    @Test("hex는 # 유무·대소문자와 무관하게 같은 색이다", arguments: ["#FF1887", "FF1887", "ff1887"])
    func parsesHex(hex: String) {
        #expect(CHALLAColor.parsed(hex: hex) == Color(red: 255 / 255, green: 24 / 255, blue: 135 / 255))
    }

    @Test("형식이 어긋난 hex는 중립색으로 접는다", arguments: ["", "12345", "GGGGGG", "#FF18871"])
    func fallsBackOnMalformedHex(hex: String) {
        #expect(CHALLAColor.parsed(hex: hex) == CHALLAColor.Label.neutral)
    }
}
