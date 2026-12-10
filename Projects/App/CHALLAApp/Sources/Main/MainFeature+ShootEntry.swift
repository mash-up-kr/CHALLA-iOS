import CameraFeature
import ComposableArchitecture
import HomeFeature
import RoomDetailFeature
import RoomDomain

/// 촬영 진입 준비. 진입 버튼은 홈의 촬영 뱃지와 방 상세의 사진 찍기 두 곳이지만,
/// 준비(목록·LUT·권한)는 카메라를 띄우는 여기서 한 번에 하고 요청한 화면에는 결과만 돌려준다.
extension MainFeature {

    /// 촬영 준비를 맡긴 화면 — 끝나면 이 화면의 로딩을 풀고, 실패면 이 화면의 얼럿 타입으로 알린다.
    enum ShootRequester: Equatable, Sendable {
        case home
        case roomDetail(StackElementID)
    }

    enum CancelID {
        case shootPreparation
    }

    /// 준비 중에 다른 화면이 새로 요청하면 앞의 준비를 버리고 앞 화면의 로딩도 풀어 준다.
    func requestShoot(roomID: Room.ID, from requester: ShootRequester, _ state: inout State) -> Effect<Action> {
        // 찍고 있던 방·필터 선택을 다른 진입 재료로 덮어쓰지 않는다.
        guard state.camera == nil else {
            return finishShoot(requester, error: nil, state)
        }
        let previous = state.shootRequester
        state.shootRequester = requester

        // 의존성 해석은 이펙트 바깥에서 끝낸다.
        let preparation = ShootPreparation()
        let prepare = Effect<Action>.run { send in
            let result = try await preparation.run(roomID: roomID)
            await send(.shootPreparationResponse(result))
        }
        .cancellable(id: CancelID.shootPreparation, cancelInFlight: true)

        guard let previous, previous != requester else { return prepare }
        return .merge(finishShoot(previous, error: nil, state), prepare)
    }

    func finishShootPreparation(
        _ result: Result<CameraEntry, ShootPreparationError>,
        _ state: inout State
    ) -> Effect<Action> {
        guard let requester = state.shootRequester else { return .none }
        state.shootRequester = nil

        switch result {
        case let .success(entry):
            // 요청한 방 상세가 이미 빠졌으면 늦게 온 응답이다 — 사용자는 촬영을 그만둔 것이다.
            if case let .roomDetail(id) = requester, state.path[id: id] == nil {
                return .none
            }
            if state.camera == nil {
                state.camera = CameraFeature.State(entry: entry)
            }
            return finishShoot(requester, error: nil, state)

        case let .failure(error):
            return finishShoot(requester, error: error, state)
        }
    }

    /// 요청한 방 상세가 스택에서 빠지면(뒤로 가기·닫기·스택 교체) 준비를 버린다.
    /// 준비 이펙트가 MainFeature 소유라 화면이 사라져도 TCA가 대신 취소해 주지 않는다.
    func cancelShootIfRequesterLeft(_ state: inout State) -> Effect<Action> {
        guard case let .roomDetail(id) = state.shootRequester, state.path[id: id] == nil else { return .none }
        state.shootRequester = nil
        return .cancel(id: CancelID.shootPreparation)
    }

    private func finishShoot(
        _ requester: ShootRequester,
        error: ShootPreparationError?,
        _ state: State
    ) -> Effect<Action> {
        switch requester {
        case .home:
            let alert: AlertState<HomeFeature.Action.Alert>? = error?.alert(openSettings: .openSettingsTapped)
            return .send(.home(.shootPreparationFinished(alert)))

        case let .roomDetail(id):
            guard state.path[id: id] != nil else { return .none }
            let alert: AlertState<RoomDetailFeature.Action.Alert>? = error?.alert(openSettings: .openSettingsTapped)
            return .send(.path(.element(id: id, action: .roomDetail(.shootPreparationFinished(alert)))))
        }
    }
}
