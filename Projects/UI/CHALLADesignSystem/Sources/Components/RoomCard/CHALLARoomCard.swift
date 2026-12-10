import SwiftUI

/// 디자인 시스템 방 카드.
/// 방 대표 사진 위에 딤 그라데이션을 깔고 제목·인원을 겹쳐 보여주며,
/// 하단 요소는 방 상태(`CHALLARoomCardVariant`)에 따라 갈린다 — 촬영 중(사진 찍기 뱃지) · 인화 대기(남은 시간 뱃지) · 인화 완료(확인하기 버튼) · 없음(커버 미리보기).
/// 홈 방 목록의 가로 스크롤에 쓰이며, 크기는 시안 고정(200×266) — 기기 폭과 무관한 물건 크기다.
///
/// 사진은 이미 로드된 `Image`를 받고, 커버 스티커는 뷰 슬롯으로 받는다 — 로딩·색칠이 모두 호출부 책임이라
/// 이 컴포넌트는 네트워크의 존재를 모른다.
/// 인화 대기의 남은 시간도 표시 문자열로 받는다 — 시간 계산과 1초 갱신은 호출부(Feature)의 몫이고 카드는 그림이다.
/// 카드 자체의 탭은 받지 않는다 — 카드는 그림이고, 탭은 호출부가 Button 등으로 감싸서 처리한다.
/// 하단 뱃지·버튼만 예외로 자기 액션을 갖는다 (카드 탭과 다른 곳으로 가기 때문).
///
/// ```swift
/// CHALLARoomCard(title: "친구들과 강릉 여행", memberCount: 1, photo: photo,
///                variant: .shooting(isPreparing: false, onShoot: { store.send(.shootTapped) }))
/// CHALLARoomCard(title: "친구들과 유럽 여행", memberCount: 5, photo: photo,
///                variant: .printWaiting(remainingTime: "2:15:32"))
/// CHALLARoomCard(title: "친구들과 유럽 여행", memberCount: 12, photo: nil, variant: .plain) {
///     CHALLAVectorImage(url: sticker.imageURL, color: CHALLAColor.parsed(hex: sticker.color.hex))
/// }
/// ```
/// 방 카드 하단 요소. 카드가 제네릭(스티커 슬롯)이라 안에 두면 `CHALLARoomCard<A>.Variant`와
/// `CHALLARoomCard<B>.Variant`가 서로 다른 타입이 돼 호출부가 타입을 적을 수 없다.
public enum CHALLARoomCardVariant {
    /// 촬영 중 — 테마 색 카메라 뱃지에 "사진 찍기"를 보여준다.
    /// 찍은 장수는 싣지 않는다 — 2차 시안이 `21/24`를 문구로 바꿨다 (7531:88599 주석).
    /// isPreparing이면 뱃지가 스피너로 바뀌고 눌리지 않는다.
    /// 준비가 카드마다 따로 도므로 어느 방을 눌렀는지도 이 값으로 드러난다.
    /// onShoot이 nil이면 뱃지는 눌리지 않는 그림으로 남는다
    /// (촬영으로 갈 수 없는 자리에서 눌리는 것처럼 보이지 않게 한다).
    case shooting(isPreparing: Bool, onShoot: (() -> Void)?)
    /// 인화 대기 — 어두운 시계 뱃지에 남은 시간 문자열을 보여준다. 뱃지는 눌리지 않는 그림이다.
    case printWaiting(remainingTime: String)
    /// 인화 완료 — 테마 색 확인하기 버튼. 같은 색 글로우로 시선을 끈다.
    /// onConfirm이 nil이면 버튼 모양의 그림으로 남는다.
    case printed(onConfirm: (() -> Void)?)
    /// 하단 요소 없음 — 커버 이미지 수정 화면의 미리보기처럼 상태와 무관하게 커버만 보여주는 자리.
    case plain
}

/// 촬영 중 뱃지 문구 — 뱃지 표시와 VoiceOver 라벨이 같은 문장을 쓴다.
/// 카드가 제네릭(스티커 슬롯)이라 안에 둘 수 없다 — 제네릭 타입은 static 저장 프로퍼티를 갖지 못한다.
private let shootingBadgeTitle = "사진 찍기"

public struct CHALLARoomCard<CoverSticker: View>: View {

    // MARK: - 프로퍼티와 init

    @Environment(\.challaTheme) private var theme

    private let title: String
    private let memberCount: Int
    private let photo: Image?
    private let variant: CHALLARoomCardVariant
    private let coverSticker: CoverSticker

    /// - Parameters:
    ///   - title: 방 이름. 길면 줄바꿈된다.
    ///   - memberCount: 참여 인원 수 (제목 아래 person 아이콘 옆).
    ///   - photo: 방 대표 사진 또는 커버 이미지. nil이면 바닥색만 보인다 (로딩 전·사진 없음 대응).
    ///   - variant: 방 상태별 하단 요소.
    ///   - coverSticker: 방 커버 스티커 자리. 사진 위·딤 아래에 카드 전체 크기로 깔리고 넘친 만큼 잘린다.
    ///     스티커 그림과 색은 호출부가 정한다 — DS는 도안을 갖지 않는다.
    public init(
        title: String,
        memberCount: Int,
        photo: Image?,
        variant: CHALLARoomCardVariant,
        @ViewBuilder coverSticker: () -> CoverSticker
    ) {
        self.title = title
        self.memberCount = memberCount
        self.photo = photo
        self.variant = variant
        self.coverSticker = coverSticker()
    }

    // MARK: - Body

    public var body: some View {
        ZStack {
            background
            content
        }
        .frame(width: RoomCardMetric.width, height: RoomCardMetric.height)
        .clipShape(RoundedRectangle(cornerRadius: CHALLARadius.large))
        // 테두리는 clip 뒤에 얹어야 잘리지 않고 모서리를 따라 온전히 그려진다.
        .overlay {
            RoundedRectangle(cornerRadius: CHALLARadius.large)
                .strokeBorder(CHALLAColor.Line.normal, lineWidth: RoomCardMetric.borderWidth)
        }
        // 뱃지가 버튼일 때는 그 버튼이 따로 읽혀야 해서 카드를 하나로 합치지 않는다.
        .accessibilityElement(children: hasAction ? .contain : .ignore)
        .accessibilityLabel(hasAction ? Text("") : Text(cardAccessibilityLabel))
    }

    // MARK: - 배경

    /// 사진 채움은 FilmCard와 같은 방식 — Color가 크기를 잡고 사진은 overlay로 얹어 넘친 만큼 잘라낸다.
    /// 층 순서는 시안 그대로: 사진 → 커버 스티커 → 딤.
    private var background: some View {
        baseColor
            .overlay {
                if let photo {
                    photo
                        .resizable()
                        .scaledToFill()
                        // clip은 그림만 자르고 히트 테스트는 못 자른다 — 넘친 사진이
                        // 호출부 Button의 탭 영역을 옆 카드까지 넓히므로 탭에서 뺀다 (#120).
                        .allowsHitTesting(false)
                }
            }
            .overlay { coverSticker.allowsHitTesting(false) }
            .clipped()
            .overlay { scrim }
    }

    /// 사진이 없을 때의 바닥. 커버 미리보기(plain)는 시안이 검정, 목록 카드는 로딩 전 자리라 level2.
    private var baseColor: Color {
        if case .plain = variant {
            return CHALLAColor.Static.black
        }
        return CHALLAColor.Background.level2
    }

    /// 위에서 아래로 깔리는 딤 2겹 — 검정(0.8→0.2, 상단 텍스트 가독성) + 흰색 하이라이트(0.2→0).
    private var scrim: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: CHALLAColor.Static.black.opacity(RoomCardMetric.scrimTopOpacity), location: 0),
                    .init(color: CHALLAColor.Static.black.opacity(RoomCardMetric.scrimBottomOpacity), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            LinearGradient(
                stops: [
                    .init(color: CHALLAColor.Static.white.opacity(RoomCardMetric.highlightOpacity), location: 0),
                    .init(color: .clear, location: RoomCardMetric.highlightEnd)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    // MARK: - 콘텐츠

    /// 위(제목·인원)와 아래(상태별 요소)를 Spacer로 밀어낸다.
    /// Figma의 gap 146은 카드 높이에서 나온 파생값이라 하드코딩하지 않는다.
    private var content: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: RoomCardMetric.titleMemberGap) {
                Text(title)
                    .challaFont(.body.medium.bold)
                    .foregroundStyle(CHALLAColor.Label.normal)
                    .frame(maxWidth: .infinity, alignment: .leading)
                memberRow
            }
            Spacer(minLength: 0)
            bottomElement
        }
        .padding(RoomCardMetric.contentPadding)
    }

    private var memberRow: some View {
        HStack(spacing: RoomCardMetric.memberIconGap) {
            CHALLAIcon.person.image(size: .size14, color: CHALLAColor.Label.subtle)
            Text("\(memberCount)")
                .challaFont(.description.large.bold)
                .foregroundStyle(CHALLAColor.Label.subtle)
        }
    }

    private var hasAction: Bool {
        switch variant {
        case let .shooting(_, onShoot): onShoot != nil
        case .printWaiting: false
        case let .printed(onConfirm): onConfirm != nil
        case .plain: false
        }
    }

    private var cardAccessibilityLabel: String {
        switch variant {
        case .shooting:
            "\(title), \(memberCount)명 참여, 촬영 중"
        case let .printWaiting(remaining):
            "\(title), \(memberCount)명 참여, 인화까지 \(remaining) 남음"
        case .printed:
            "\(title), \(memberCount)명 참여, 인화 완료"
        case .plain:
            "\(title), \(memberCount)명 참여"
        }
    }

    // MARK: - 상태별 하단 요소

    @ViewBuilder
    private var bottomElement: some View {
        switch variant {
        case let .shooting(isPreparing, onShoot):
            shootingBadge(isPreparing: isPreparing, onShoot: onShoot)
        case let .printWaiting(remaining):
            waitingBadge(remaining: remaining)
        case let .printed(onConfirm):
            confirmButton(onConfirm: onConfirm)
        case .plain:
            EmptyView()
        }
    }

    @ViewBuilder
    private func shootingBadge(isPreparing: Bool, onShoot: (() -> Void)?) -> some View {
        if let onShoot {
            Button(action: onShoot) {
                shootingBadgeSurface(isPreparing: isPreparing)
            }
            .buttonStyle(.plain)
            .disabled(isPreparing)
            .accessibilityLabel(shootingBadgeTitle)
            .accessibilityHint("\(title)의 촬영 화면을 엽니다")
        } else {
            shootingBadgeSurface(isPreparing: isPreparing)
        }
    }

    private func shootingBadgeSurface(isPreparing: Bool) -> some View {
        // 스피너와 원래 내용의 폭이 달라 뱃지가 들썩이지 않도록 겹쳐 두고 보이는 쪽만 바꾼다.
        ZStack {
            HStack(spacing: RoomCardMetric.badgeContentGap) {
                CHALLAIcon.camera.image(size: .size22, color: CHALLAColor.Static.black)
                Text(shootingBadgeTitle)
                    .challaFont(.body.medium.bold)
                    .foregroundStyle(CHALLAColor.Static.black)
            }
            .opacity(isPreparing ? 0 : 1)
            if isPreparing {
                ProgressView()
                    .tint(CHALLAColor.Static.black)
            }
        }
        .padding(.horizontal, RoomCardMetric.badgeHorizontalPadding)
        .padding(.vertical, RoomCardMetric.badgeVerticalPadding)
        .background {
            RoundedRectangle(cornerRadius: CHALLARadius.large)
                .fill(theme.accent)
        }
    }

    private func waitingBadge(remaining: String) -> some View {
        HStack(spacing: RoomCardMetric.badgeContentGap) {
            CHALLAIcon.clock.image(size: .size22, color: CHALLAColor.Label.neutral)
            Text(remaining)
                .challaFont(.body.medium.bold)
                .foregroundStyle(CHALLAColor.Label.neutral)
                // 초가 줄어들 때마다 숫자 폭이 달라져 뱃지가 들썩이는 것을 막는다.
                .monospacedDigit()
        }
        .padding(.horizontal, RoomCardMetric.badgeHorizontalPadding)
        .padding(.vertical, RoomCardMetric.badgeVerticalPadding)
        .background {
            RoundedRectangle(cornerRadius: CHALLARadius.large)
                .fill(CHALLAColor.Background.level4)
        }
    }

    @ViewBuilder
    private func confirmButton(onConfirm: (() -> Void)?) -> some View {
        if let onConfirm {
            Button(action: onConfirm) {
                confirmButtonSurface
            }
            .buttonStyle(.plain)
            .accessibilityLabel("확인하기")
            .accessibilityHint("\(title) 인화 완료")
        } else {
            confirmButtonSurface
        }
    }

    private var confirmButtonSurface: some View {
        HStack(spacing: RoomCardMetric.badgeContentGap) {
            CHALLAIcon.cameraRoll.image(size: .size22, color: CHALLAColor.Static.black)
            Text("확인하기")
                .challaFont(.body.medium.bold)
                .foregroundStyle(CHALLAColor.Static.black)
        }
        .padding(.horizontal, RoomCardMetric.badgeHorizontalPadding)
        .padding(.vertical, RoomCardMetric.badgeVerticalPadding)
        .background {
            RoundedRectangle(cornerRadius: CHALLARadius.large)
                .fill(theme.accent)
        }
        // 시안 명세 "확인하기 버튼에 테마 컬러로 drop shadow" — 배경과 같은 테마 색을 그림자로 깐다.
        .shadow(color: theme.accent, radius: RoomCardMetric.glowRadius)
    }
}

// MARK: - 스티커 없는 카드

public extension CHALLARoomCard where CoverSticker == EmptyView {

    /// 커버 스티커를 얹지 않는 자리 (목록 카드 대부분).
    init(title: String, memberCount: Int, photo: Image?, variant: CHALLARoomCardVariant) {
        self.init(title: title, memberCount: memberCount, photo: photo, variant: variant) {
            EmptyView()
        }
    }
}

// MARK: - Figma 실측값

private enum RoomCardMetric {
    /// 카드 크기 — 시안 고정. 기기 대응은 목록(부모)이 여백·스크롤로 담당한다.
    static let width: CGFloat = 200
    static let height: CGFloat = 266
    /// 콘텐츠 전방향 패딩.
    static let contentPadding: CGFloat = 20
    /// 제목과 인원 행 사이 간격.
    static let titleMemberGap: CGFloat = 8
    /// person 아이콘과 인원 숫자 사이 간격.
    static let memberIconGap: CGFloat = 2
    /// 뱃지 내부 패딩과 아이콘-숫자 간격 — 세 상태가 같은 값을 쓴다.
    static let badgeHorizontalPadding: CGFloat = 11
    static let badgeVerticalPadding: CGFloat = 8
    static let badgeContentGap: CGFloat = 4
    /// 카드 테두리 두께 (색은 Line.normal — Figma rgba(129,129,129,0.22)와 동일 토큰).
    static let borderWidth: CGFloat = 2
    /// 검정 딤 시작·끝 불투명도 (Figma 0.8 → 0.2).
    static let scrimTopOpacity: Double = 0.8
    static let scrimBottomOpacity: Double = 0.2
    /// 흰색 하이라이트 시작 불투명도(0.2)와 소멸 지점(Figma 76.378%).
    static let highlightOpacity: Double = 0.2
    static let highlightEnd: CGFloat = 0.764
    /// 확인하기 버튼 글로우(색은 테마). Figma drop shadow(0 0 8)의 blur를 radius로 옮긴 시안 육안 근사값 — 디자이너 검수로 확정한다.
    static let glowRadius: CGFloat = 8
}

#Preview {
    // 실사진 로딩은 갤러리(검수앱)에서 확인한다 — 프리뷰는 상태별 배치 확인용 심볼 이미지.
    let sample = Image(systemName: "photo")

    // 카드 두 장을 가로로 놓으면 420pt로 화면 폭을 넘어 잘리므로 세로로 나열한다.
    ScrollView {
        VStack(spacing: 20) {
            CHALLARoomCard(
                title: "친구들과 강릉 여행",
                memberCount: 11,
                photo: sample,
                variant: .shooting(isPreparing: false, onShoot: nil)
            )
            CHALLARoomCard(
                title: "촬영 준비 중",
                memberCount: 4,
                photo: nil,
                variant: .shooting(isPreparing: true, onShoot: {})
            )
            CHALLARoomCard(
                title: "인화 대기",
                memberCount: 5,
                photo: nil,
                variant: .printWaiting(remainingTime: "2:15:32")
            )
            CHALLARoomCard(
                title: "인화 완료",
                memberCount: 5,
                photo: nil,
                variant: .printed(onConfirm: {})
            )
            CHALLARoomCard(
                title: "커버 미리보기",
                memberCount: 12,
                photo: nil,
                variant: .plain
            ) {
                Ellipse()
                    .fill(CHALLAColor.Primary.green.opacity(0.6))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
    }
    .background(CHALLAColor.Background.surface)
}
