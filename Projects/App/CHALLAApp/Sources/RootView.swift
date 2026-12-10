import ComposableArchitecture
import SwiftUI

/// 앱 최상위 View. 화면(`AppView`) 위에 화면과 무관한 것을 얹는다.
///
/// 지금 얹는 것은 방 참여 토스트 하나다 — 어느 화면에 있든 떠야 해서 여기가 자리다.
public struct RootView: View {

    private let store: StoreOf<RootFeature>

    public init(store: StoreOf<RootFeature>) {
        self.store = store
    }

    public var body: some View {
        AppView(store: store.scope(state: \.app, action: \.app))
            .overlay(alignment: .top) {
                // 카메라 cover가 이 overlay를 가려 cover 안의 토스트가 대신 뜸 — 둘 다 그리면 VoiceOver 안내가 겹침
                if !store.isCameraPresented {
                    JoinToastOverlay(store: store)
                }
            }
            .environment(\.joinToastStore, store)
    }
}
