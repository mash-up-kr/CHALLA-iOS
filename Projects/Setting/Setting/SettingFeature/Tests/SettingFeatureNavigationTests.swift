@testable import SettingFeature
import ComposableArchitecture
import Foundation
import SettingDomain
import Testing

/// `@MainActor` 밖에 둔다 — `withDependencies`에 넘기는 `@Sendable` 클로저가
/// 액터 경계를 넘어 이 값을 읽기 때문이다.
private enum Fixture {
    static let profile = SettingProfile(
        nickname: "나는야멋쟁이토마토",
        avatarURL: nil
    )
    static let theme = AppTheme.blueberry
}

/// 화면 이동 요청 — 설정은 스택을 갖지 않고 delegate로 App에 요청만 한다.
@MainActor
struct SettingFeatureNavigationTests {

    /// 이미 불러온 뒤의 스토어.
    ///
    /// 테마 시드와 스토어를 같은 저장소 컨텍스트에서 만든다 (`withThemeStorage` 주석 참고).
    private static func loadedStore(theme: AppTheme = Fixture.theme) -> TestStoreOf<SettingFeature> {
        withThemeStorage(seeding: theme) {
            var state = SettingFeature.State()
            state.profile = Fixture.profile
            return TestStore(initialState: state) { SettingFeature() }
        }
    }

    // MARK: - 하위 화면 요청

    @Test("행을 누르면 해당 화면을 delegate로 요청하고 상태는 그대로다")
    func requestsSubScreens() async {
        let cases: [(SettingFeature.Action.ViewAction, SettingFeature.Action.Delegate)] = [
            (.themeRowTapped, .themeRequested),
            (.notificationRowTapped, .notificationRequested),
            (.accountRowTapped, .accountRequested),
            (.editProfileButtonTapped, .editProfileRequested),
            (.backButtonTapped, .backRequested)
        ]
        for (action, delegate) in cases {
            let store = Self.loadedStore()
            await store.send(.view(action))
            await store.receive(\.delegate, delegate)
        }
    }

    // MARK: - 테마 표시값

    @Test("고른 적이 없으면 기본 테마가 보인다")
    func showsDefaultThemeWhenNeverPicked() {
        let store = withThemeStorage {
            TestStore(initialState: SettingFeature.State()) { SettingFeature() }
        }

        #expect(store.state.theme == .default)
        #expect(store.state.themeDisplayName == "레몬에이드")
    }

    @Test("테마 화면에서 고르면 설정 화면 표시값도 함께 바뀐다 — 같은 저장소를 본다")
    func reflectsThemeSelectedInThemeScreen() async {
        let (setting, theme) = withThemeStorage(seeding: .blueberry) {
            (
                TestStore(initialState: SettingFeature.State()) { SettingFeature() },
                TestStore(initialState: ThemeFeature.State()) { ThemeFeature() }
            )
        }

        await theme.send(.view(.themeTapped(.orange))) {
            $0.$selectedTheme.withLock { $0 = .orange }
        }

        // delegate도 저장 이펙트도 없다. 테마 화면이 쓴 값을 설정 화면이 그대로 읽는다.
        #expect(setting.state.themeDisplayName == "오렌지")
    }
}

/// 앱 밖으로 나가는 두 행. `SettingExternalLinks`는 주소가 아직 미확정이라 반드시 주입해서 쓴다.
@MainActor
struct SettingFeatureExternalLinkTests {

    @Test("응원하기 행은 앱스토어 리뷰 주소를 연다")
    func supportRowOpensAppStoreReview() async throws {
        let review = try #require(URL(string: "https://apps.apple.com/app/id0?action=write-review"))
        let opened = LockIsolated<[URL]>([])

        let store = TestStore(initialState: SettingFeature.State()) {
            SettingFeature()
        } withDependencies: {
            $0.settingExternalLinks = SettingExternalLinks(
                appStoreReview: { review },
                feedbackForm: { nil }
            )
            $0.openURL = OpenURLEffect { url in
                opened.withValue { $0.append(url) }
                return true
            }
        }

        await store.send(.view(.supportRowTapped))
        await store.finish()

        #expect(opened.value == [review])
    }

    @Test("피드백 행은 피드백 폼 주소를 연다")
    func feedbackRowOpensForm() async throws {
        let form = try #require(URL(string: "https://forms.gle/challa"))
        let opened = LockIsolated<[URL]>([])

        let store = TestStore(initialState: SettingFeature.State()) {
            SettingFeature()
        } withDependencies: {
            $0.settingExternalLinks = SettingExternalLinks(
                appStoreReview: { nil },
                feedbackForm: { form }
            )
            $0.openURL = OpenURLEffect { url in
                opened.withValue { $0.append(url) }
                return true
            }
        }

        await store.send(.view(.feedbackRowTapped))
        await store.finish()

        #expect(opened.value == [form])
    }

    @Test(
        "주소가 아직 없으면 아무 것도 열지 않는다 — 눌러도 조용하다",
        arguments: [
            SettingFeature.Action.ViewAction.supportRowTapped,
            .feedbackRowTapped
        ]
    )
    func doesNothingWithoutURL(action: SettingFeature.Action.ViewAction) async {
        let store = TestStore(initialState: SettingFeature.State()) {
            SettingFeature()
        } withDependencies: {
            $0.settingExternalLinks = SettingExternalLinks(
                appStoreReview: { nil },
                feedbackForm: { nil }
            )
            $0.openURL = OpenURLEffect { _ in
                Issue.record("주소가 없으면 열기를 시도하면 안 된다")
                return false
            }
        }

        await store.send(.view(action))
        await store.finish()
    }
}
