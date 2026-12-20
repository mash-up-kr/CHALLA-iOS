import ComposableArchitecture
import Foundation
import LoginFeature
import ProfileSetupFeature
import UserDomain

// MARK: - 스플래시 게이트

extension AppFeature {

    /// 스플래시 최소 노출 시간. 그 전에 준비가 끝나도 이 시간까지는 스플래시를 유지한다 (#98).
    static let splashMinimumHold: Duration = .seconds(2)

    /// 스플래시에서 다음 화면으로 나간다 — 최소 노출이 끝나기 전이면 목적지를 맡아 두고 화면은 유지한다.
    /// 스플래시가 아닌 화면에서 부르면 아무것도 하지 않는다.
    func leaveSplash(for destination: SplashDestination, _ state: inout State) {
        guard case var .launching(splash) = state else { return }
        // 강제 업데이트가 먼저 잡혔으면 늦게 온 응답이 덮지 못한다.
        guard splash.pendingDestination?.isForceUpdate != true else { return }
        if splash.isMinimumHoldElapsed {
            state = Self.resolvedState(for: destination)
        } else {
            splash.pendingDestination = destination
            state = .launching(splash)
        }
    }

    static func resolvedState(for destination: SplashDestination) -> State {
        switch destination {
        case let .forceUpdate(storeURL):
            return .forceUpdate(storeURL: storeURL)
        case .login:
            return .login(LoginFeature.State())
        case .profileSetup:
            return .profileSetup(ProfileSetupFeature.State())
        case let .main(profile):
            return .main(MainFeature.State(profile: profile))
        }
    }

    func holdSplash() -> Effect<Action> {
        .run { [clock] send in
            try await clock.sleep(for: Self.splashMinimumHold)
            await send(.splashMinimumHoldFinished)
        }
        .cancellable(id: CancelID.splashHold, cancelInFlight: true)
    }
}

// MARK: - SplashScreen

public extension AppFeature {

    /// 스플래시(`launching`) 화면 State — 최소 노출 시간을 지키기 위한 게이트.
    ///
    /// 노출이 끝나기 전에 다음 화면이 정해지면 목적지를 맡아 두고,
    /// `splashMinimumHoldFinished`가 오는 순간 그 화면으로 전이한다.
    @ObservableState
    struct SplashScreen: Equatable {
        /// 최소 노출이 이미 끝났는지. 로그인 직후 재진입처럼 다시 오래 보일 필요가 없으면 true로 시작한다.
        public var isMinimumHoldElapsed: Bool
        /// 최소 노출 중에 도착한 다음 화면.
        public var pendingDestination: SplashDestination?

        public init(
            isMinimumHoldElapsed: Bool = false,
            pendingDestination: SplashDestination? = nil
        ) {
            self.isMinimumHoldElapsed = isMinimumHoldElapsed
            self.pendingDestination = pendingDestination
        }
    }

    /// 스플래시가 끝난 뒤 이동할 화면. 화면 State는 실제로 전이하는 순간에 만든다.
    enum SplashDestination: Equatable {
        case forceUpdate(storeURL: URL?)
        case login
        case profileSetup
        case main(UserProfile)

        var isForceUpdate: Bool {
            if case .forceUpdate = self {
                return true
            }
            return false
        }
    }
}
