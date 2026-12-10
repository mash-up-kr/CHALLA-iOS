@testable import CHALLAApp
import CameraFeature
import ComposableArchitecture
import HomeFeature
import PhotoDomain
import RoomDetailFeature
import RoomDomain
import Testing

/// 촬영 진입 — 홈·방 상세가 요청만 올리면 MainFeature가 준비하고, 성공하면 카메라를 띄운 뒤 요청 화면에 결과를 돌려준다.
/// 준비 규칙(권한 우선·LUT 실패 차단)은 `CameraFeature`의 `ShootPreparationTests`가 본다.
@MainActor
@Suite("MainFeature — 촬영 진입")
struct MainShootEntryTests {

    private static let card = CameraFixture.card

    @Test("홈에서 준비가 끝나면 진입 재료로 카메라를 띄우고 뱃지의 스피너를 푼다 — 스택은 그대로")
    func opensCameraFromHome() async {
        let store = CameraFixture.store(initialState: CameraFixture.homeState())

        await store.send(.home(.view(.shootButtonTapped(Self.card.id)))) {
            $0.home.preparingShootRoomID = Self.card.id
        }
        await store.receive(\.home.delegate.shootRequested) {
            $0.shootRequester = .home
        }
        await store.receive(\.shootPreparationResponse.success) {
            $0.shootRequester = nil
            $0.camera = CameraFixture.camera
        }
        await store.receive(\.home.shootPreparationFinished) {
            $0.home.preparingShootRoomID = nil
        }
        #expect(store.state.path.isEmpty)
    }

    @Test("방 상세에서 준비가 끝나면 그 방을 고른 채로 카메라를 띄우고 방 상세는 스택에 남는다")
    func opensCameraFromRoomDetail() async throws {
        let store = CameraFixture.store(initialState: CameraFixture.roomDetailState())
        let detailID = try #require(store.state.path.ids.first)

        await store.send(.path(.element(id: detailID, action: .roomDetail(.view(.shootButtonTapped))))) {
            $0.path[id: detailID, case: \.roomDetail]?.isPreparingShoot = true
        }
        await store.receive(\.path[id: detailID].roomDetail.delegate.shootRequested) {
            $0.shootRequester = .roomDetail(detailID)
        }
        await store.receive(\.shootPreparationResponse.success) {
            $0.shootRequester = nil
            $0.camera = CameraFixture.camera
        }
        await store.receive(\.path[id: detailID].roomDetail.shootPreparationFinished) {
            $0.path[id: detailID, case: \.roomDetail]?.isPreparingShoot = false
        }
        #expect(store.state.camera?.selectedRoomID == Self.card.id)
        #expect(store.state.path.ids == [detailID])
    }

    @Test("준비가 실패하면 카메라를 띄우지 않고 요청한 화면에 그 화면의 얼럿을 내려 보낸다")
    func sendsAlertToRequesterWhenFailed() async {
        let store = CameraFixture.store(initialState: CameraFixture.homeState())
        store.dependencies.requestCameraPermissionUseCase.run = { false }

        await store.send(.home(.view(.shootButtonTapped(Self.card.id)))) {
            $0.home.preparingShootRoomID = Self.card.id
        }
        await store.receive(\.home.delegate.shootRequested) {
            $0.shootRequester = .home
        }
        await store.receive(\.shootPreparationResponse.failure) {
            $0.shootRequester = nil
        }
        await store.receive(\.home.shootPreparationFinished) {
            $0.home.preparingShootRoomID = nil
            $0.home.destination = .alert(
                ShootPreparationError.cameraPermissionDenied.alert(openSettings: .openSettingsTapped)
            )
        }
    }

    @Test("준비 중에 요청한 방 상세가 빠지면 준비를 버리고 카메라를 띄우지 않는다")
    func cancelsWhenRequesterIsPopped() async throws {
        let store = CameraFixture.store(initialState: CameraFixture.roomDetailState())
        // 취소되지 않으면 60초 동안 끝나지 않아 아래 finish가 실패한다.
        store.dependencies.fetchShootableRoomsUseCase.run = {
            try await Task.sleep(for: .seconds(60))
            return CameraFixture.shootableRooms
        }
        let detailID = try #require(store.state.path.ids.first)

        await store.send(.path(.element(id: detailID, action: .roomDetail(.view(.shootButtonTapped))))) {
            $0.path[id: detailID, case: \.roomDetail]?.isPreparingShoot = true
        }
        await store.receive(\.path[id: detailID].roomDetail.delegate.shootRequested) {
            $0.shootRequester = .roomDetail(detailID)
        }
        await store.send(.path(.popFrom(id: detailID))) {
            $0.path.removeAll()
            $0.shootRequester = nil
        }
        await store.finish()
        #expect(store.state.camera == nil)
    }

    @Test("준비 중에 다른 화면이 요청하면 앞 화면의 로딩을 풀고 새 요청으로 준비한다")
    func replacesEarlierRequester() async throws {
        let store = CameraFixture.store(initialState: CameraFixture.roomDetailState())
        // 첫 준비(홈)는 붙잡아 두고, 두 번째 준비(방 상세)만 끝나게 한다.
        let callCount = LockIsolated(0)
        store.dependencies.fetchShootableRoomsUseCase.run = {
            let call = callCount.withValue { count in
                count += 1
                return count
            }
            if call == 1 {
                try await Task.sleep(for: .seconds(60))
            }
            return CameraFixture.shootableRooms
        }
        let detailID = try #require(store.state.path.ids.first)

        await store.send(.home(.view(.shootButtonTapped(Self.card.id)))) {
            $0.home.preparingShootRoomID = Self.card.id
        }
        await store.receive(\.home.delegate.shootRequested) {
            $0.shootRequester = .home
        }
        await store.send(.path(.element(id: detailID, action: .roomDetail(.view(.shootButtonTapped))))) {
            $0.path[id: detailID, case: \.roomDetail]?.isPreparingShoot = true
        }
        await store.receive(\.path[id: detailID].roomDetail.delegate.shootRequested) {
            $0.shootRequester = .roomDetail(detailID)
        }
        await store.receive(\.home.shootPreparationFinished) {
            $0.home.preparingShootRoomID = nil
        }
        await store.receive(\.shootPreparationResponse.success) {
            $0.shootRequester = nil
            $0.camera = CameraFixture.camera
        }
        await store.receive(\.path[id: detailID].roomDetail.shootPreparationFinished) {
            $0.path[id: detailID, case: \.roomDetail]?.isPreparingShoot = false
        }
    }

    /// 다른 진입 재료로 덮어쓰면 찍고 있던 방·필터 선택이 사라진다.
    @Test("카메라가 이미 떠 있으면 준비하지 않고 요청 화면의 로딩만 푼다")
    func ignoresRequestWhileCameraPresented() async {
        let store = CameraFixture.store(initialState: CameraFixture.homeState(cameraPresented: true))

        await store.send(.home(.view(.shootButtonTapped(CameraFixture.card.id)))) {
            $0.home.preparingShootRoomID = CameraFixture.card.id
        }
        await store.receive(\.home.delegate.shootRequested)
        await store.receive(\.home.shootPreparationFinished) {
            $0.home.preparingShootRoomID = nil
        }
    }
}
