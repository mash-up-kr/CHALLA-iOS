import CHALLADesignSystem
import CHALLAImageKit
import SwiftUI

/// Component > Vector Image 검수 화면.
/// 도안 3종 × 서버 색, 방 카드 스티커 슬롯 조합, 빈 상태(URL 없음·받기 실패)를 나열한다.
/// 도안은 네트워크 대신 이 화면에 박아 둔 SVG를 로더에 주입해 그린다 — 실제 스티커 원본은 서버에만 있다.
struct VectorImageGallery: View {

    @State private var loader = VectorDrawingLoader(fetcher: SampleDrawingFetcher())

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 40) {
                colorSection
                cardSection
                emptySection
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(CHALLAColor.Background.surface)
        .environment(\.challaVectorDrawingLoader, loader)
        .navigationTitle("Vector Image")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - 색 섹션

    /// 같은 도안을 서버 색마다 칠한다. 마지막 칸은 형식이 어긋난 hex라 중립색이 정상.
    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            galleryTitle("도안 × 서버 색")
            galleryCaption("CHALLAColor.parsed(hex:) — 마지막 칸 \"12345\"는 Label.neutral")
            ForEach(SampleDrawing.allCases, id: \.self) { drawing in
                HStack(spacing: 8) {
                    ForEach(Self.serverHexes, id: \.self) { hex in
                        CHALLAVectorImage(url: drawing.url, color: CHALLAColor.parsed(hex: hex))
                            .frame(width: 36, height: 48)
                            .background(CHALLAColor.Static.black)
                            .clipShape(RoundedRectangle(cornerRadius: CHALLARadius.small))
                    }
                }
            }
        }
    }

    // MARK: - 카드 섹션

    /// 방 카드 스티커 슬롯 — 카드 전체를 덮고 넘친 만큼 잘리는지 확인한다.
    private var cardSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            galleryTitle("방 카드 스티커 슬롯")
            galleryCaption("사진 없는 카드 위·딤 아래에 깔린다")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(SampleDrawing.allCases, id: \.self) { drawing in
                        CHALLARoomCard(title: "커버 미리보기", memberCount: 3, photo: nil, variant: .plain) {
                            CHALLAVectorImage(url: drawing.url, color: CHALLAColor.parsed(hex: "#22F662"))
                        }
                    }
                }
            }
        }
    }

    // MARK: - 빈 상태 섹션

    /// 그릴 것이 없을 때 — 검은 바탕만 보이면 정상.
    private var emptySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            galleryTitle("빈 상태")
            galleryCaption("URL 없음 · 받기 실패 — 아무것도 그리지 않는다")
            HStack(spacing: 8) {
                ForEach([nil, SampleDrawingFetcher.failingURL], id: \.self) { url in
                    CHALLAVectorImage(url: url, color: CHALLAColor.parsed(hex: "#FF1887"))
                        .frame(width: 72, height: 96)
                        .background(CHALLAColor.Static.black)
                        .clipShape(RoundedRectangle(cornerRadius: CHALLARadius.small))
                }
            }
        }
    }

    private static let serverHexes = ["#FF1887", "FF4D01", "d5f700", "#22F662", "#10E6D8", "#508EFF", "12345"]

    private func galleryTitle(_ text: String) -> some View {
        Text(text)
            .challaFont(.body.large.bold)
            .foregroundStyle(CHALLAColor.Label.strong)
    }

    private func galleryCaption(_ text: String) -> some View {
        Text(text)
            .challaFont(.body.xsmall.bold)
            .foregroundStyle(CHALLAColor.Label.alternative)
    }
}

// MARK: - 샘플 도안

/// 서버 스티커와 같은 문법(`<rect>`와 직선 `<path>`)만 쓴 검수용 도안.
private enum SampleDrawing: String, CaseIterable {
    case stripes
    case zigzag
    case star

    var url: URL? {
        URL(string: "https://gallery.challa.invalid/\(rawValue).svg")
    }

    var svg: String {
        switch self {
        case .stripes:
            """
            <svg viewBox="0 0 205 272">
            <rect x="0" y="20" width="205" height="24"/>
            <rect x="0" y="124" width="205" height="24"/>
            <rect x="0" y="228" width="205" height="24"/>
            </svg>
            """
        case .zigzag:
            """
            <svg viewBox="0 0 205 272">
            <path d="M0 200 L40 160 L80 200 L120 160 L160 200 L205 160 L205 272 L0 272 Z"/>
            </svg>
            """
        case .star:
            """
            <svg viewBox="0 0 205 272">
            <path d="M102 70 L120 120 L172 120 L130 150 L146 200 L102 170 L58 200 L74 150 L32 120 L84 120 Z"/>
            </svg>
            """
        }
    }
}

/// 샘플 도안을 HTTP 200 응답처럼 돌려주는 가짜 페처. 로더가 HTTP 응답만 받아들여 상태 코드까지 흉내 낸다.
private struct SampleDrawingFetcher: ImageDataFetching {

    static let failingURL = URL(string: "https://gallery.challa.invalid/missing.svg")

    func fetch(_ url: URL) async throws -> (Data, URLResponse) {
        guard let drawing = SampleDrawing.allCases.first(where: { $0.url == url }) else {
            throw URLError(.fileDoesNotExist)
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
        return (Data(drawing.svg.utf8), response ?? URLResponse())
    }
}

#Preview {
    NavigationStack {
        VectorImageGallery()
    }
}
