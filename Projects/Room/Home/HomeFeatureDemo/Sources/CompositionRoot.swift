import ComposableArchitecture
import PhotoDomain
import RoomDomain
import RoomTesting

/// 의존성 조립 지점 — 데모 앱에서 유일하게 Domain 인터페이스의 구현체를 고르는 곳.
///
/// 방 저장소는 RoomTesting의 `InMemoryRoomRepository`를 쓴다.
/// 데모 앱은 서버 없이 실행하므로 서버 구현(RoomData)에 의존하지 않는다.
enum CompositionRoot {

    static func registerDependencies(for screen: DemoScreen, into values: inout DependencyValues) {
        let repository = makeRepository(for: screen)
        values.fetchRoomsUseCase = .live(repository: repository)
        values.createRoomUseCase = .live(repository: repository)
        values.joinRoomUseCase = .live(repository: repository)
        // 데모에는 사진 서버가 없다. 미리 받기를 끄고 안내도 본 것으로 둬서 목록만 검수한다.
        values.shouldShowPrintNoticeUseCase = ShouldShowPrintNoticeUseCase(run: { _ in false })
        values.prefetchRoomPhotosUseCase = PrefetchRoomPhotosUseCase(run: { _ in })
    }

    /// 화면·상태별로 저장소 구성을 바꾼다 — 어떤 방이 들어 있는지, 응답이 늦는지, 실패하는지.
    private static func makeRepository(for screen: DemoScreen) -> InMemoryRoomRepository {
        switch screen {
        case let .list(state):
            switch state {
            case .default: return make(cards: RoomSamples.mixed)
            case .shooting: return make(cards: RoomSamples.shootingOnly)
            case .printed: return make(cards: RoomSamples.completedOnly)
            case .empty: return make(cards: [])
            // 응답이 오지 않게 두어 로딩 화면에 머문다.
            case .loading: return make(cards: RoomSamples.mixed, latency: .seconds(600))
            case .error: return make(cards: RoomSamples.mixed, failure: .network)
            }

        // 메뉴·드로어는 목록 위에 겹쳐 뜨므로 뒤에 깔리는 목록은 기본 구성으로 둔다.
        case .menu, .create, .join:
            return make(cards: RoomSamples.mixed)
        }
    }

    private static func make(
        cards: [RoomCard],
        latency: Duration = .zero,
        failure: RoomError? = nil
    ) -> InMemoryRoomRepository {
        InMemoryRoomRepository(
            cards: cards,
            inviteCodes: RoomSamples.inviteCodes,
            latency: latency,
            failure: failure
        )
    }
}
