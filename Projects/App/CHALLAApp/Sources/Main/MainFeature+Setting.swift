import ComposableArchitecture
import ProfileSetupFeature
import SettingDomain
import SettingFeature
import UserDomain

// 설정 흐름 — 홈 → 설정 → 테마·알림·계정 관리 / 프로필 편집.
//
// 설정은 하위 화면을 직접 띄우지 않고 delegate로 요청한다. 같은 스택에 쌓는 것은 여기서 한다.
// 테마·알림·계정 관리는 뒤로가기를 `dismiss()`로 처리해 스스로 스택에서 빠지므로 여기서 다루지 않는다.

extension MainFeature {

    var settingRules: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {

            // MARK: - 홈 → 설정

            case .home(.delegate(.settingsTapped)):
                state.path.append(.setting(SettingFeature.State()))
                return .none

            // MARK: - 설정에서

            case let .path(.element(id: id, action: .setting(.delegate(.backRequested)))):
                state.path.pop(from: id)
                return .none

            case .path(.element(id: _, action: .setting(.delegate(.themeRequested)))):
                state.path.append(.theme(ThemeFeature.State()))
                return .none

            case .path(.element(id: _, action: .setting(.delegate(.notificationRequested)))):
                state.path.append(.notification(NotificationSettingFeature.State()))
                return .none

            // 계정 관리는 프로필을 스스로 조회하지 않는다. 설정이 불러 둔 값을 넘긴다.
            case let .path(.element(id: id, action: .setting(.delegate(.accountRequested)))):
                guard case let .setting(setting) = state.path[id: id] else { return .none }
                state.path.append(.account(AccountFeature.State(profile: setting.profile)))
                return .none

            // 조회가 끝나기 전에 계정 관리로 들어갔으면, 늦게 도착한 프로필을 그 화면에도 채운다.
            case let .path(.element(id: _, action: .setting(.profileResponse(.success(profile))))):
                state.fillAccountProfile(profile)
                return .none

            case .path(.element(id: _, action: .setting(.delegate(.editProfileRequested)))):
                state.path.append(.profileEdit(ProfileSetupFeature.State(
                    mode: .edit,
                    nickname: state.profile.nickname ?? "",
                    remoteImageURL: state.profile.imageURL
                )))
                return .none

            // MARK: - 프로필 편집에서

            // 저장된 프로필을 홈 인사말과 스택 아래 설정 헤더에 반영한 뒤 닫는다.
            case let .path(.element(id: id, action: .profileEdit(.delegate(.editCompleted(profile))))):
                state.updateProfile(profile)
                state.path.pop(from: id)
                return .none

            // 스와이프로 닫아도 결과가 같다 — 편집 중 변경은 버린다.
            case let .path(.element(id: id, action: .profileEdit(.delegate(.cancelled)))):
                state.path.pop(from: id)
                return .none

            // MARK: - 계정 관리에서

            // 로그인 화면으로 돌아간다. 끝난 계정의 화면이 남지 않게 스택을 먼저 비운다.
            case .path(.element(id: _, action: .account(.delegate(.signedOut)))):
                state.path.removeAll()
                return .send(.delegate(.signedOut))

            case .path(.element(id: _, action: .account(.delegate(.accountDeleted)))):
                state.path.removeAll()
                return .send(.delegate(.accountDeleted))

            default:
                return .none
            }
        }
    }
}

// MARK: - 프로필 반영

extension MainFeature.State {

    /// 편집한 프로필을 들고 있는 곳(메인 · 홈 인사말 · 스택 안 설정 헤더)에 한 번에 넣는다.
    /// 서버가 저장한 값이 실려 오므로 다시 조회하지 않는다.
    mutating func updateProfile(_ profile: UserProfile) {
        self.profile = profile
        home.nickname = profile.nickname ?? ""
        home.profileImageURL = profile.imageURL
        let settingProfile = SettingProfile(nickname: profile.nickname ?? "", avatarURL: profile.imageURL)
        for id in path.ids {
            guard case var .setting(setting) = path[id: id] else { continue }
            setting.profile = settingProfile
            path[id: id] = .setting(setting)
        }
    }

    /// 프로필 없이 열린 계정 관리 화면에 프로필을 채운다.
    mutating func fillAccountProfile(_ profile: SettingProfile) {
        for id in path.ids {
            guard case var .account(account) = path[id: id], account.profile == nil else { continue }
            account.profile = profile
            path[id: id] = .account(account)
        }
    }
}
