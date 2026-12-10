import ComposableArchitecture
import SwiftUI

/// `RootView`의 overlay와 카메라 cover 안(`MainView`)에서 함께 씀
struct JoinToastOverlay: View {

    let store: StoreOf<RootFeature>

    var body: some View {
        ZStack {
            if let joined = store.joinToast {
                Button {
                    store.send(.toastTapped)
                } label: {
                    RoomJoinToastView(joined: joined)
                }
                .buttonStyle(.plain)
                .padding(.top, Metric.topInset)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: Metric.animationDuration), value: store.joinToast)
    }
}

extension EnvironmentValues {
    /// fullScreenCover 안에서 루트 토스트를 다시 그릴 때 꺼내 씀
    @Entry var joinToastStore: StoreOf<RootFeature>?
}

private enum Metric {
    /// 상태 표시줄 아래 여백. TODO: 시안 대조 전 임시값.
    static let topInset: CGFloat = 8
    static let animationDuration: TimeInterval = 0.25
}
