import CameraFeature
import ComposableArchitecture
import PhotoDomain
import RoomDomain
import SwiftUI

/// 카메라 화면으로 들어가는 길목. 실앱의 `MainFeature`처럼 `ShootPreparation`으로 방 목록·필터(목록·LUT)·
/// 카메라 권한을 먼저 갖추고, 전부 성공했을 때만 카메라 화면을 띄운다.
/// 하나라도 실패하면 카메라로 넘어가지 않고 이 자리에서 알린다.
struct CameraEntryView: View {

    let scenario: DemoScenario

    @State private var phase: Phase = .loading

    private enum Phase {
        case loading
        case loaded(rooms: [ShootableRoom], filters: [CameraFilter])
        case failed(String)
    }

    var body: some View {
        content
            .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black)

        case let .loaded(rooms, filters):
            cameraScreen(rooms: rooms, filters: filters)

        case let .failed(message):
            VStack(spacing: 12) {
                Text(message)
                    .multilineTextAlignment(.center)
                Button("다시 시도") {
                    phase = .loading
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func cameraScreen(rooms: [ShootableRoom], filters: [CameraFilter]) -> some View {
        CameraView(
            store: Store(initialState: scenario.featureState(rooms: rooms, filters: filters)) {
                CameraFeature()._printChanges()
            } withDependencies: {
                CompositionRoot.registerDependencies(for: scenario, into: &$0)
            }
        )
    }

    private func load() async {
        guard case .loading = phase else { return }

        // 주입을 갈아끼운 뒤에 만들어야 한다 — `ShootPreparation`은 만들 때의 의존성을 잡는다.
        let preparation = withDependencies {
            CompositionRoot.registerDependencies(for: scenario, into: &$0)
        } operation: {
            ShootPreparation()
        }
        guard let result = try? await preparation.run(roomID: CompositionRoot.tappedRoomID(for: scenario)) else { return }

        switch result {
        case let .success(entry):
            phase = .loaded(rooms: entry.rooms, filters: entry.filters)
        case .failure(.cameraPermissionDenied):
            phase = .failed("카메라 권한이 없어요. 설정에서 허용한 뒤 다시 열어 주세요.")
        case let .failure(.loadFailed(message)):
            phase = .failed(message)
        }
    }
}
