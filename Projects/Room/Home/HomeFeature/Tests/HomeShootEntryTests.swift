@testable import HomeFeature
import ComposableArchitecture
import RoomDomain
import Testing

/// 촬영 뱃지를 눌렀을 때 홈이 하는 일 — 준비 중 표시와 촬영 요청, 준비 결과에 따른 스피너 해제·얼럿.
/// 준비는 App(`MainFeature`)이 하고, 준비 규칙은 `CameraFeature`의 `ShootPreparationTests`가 본다.
@MainActor
@Suite("HomeFeature 촬영 진입")
struct HomeShootEntryTests {

    private nonisolated static let card = RoomCard.previewShooting

    private static let failureAlert = AlertState<HomeFeature.Action.Alert> {
        TextState("촬영을 시작하지 못했어요")
    }

    private static func makeStore(preparingRoomID: Room.ID? = nil) -> TestStoreOf<HomeFeature> {
        var state = HomeFeature.State(nickname: "찰나")
        state.cards = [card]
        state.preparingShootRoomID = preparingRoomID
        return TestStore(initialState: state) {
            HomeFeature()
        }
    }

    @Test("촬영 뱃지를 누르면 그 카드를 준비 중으로 바꾸고 App에 촬영을 요청한다")
    func requestsShootOnTap() async {
        let store = Self.makeStore()

        await store.send(.view(.shootButtonTapped(Self.card.id))) {
            $0.preparingShootRoomID = Self.card.id
        }
        await store.receive(\.delegate.shootRequested, Self.card.id)
    }

    @Test("준비가 끝나면 뱃지의 스피너를 푼다")
    func clearsSpinnerWhenFinished() async {
        let store = Self.makeStore(preparingRoomID: Self.card.id)

        await store.send(.shootPreparationFinished(nil)) {
            $0.preparingShootRoomID = nil
        }
    }

    @Test("준비가 실패하면 스피너를 풀고 실려 온 얼럿을 띄운다")
    func showsAlertWhenFailed() async {
        let store = Self.makeStore(preparingRoomID: Self.card.id)

        await store.send(.shootPreparationFinished(Self.failureAlert)) {
            $0.preparingShootRoomID = nil
            $0.destination = .alert(Self.failureAlert)
        }
    }

    @Test("목록에 없는 방 id는 무시한다")
    func unknownRoomIsIgnored() async {
        let store = Self.makeStore()

        await store.send(.view(.shootButtonTapped(-999)))
    }
}
