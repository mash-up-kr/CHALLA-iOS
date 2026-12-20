import ComposableArchitecture
import SettingFeature
import SwiftUI

/// 데모앱의 스택. 실배포앱에서는 `MainFeature`가 하는 일을 데모 범위에서만 한다.
///
/// 설정은 하위 화면을 delegate로 요청하기만 하므로, 데모에서도 누군가 받아서 쌓아 줘야 화면이 이어진다.
@Reducer
struct SettingDemoFeature {

    @Reducer
    enum Path {
        case theme(ThemeFeature)
        case notification(NotificationSettingFeature)
        case account(AccountFeature)
    }

    @ObservableState
    struct State: Equatable {
        var setting = SettingFeature.State()
        var path = StackState<Path.State>()
    }

    enum Action {
        case setting(SettingFeature.Action)
        case path(StackActionOf<Path>)
    }

    var body: some ReducerOf<Self> {
        Scope(state: \.setting, action: \.setting) {
            SettingFeature()
        }
        Reduce { state, action in
            switch action {
            case .setting(.delegate(.themeRequested)):
                state.path.append(.theme(ThemeFeature.State()))
                return .none

            case .setting(.delegate(.notificationRequested)):
                state.path.append(.notification(NotificationSettingFeature.State()))
                return .none

            case .setting(.delegate(.accountRequested)):
                state.path.append(.account(AccountFeature.State(profile: state.setting.profile)))
                return .none

            // 데모에는 로그인 화면이 없다. 계정이 끝나면 설정으로 돌아온다.
            case .path(.element(id: _, action: .account(.delegate))):
                state.path.removeAll()
                return .none

            case .setting, .path:
                return .none
            }
        }
        .forEach(\.path, action: \.path)
    }
}

extension SettingDemoFeature.Path.State: Equatable {}

struct SettingDemoView: View {

    @Bindable var store: StoreOf<SettingDemoFeature>

    var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            SettingView(store: store.scope(state: \.setting, action: \.setting))
                .toolbar(.hidden, for: .navigationBar)
        } destination: { pathStore in
            Group {
                switch pathStore.case {
                case let .theme(store):
                    ThemeView(store: store)
                case let .notification(store):
                    NotificationSettingView(store: store)
                case let .account(store):
                    AccountView(store: store)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
