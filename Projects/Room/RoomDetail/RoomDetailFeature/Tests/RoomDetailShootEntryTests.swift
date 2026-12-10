@testable import RoomDetailFeature
import ComposableArchitecture
import RoomDomain
import Testing

/// 사진 찍기 버튼을 눌렀을 때 방 상세가 하는 일 — 준비 중 표시와 촬영 요청, 재탭 무시, 준비 결과에 따른 로딩 해제·얼럿.
/// 준비는 App(`MainFeature`)이 하고, 준비 규칙은 `CameraFeature`의 `ShootPreparationTests`가 본다.
@MainActor
@Suite("RoomDetailFeature 촬영 진입")
struct RoomDetailShootEntryTests {

    private nonisolated static let room = Room.previewShooting

    private static let permissionAlert = AlertState<RoomDetailFeature.Action.Alert> {
        TextState("카메라 접근이 필요해요")
    } actions: {
        ButtonState(action: .openSettingsTapped) { TextState("설정 열기") }
    }

    private static func makeStore(isPreparing: Bool = false) -> TestStoreOf<RoomDetailFeature> {
        var state = RoomDetailFeature.State(room: room)
        state.isPreparingShoot = isPreparing
        return TestStore(initialState: state) {
            RoomDetailFeature()
        }
    }

    @Test("사진 찍기를 누르면 로딩으로 바꾸고 이 방의 촬영을 App에 요청한다")
    func requestsShootOnTap() async {
        let store = Self.makeStore()

        await store.send(.view(.shootButtonTapped)) {
            $0.isPreparingShoot = true
        }
        await store.receive(\.delegate.shootRequested, Self.room.id)
    }

    @Test("준비 중에는 다시 눌러도 요청을 또 올리지 않는다")
    func ignoresRepeatedTapWhilePreparing() async {
        let store = Self.makeStore(isPreparing: true)

        await store.send(.view(.shootButtonTapped))
    }

    @Test("준비가 끝나면 버튼의 로딩을 푼다")
    func clearsLoadingWhenFinished() async {
        let store = Self.makeStore(isPreparing: true)

        await store.send(.shootPreparationFinished(nil)) {
            $0.isPreparingShoot = false
        }
    }

    @Test("얼럿의 설정 열기를 누르면 앱 설정 화면을 연다")
    func opensSettingsFromAlert() async {
        let didOpen = LockIsolated(false)
        let store = Self.makeStore(isPreparing: true)
        store.dependencies.openCameraSettingsUseCase.run = { didOpen.setValue(true) }

        await store.send(.shootPreparationFinished(Self.permissionAlert)) {
            $0.isPreparingShoot = false
            $0.alert = Self.permissionAlert
        }
        // 얼럿 버튼을 누르면 얼럿은 함께 내려간다.
        await store.send(.alert(.presented(.openSettingsTapped))) {
            $0.alert = nil
        }
        await store.finish()

        #expect(didOpen.value)
    }
}
