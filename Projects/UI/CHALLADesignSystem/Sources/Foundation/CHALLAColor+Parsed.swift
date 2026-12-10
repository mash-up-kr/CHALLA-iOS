import SwiftUI

public extension CHALLAColor {

    /// 서버가 정한 색. 방 커버 팔레트처럼 토큰이 될 수 없는 색을 칠할 때 쓴다.
    /// `#` 유무·대소문자는 가리지 않고, 6자리 hex가 아니면 `Label.neutral`로 접는다 —
    /// 토큰용 `Color(hex:)`는 잘못된 값을 검정으로 바꿔서 서버 값에 쓰면 오류가 색으로 드러나지 않는다.
    static func parsed(hex: String) -> Color {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else {
            return Label.neutral
        }
        return Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
