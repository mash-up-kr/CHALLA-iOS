import CHALLADesignSystem
import ComposableArchitecture
import LoginFeature
import ProfileSetupFeature
import SettingDomain
import SwiftUI

/// 앱 최상위 View. `AppFeature.State`에 따라 보여줄 화면을 고른다.
///
/// 여기서 바뀌는 것은 돌아갈 일 없는 큰 흐름(스플래시 → 로그인 → 프로필 설정 → 메인)뿐이라 페이드로 교체한다.
/// 로그인 뒤 화면 사이의 이동은 `MainView`의 `NavigationStack`과 카메라 `fullScreenCover`가 맡는다.
public struct AppView: View {

    @Bindable private var store: StoreOf<AppFeature>

    /// 사용자가 고른 테마. 앱에서 여기서만 읽어 Environment로 내려보낸다.
    /// 설정 화면이 값을 바꾸면 같은 저장소를 보고 있어 화면 전체가 함께 다시 그려진다.
    ///
    /// `CHALLAApp`이 아니라 이 뷰가 읽는다 — `App`의 저장 프로퍼티는 `init` 본문보다 먼저
    /// 초기화돼서, 거기 두면 `prepareDependencies`가 깔리기 전에 저장소를 구독한다.
    @SharedReader(.appTheme) private var theme: AppTheme

    public init(store: StoreOf<AppFeature>) {
        self.store = store
    }

    public var body: some View {
        ZStack {
            currentScreen
                .transition(.opacity)
        }
        .environment(\.challaTheme, CHALLATheme(accent: theme.themeColor))
        // `.animation(_:value:)`는 전환(뷰 삽입·제거)에 적용되지 않아 트랜잭션을 직접 덮어쓴다.
        .transaction(value: store.screenID) { transaction in
            transaction.animation = .smooth(duration: 0.25)
        }
        // 이 알럿에는 "닫힘" 상태가 없다. 표시 여부가 화면 상태에서 100% 파생되므로
        // `@Presents`(optional 저장)는 파생값 저장 금지 원칙에 어긋나 `.constant` 바인딩을 쓴다.
        .alert(
            Text(ForceUpdateCopy.title),
            isPresented: .constant(store.screenID == .forceUpdate),
            actions: {
                Button(ForceUpdateCopy.confirm) { store.send(.forceUpdateConfirmTapped) }
            },
            message: { Text(ForceUpdateCopy.message) }
        )
        .task { store.send(.task) }
        // 네비게이션 없이 뷰를 갈아끼우므로 VoiceOver는 화면이 바뀐 걸 스스로 알지 못한다.
        .onChange(of: store.screenID) {
            AccessibilityNotification.ScreenChanged().post()
        }
    }

    private var currentScreen: some View {
        Group {
            switch store.state {
            case .launching:
                SplashView()

            case .login:
                if let loginStore = store.scope(state: \.login, action: \.login) {
                    LoginView(store: loginStore)
                }

            case .profileSetup:
                if let profileStore = store.scope(state: \.profileSetup, action: \.profileSetup) {
                    ProfileSetupView(store: profileStore)
                }

            case .main:
                if let mainStore = store.scope(state: \.main, action: \.main) {
                    MainView(store: mainStore)
                }

            case .forceUpdate:
                // 알럿 뒤 배경. 강제 업데이트는 실행 직후 판정이라 스플래시가 그대로 남는 게 자연스럽다.
                SplashView()
            }
        }
    }
}

// TODO: 임의 작성 문구 — 기획 확정 시 교체할 것.
private enum ForceUpdateCopy {
    static let title = "업데이트가 필요해요"
    static let message = "지금 버전에서는 서비스를 이용할 수 없어요.\nApp Store에서 최신 버전으로 업데이트해 주세요."
    static let confirm = "업데이트하러 가기"
}
