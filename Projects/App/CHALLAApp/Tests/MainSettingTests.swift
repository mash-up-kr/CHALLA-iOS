@testable import CHALLAApp
import ComposableArchitecture
import Foundation
import ProfileSetupFeature
import RoomDomain
import SettingDomain
import SettingFeature
import Testing
import UserDomain

/// `@MainActor` 밖에 둔다 — `withDependencies`에 넘기는 `@Sendable` 클로저가 액터 경계를 넘어 읽는다.
private enum SettingFixture {
    static let profile = UserProfile(
        id: 1,
        nickname: "찰나",
        imageURL: URL(string: "https://cdn.example.com/me.jpg")
    )
    static let renamedProfile = UserProfile(
        id: 1,
        nickname: "새이름",
        imageURL: URL(string: "https://cdn.example.com/new.jpg")
    )
    static let settingProfile = SettingProfile(nickname: "찰나", avatarURL: profile.imageURL)

    @MainActor
    static func store(initialState: MainFeature.State) -> TestStoreOf<MainFeature> {
        TestStore(initialState: initialState) {
            MainFeature()
        } withDependencies: {
            $0.continuousClock = TestClock()
            $0.defaultAppStorage = .inMemory
        }
    }

    /// 홈 위에 설정(0)이 쌓인 상태. `profile`을 주면 설정이 프로필을 불러온 뒤다.
    static func stateWithSetting(profile: SettingProfile? = settingProfile) -> MainFeature.State {
        var state = MainFeature.State(profile: Self.profile)
        var setting = SettingFeature.State()
        setting.profile = profile
        state.path.append(.setting(setting))
        return state
    }
}

/// 설정 흐름 — 홈 → 설정 → 테마·알림·계정 관리 / 프로필 편집이 한 스택에 쌓이고 빠지는가.
@MainActor
@Suite("MainFeature 설정 흐름")
struct MainSettingTests {

    // MARK: - 설정 열기·닫기

    @Test("홈에서 설정을 누르면 설정을 홈 위에 쌓는다")
    func pushesSettingFromHome() async {
        let store = SettingFixture.store(initialState: MainFeature.State(profile: SettingFixture.profile))

        await store.send(.home(.delegate(.settingsTapped))) {
            $0.path.append(.setting(SettingFeature.State()))
        }
    }

    @Test("설정에서 뒤로가면 빼고 홈은 그대로 남는다")
    func popsSetting() async {
        var initial = SettingFixture.stateWithSetting()
        initial.home.cards = [RoomCard.previewShooting]
        let store = SettingFixture.store(initialState: initial)

        await store.send(.path(.element(id: 0, action: .setting(.delegate(.backRequested))))) {
            $0.path.removeAll()
        }
        #expect(store.state.home.cards == [RoomCard.previewShooting])
    }

    // MARK: - 하위 화면

    @Test("테마·알림 요청은 같은 스택에 쌓는다")
    func pushesThemeAndNotification() async {
        let store = SettingFixture.store(initialState: SettingFixture.stateWithSetting())

        await store.send(.path(.element(id: 0, action: .setting(.delegate(.themeRequested))))) {
            $0.path.append(.theme(ThemeFeature.State()))
        }
        await store.send(.path(.element(id: 0, action: .setting(.delegate(.notificationRequested))))) {
            $0.path.append(.notification(NotificationSettingFeature.State()))
        }
    }

    @Test("계정 관리는 설정이 불러 둔 프로필을 넘겨받아 쌓인다")
    func pushesAccountWithSettingProfile() async {
        let store = SettingFixture.store(initialState: SettingFixture.stateWithSetting())

        await store.send(.path(.element(id: 0, action: .setting(.delegate(.accountRequested))))) {
            $0.path.append(.account(AccountFeature.State(profile: SettingFixture.settingProfile)))
        }
    }

    @Test("조회가 끝나기 전에 계정 관리로 들어가도 늦게 도착한 프로필이 채워진다")
    func fillsAccountProfileWhenLoadedLate() async {
        var initial = SettingFixture.stateWithSetting(profile: nil)
        initial.path.append(.account(AccountFeature.State(profile: nil)))
        let store = SettingFixture.store(initialState: initial)

        await store.send(.path(.element(id: 0, action: .setting(.profileResponse(.success(SettingFixture.settingProfile)))))) {
            $0.path[id: 0, case: \.setting]?.profile = SettingFixture.settingProfile
            $0.path[id: 1, case: \.account]?.profile = SettingFixture.settingProfile
        }
    }

    // MARK: - 프로필 편집

    @Test("편집 요청은 지금 프로필을 채운 편집 화면을 쌓는다")
    func pushesProfileEditWithSeededValues() async {
        let store = SettingFixture.store(initialState: SettingFixture.stateWithSetting())

        await store.send(.path(.element(id: 0, action: .setting(.delegate(.editProfileRequested))))) {
            $0.path.append(.profileEdit(ProfileSetupFeature.State(
                mode: .edit,
                nickname: "찰나",
                remoteImageURL: SettingFixture.profile.imageURL
            )))
        }
    }

    @Test("편집을 저장하면 홈 인사말과 설정 헤더에 반영하고 닫는다 — 다시 조회하지 않는다")
    func reflectsEditedProfile() async {
        var initial = SettingFixture.stateWithSetting()
        initial.path.append(.profileEdit(ProfileSetupFeature.State(mode: .edit, nickname: "찰나")))
        let store = SettingFixture.store(initialState: initial)

        await store.send(.path(.element(id: 1, action: .profileEdit(.delegate(.editCompleted(SettingFixture.renamedProfile)))))) {
            $0.profile = SettingFixture.renamedProfile
            $0.home.nickname = "새이름"
            $0.home.profileImageURL = SettingFixture.renamedProfile.imageURL
            $0.path[id: 0, case: \.setting]?.profile = SettingProfile(
                nickname: "새이름",
                avatarURL: SettingFixture.renamedProfile.imageURL
            )
            $0.path.pop(from: 1)
        }
    }

    @Test("편집에서 뒤로가면 변경을 반영하지 않고 설정으로 돌아간다")
    func discardsEditOnCancel() async {
        var initial = SettingFixture.stateWithSetting()
        initial.path.append(.profileEdit(ProfileSetupFeature.State(mode: .edit, nickname: "저장 안 된 이름")))
        let store = SettingFixture.store(initialState: initial)

        await store.send(.path(.element(id: 1, action: .profileEdit(.delegate(.cancelled))))) {
            $0.path.pop(from: 1)
        }
        #expect(store.state.profile == SettingFixture.profile)
    }

    // MARK: - 로그아웃·탈퇴

    @Test("로그아웃·탈퇴가 끝나면 스택을 비우고 메인 밖에 알린다")
    func clearsStackAndDelegatesOnAccountEnd() async throws {
        let cases: [(AccountFeature.Action.Delegate, MainFeature.Action.Delegate)] = [
            (.signedOut, .signedOut),
            (.accountDeleted, .accountDeleted)
        ]
        for (accountDelegate, mainDelegate) in cases {
            var initial = SettingFixture.stateWithSetting()
            initial.path.append(.account(AccountFeature.State(profile: SettingFixture.settingProfile)))
            let store = SettingFixture.store(initialState: initial)
            // 반복마다 id 생성기가 이어서 발급하므로 고정 숫자 대신 읽어서 쓴다.
            let accountID = try #require(store.state.path.ids.last)

            await store.send(.path(.element(id: accountID, action: .account(.delegate(accountDelegate))))) {
                $0.path.removeAll()
            }
            await store.receive(\.delegate, mainDelegate)
        }
    }
}
