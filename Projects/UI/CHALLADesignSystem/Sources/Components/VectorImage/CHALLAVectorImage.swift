import CHALLAImageKit
import SwiftUI

/// 원격 SVG 도안을 받아 한 색으로 칠하는 벡터 이미지.
///
/// - 파일에 박힌 색은 쓰지 않는다 — 같은 도안을 사용자가 고른 색으로 칠하기 때문이다 (방 커버 스티커: 도안 7 × 색 7)
/// - iOS가 SVG를 런타임에 디코딩하지 못해 `VectorDrawingLoader`가 도형으로 읽은 것을 `Path`로 채운다
/// - 도안은 뷰 크기에 비율 유지로 꽉 채우고(aspect fill) 가운데 맞춘다. 넘친 부분은 호출부가 자른다
/// - 받아 오기 전·실패는 아무것도 그리지 않는다
/// - 장식이라 VoiceOver에서 숨긴다. 이름이 필요한 자리는 호출부가 라벨을 붙인다
///
/// ```swift
/// CHALLAVectorImage(url: sticker.imageURL, color: CHALLAColor.parsed(hex: sticker.color.hex))
/// ```
public struct CHALLAVectorImage: View {

    // MARK: - 프로퍼티와 init

    private let url: URL?
    private let color: Color

    @Environment(\.challaVectorDrawingLoader) private var loader
    @State private var drawing: VectorDrawing?

    /// - Parameters:
    ///   - url: SVG 주소. nil이면 아무것도 그리지 않는다.
    ///   - color: 도형 전체를 채울 색.
    public init(url: URL?, color: Color) {
        self.url = url
        self.color = color
    }

    // MARK: - Body

    public var body: some View {
        Group {
            if let drawing, !drawing.isEmpty {
                VectorDrawingShape(drawing: drawing).fill(color)
            } else {
                Color.clear
            }
        }
        .accessibilityHidden(true)
        .task(id: url) { await load() }
    }

    // MARK: - 로딩

    private func load() async {
        guard let url else {
            drawing = nil
            return
        }
        drawing = try? await loader.drawing(from: url)
    }
}

/// 채우기 규칙은 SVG 기본값(nonzero)을 그대로 쓴다 — 도안의 구멍이 감김 방향으로 표현돼 있다.
private struct VectorDrawingShape: Shape {

    let drawing: VectorDrawing

    func path(in rect: CGRect) -> Path {
        drawing.path(in: rect)
    }
}
