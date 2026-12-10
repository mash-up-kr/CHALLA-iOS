import CameraCapture
import ComposableArchitecture
import PhotoDomain
import SwiftUI

/// `CameraView(store:)`의 기본 프리뷰 — 실기기 카메라 화면.
/// 세션 시작·정지는 이 뷰의 생명주기를 따르고, 카메라 전환·줌·필터는 `store` 상태 변화를 그대로 반영한다.
///
/// 권한은 여기서 묻지 않는다 — 이 화면에 들어왔다는 것은 진입 버튼이 이미 허용을 받아 뒀다는 뜻이다.
/// 타입은 `CameraView`의 기본 init 제약에 쓰여 공개하지만, 만드는 것은 이 모듈뿐이다.
public struct LiveCameraPreview: View {

    @Dependency(\.cameraCaptureSession) private var session
    private let store: StoreOf<CameraFeature>

    init(store: StoreOf<CameraFeature>) {
        self.store = store
    }

    public var body: some View {
        // 셔터를 누른 순간 프리뷰를 멈춘다. 촬영본이 도착하기까지의 텀 동안에도 찍은 장면이 그대로 남는다.
        CameraFilteredPreviewView(source: session, isFrozen: store.isCapturing)
            .task {
                session.setPreviewLUT(Self.lut(for: store.selectedFilterID))
                session.setZoomFactor(store.zoom.factor)
                await session.start(position: store.cameraPosition)
            }
            .onDisappear { session.stop() }
            .onChange(of: store.cameraPosition) { _, position in
                session.setCameraPosition(position)
            }
            .onChange(of: store.zoom.factor) { _, factor in
                session.setZoomFactor(factor)
            }
            .onChange(of: store.selectedFilterID) { _, filterID in
                session.setPreviewLUT(Self.lut(for: filterID))
            }
    }

    private static func lut(for filterID: CameraFilter.ID?) -> (CIFilter & CIColorCubeWithColorSpace)? {
        filterID.flatMap { CameraFilterCatalog.lutFilter(id: $0) }
    }
}

extension CameraCaptureSession: CameraPreviewFrameSource {}
