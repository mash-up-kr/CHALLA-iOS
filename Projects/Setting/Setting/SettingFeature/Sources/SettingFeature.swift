import ComposableArchitecture
import Foundation
import SettingDomain

/// 설정 화면의 TCA Feature.
///
/// 화면 진입 시 프로필(원격)을 불러와 보여준다.
/// 하위 화면(테마·알림·계정 관리)은 직접 띄우지 않고 `delegate`로 요청한다 —
/// App의 `MainFeature`가 같은 스택에 쌓는다 (스택 안에 스택을 두지 않는다).
///
/// 테마는 읽지도 저장하지도 않는다. `@Shared(.appTheme)`가 저장소를 직접 읽어서
/// 표시할 값이 항상 있고, 하위 화면이 바꾼 값도 그대로 보인다.
@Reducer
public struct SettingFeature {

    // MARK: - State

    @ObservableState
    public struct State: Equatable {

        /// 아직 불러오지 못했으면 `nil` — 헤더 자리를 비워 둔다.
        public var profile: SettingProfile?

        /// 사용자가 고른 테마. 저장소를 직접 읽어서 불러오는 단계가 없고,
        /// 테마 화면에서 고른 값도 바로 반영된다.
        @Shared(.appTheme) public var theme: AppTheme

        /// 프로필 조회 중. 테마는 로딩 표시가 필요 없다.
        public var isLoading = false

        @Presents public var alert: AlertState<Action.Alert>?

        /// 테마 행에 표시할 값.
        public var themeDisplayName: String {
            theme.displayName
        }

        public init() {}
    }

    // MARK: - Action

    public enum Action: ViewAction, Sendable {

        /// UI에서만 트리거되는 액션 (`@ViewAction` 뷰가 `send(...)`로 호출).
        public enum ViewAction: Sendable {
            case onAppear
            case editProfileButtonTapped
            case themeRowTapped
            case notificationRowTapped
            case accountRowTapped
            case supportRowTapped
            case feedbackRowTapped
            case backButtonTapped
        }

        case view(ViewAction)

        /// 화면 이동 요청. 하위 화면도 App이 같은 스택에 쌓는다.
        @CasePathable
        public enum Delegate: Equatable, Sendable {
            /// 프로필 편집 화면 — 별도 Feature 모듈(ProfileSetupFeature)이라 App이 띄운다 (규칙 3).
            case editProfileRequested
            case themeRequested
            case notificationRequested
            /// 계정 관리. 화면에 그릴 프로필은 App이 이 화면의 `profile`에서 꺼내 넘긴다.
            case accountRequested
            case backRequested
        }

        case delegate(Delegate)

        /// 내부 — 프로필 조회 결과 (실패 경로가 있어 `Result`).
        case profileResponse(Result<SettingProfile, SettingError>)

        /// 얼럿 (확인 버튼만 — 추가 액션이 없어 빈 enum).
        public enum Alert: Equatable, Sendable {}
        case alert(PresentationAction<Alert>)
    }

    // MARK: - Initialization

    public init() {}

    // MARK: - Dependencies

    @Dependency(\.loadProfileUseCase) var loadProfileUseCase
    @Dependency(\.settingExternalLinks) var externalLinks
    @Dependency(\.openURL) var openURL

    // MARK: - Reducer

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .view(.onAppear):
                // 이미 불러왔으면 다시 부르지 않는다 — 하위 화면에서 돌아올 때마다 깜빡이지 않게.
                guard state.profile == nil, !state.isLoading else { return .none }
                state.isLoading = true
                // 테마는 여기서 읽지 않는다. `@Shared`가 저장소를 직접 읽어 이미 값이 있다.
                return .run { [loadProfileUseCase] send in
                    await send(.profileResponse(Result {
                        try await loadProfileUseCase.run()
                    }.mapToSettingError()))
                }
                .cancellable(id: CancelID.load, cancelInFlight: true)

            case let .profileResponse(.success(profile)):
                state.isLoading = false
                state.profile = profile
                return .none

            case let .profileResponse(.failure(error)):
                state.isLoading = false
                // TODO: 얼럿 제목·버튼 문구는 임의 작성본 — 추후 기획 정책 확정 시 교체할 것.
                state.alert = AlertState {
                    TextState("프로필을 불러오지 못했어요")
                } actions: {
                    ButtonState(role: .cancel) { TextState("확인") }
                } message: {
                    TextState(error.userMessage)
                }
                return .none

            // MARK: - 하위 화면 요청

            case .view(.themeRowTapped):
                return .send(.delegate(.themeRequested))

            case .view(.notificationRowTapped):
                return .send(.delegate(.notificationRequested))

            case .view(.accountRowTapped):
                return .send(.delegate(.accountRequested))

            // MARK: - 앱 밖으로

            case .view(.supportRowTapped):
                return open(externalLinks.appStoreReview())

            case .view(.feedbackRowTapped):
                return open(externalLinks.feedbackForm())

            // MARK: - App에 위임

            case .view(.editProfileButtonTapped):
                return .send(.delegate(.editProfileRequested))

            case .view(.backButtonTapped):
                return .send(.delegate(.backRequested))

            case .delegate, .alert:
                return .none
            }
        }
        .ifLet(\.$alert, action: \.alert)
    }

    // MARK: - Effects

    /// 앱 밖 링크를 연다. 주소가 없거나(`SettingExternalLinks` 미확정) 열지 못해도 알리지 않는다 —
    /// 시안에 실패 문구가 없다.
    private func open(_ url: URL?) -> Effect<Action> {
        guard let url else { return .none }
        return .run { [openURL] _ in
            await openURL(url)
        }
    }

    private enum CancelID { case load }
}
