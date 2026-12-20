@testable import CHALLAApp
import AppDomain
import AuthDomain
import ComposableArchitecture
import Foundation
import NotificationDomain
import ProfileSetupFeature
import RoomDomain
import Testing
import UserDomain

/// `@MainActor` 밖에 둔다 — `withDependencies`에 넘기는 `@Sendable` 클로저가 액터 경계를 넘어 읽는다.
private enum Fixture {
    static let profile = UserProfile(
        id: 1,
        nickname: "찰나",
        imageURL: URL(string: "https://cdn.example.com/me.jpg")
    )
    static let renamedProfile = UserProfile(id: 1, nickname: "새이름", imageURL: profile.imageURL)
    static let pushToken = "fcm-token"
    static let appStore = URL(string: "https://apps.apple.com/kr/app/id0000000000")
}

/// 로그인 성공 뒤 토큰 등록이 걸리는지만 본다.
private actor SpyPushTokenRepository: PushTokenRepository {

    private(set) var registered: [String] = []

    func register(token: String) async throws {
        registered.append(token)
    }

    func unregister(token _: String) async throws {}

    #if DEBUG
        func sendTestPush(title _: String, body _: String) async throws -> Int {
            0
        }
    #endif
}

/// 앱 루트의 큰 흐름 — 스플래시·로그인·메인 사이의 전이. 메인 안에서 쌓고 빼는 것은 `MainFeatureTests`가 본다.
@MainActor
@Suite("AppFeature — 화면 전이")
struct AppFeatureTests {

    /// 시계를 주입하지 않으면 프로필 재시도 대기가 `UnimplementedClock`에 걸려
    /// 이펙트 안에서 이슈가 기록되고, 병렬 실행에서 엉뚱한 테스트의 실패로 잡힌다.
    /// `TestClock`은 시간이 저절로 흐르지 않아 의도치 않은 재시도도 막는다.
    private static func store(
        initialState: AppFeature.State,
        withDependencies updates: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<AppFeature> {
        TestStore(initialState: initialState) {
            AppFeature()
        } withDependencies: {
            $0.continuousClock = TestClock()
            updates(&$0)
        }
    }

    // MARK: - 앱 진입 분기

    @Test("저장된 세션이 있으면 스플래시 동안 프로필을 조회하고, 최소 노출이 끝나면 메인(홈)으로 간다")
    func autoLoginWithStoredSession() async {
        let channel = SessionExpirationChannel()
        let clock = TestClock()
        let store = TestStore(initialState: AppFeature.State.launching(.init())) {
            AppFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.checkAppUpdateUseCase.run = { .notRequired }
            $0.restoreSessionUseCase = RestoreSessionUseCase(run: { .restored })
            $0.fetchMyProfileUseCase = FetchMyProfileUseCase(run: { Fixture.profile })
            $0.sessionExpirationChannel = channel
        }

        await store.send(.task)
        await store.receive(\.updateCheckResponse, .notRequired)
        await store.receive(\.sessionRestored, .restored)
        // 프로필이 2초보다 먼저 준비돼도 스플래시가 유지되고 목적지만 맡아 둔다.
        await store.receive(\.profileResponse.success, Fixture.profile) {
            $0 = .launching(.init(pendingDestination: .main(Fixture.profile)))
        }

        await clock.advance(by: AppFeature.splashMinimumHold)
        await store.receive(\.splashMinimumHoldFinished) {
            $0 = .main(MainFeature.State(profile: Fixture.profile))
        }

        channel.finish()
        await store.finish()
    }

    @Test("저장된 세션이 없으면 요청을 보내지 않고 스플래시가 끝난 뒤 로그인 화면으로 간다")
    func showsLoginWithoutStoredSession() async {
        let channel = SessionExpirationChannel()
        let clock = TestClock()
        let profileRequested = LockIsolated(false)
        let store = TestStore(initialState: AppFeature.State.launching(.init())) {
            AppFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.checkAppUpdateUseCase.run = { .notRequired }
            $0.restoreSessionUseCase = RestoreSessionUseCase(run: { .signedOut })
            $0.fetchMyProfileUseCase = FetchMyProfileUseCase(run: {
                profileRequested.setValue(true)
                return Fixture.profile
            })
            $0.sessionExpirationChannel = channel
        }

        await store.send(.task)
        await store.receive(\.updateCheckResponse, .notRequired)
        await store.receive(\.sessionRestored, .signedOut) {
            $0 = .launching(.init(pendingDestination: .login))
        }

        await clock.advance(by: AppFeature.splashMinimumHold)
        await store.receive(\.splashMinimumHoldFinished) {
            $0 = .login(.init())
        }

        channel.finish()
        await store.finish()
        #expect(profileRequested.value == false)
    }

    @Test("토큰 갱신이 최종 실패하면 어느 화면에 있든 로그인으로 되돌린다")
    func resetsToLoginOnSessionExpiration() async {
        let store = Self.store(initialState: .main(MainFeature.State(profile: Fixture.profile)))

        await store.send(.sessionExpired) {
            $0 = .login(.init())
        }
    }

    @Test("이미 로그인 화면이면 세션 만료 알림을 무시한다 (입력 중인 상태를 날리지 않는다)")
    func ignoresSessionExpirationOnLogin() async {
        let store = Self.store(initialState: .login(.init()))

        await store.send(.sessionExpired)
    }

    @Test("최소 노출이 끝난 뒤 프로필이 오면 붙잡지 않고 곧바로 메인으로 간다")
    func entersMainWhenProfileCompleted() async {
        let store = Self.store(initialState: .launching(.init(isMinimumHoldElapsed: true)))

        await store.send(.profileResponse(.success(Fixture.profile))) {
            $0 = .main(MainFeature.State(profile: Fixture.profile))
        }
    }

    @Test("닉네임이 없으면 프로필 설정으로 보낸다")
    func entersProfileSetupWhenNicknameMissing() async {
        let incomplete = UserProfile(id: 1)
        let store = Self.store(initialState: .launching(.init(isMinimumHoldElapsed: true)))

        await store.send(.profileResponse(.success(incomplete))) {
            $0 = .profileSetup(.init())
        }
    }

    @Test(
        "조회에 실패하면 로그인 화면으로 되돌린다",
        arguments: [UserError.unauthorized, .network, .unknown]
    )
    func resetsToLoginOnProfileFailure(error: UserError) async {
        let store = Self.store(initialState: .launching(.init(isMinimumHoldElapsed: true)))

        await store.send(.profileResponse(.failure(error))) {
            $0 = .login(.init())
        }
    }

    @Test("로그인에 성공하면 프로필을 다시 조회하고 푸시 토큰을 재등록한다")
    func refetchesProfileAfterLogin() async {
        let repository = SpyPushTokenRepository()
        let synchronizer = PushTokenSynchronizer(
            repository: repository,
            isServiceNotificationEnabled: { true },
            currentToken: { Fixture.pushToken }
        )
        let store = TestStore(initialState: AppFeature.State.login(.init())) {
            AppFeature()
        } withDependencies: {
            $0.fetchMyProfileUseCase = FetchMyProfileUseCase(run: { Fixture.profile })
            $0.pushTokenSynchronizer = synchronizer
        }

        // 로그인 직후 재진입은 최소 노출을 다시 적용하지 않는다 — 프로필이 오면 바로 메인으로 간다.
        await store.send(.login(.delegate(.loginSucceeded))) {
            $0 = .launching(.init(isMinimumHoldElapsed: true))
        }
        await store.receive(\.profileResponse.success, Fixture.profile) {
            $0 = .main(MainFeature.State(profile: Fixture.profile))
        }
        await store.finish()

        #expect(await repository.registered == [Fixture.pushToken])
    }

    // MARK: - 로그아웃·탈퇴

    @Test("메인이 로그아웃·탈퇴를 알리면 로그인 화면으로 되돌린다")
    func resetsToLoginWhenMainLeavesAccount() async {
        for delegate in [MainFeature.Action.Delegate.signedOut, .accountDeleted] {
            let store = Self.store(initialState: .main(MainFeature.State(profile: Fixture.profile)))

            await store.send(.main(.delegate(delegate))) {
                $0 = .login(.init())
            }
        }
    }

    // MARK: - 화면 식별자

    @Test("화면들이 screenID로 구분된다 — VoiceOver 화면 전환 알림에 쓴다")
    func screenIDCoversScreens() {
        let main = AppFeature.State.main(MainFeature.State(profile: Fixture.profile))

        #expect(main.screenID == .main)
        #expect(AppFeature.State.login(.init()).screenID == .login)
        #expect(AppFeature.State.forceUpdate(storeURL: nil).screenID == .forceUpdate)
    }
}
