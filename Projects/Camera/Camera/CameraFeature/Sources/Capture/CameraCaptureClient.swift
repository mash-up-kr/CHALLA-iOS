import CameraCapture
import ComposableArchitecture
import Foundation
import PhotoDomain

/// 셔터가 부르는 하드웨어 촬영. 테스트는 이 통로를 갈아끼워 카메라 없이 촬영 결과를 흉내 낸다.
@DependencyClient
public struct CameraCaptureClient: Sendable {
    /// 선택 필터를 입힌 촬영본 JPEG을 돌려준다. 필터 LUT가 없으면 원본 그대로.
    public var capturePhoto: @Sendable (_ flashMode: CameraFlashMode, _ filterID: CameraFilter.ID) async throws -> Data
}

extension CameraCaptureClient: DependencyKey {

    /// 세션은 호출 시점에 꺼낸다 — 프리뷰(`LiveCameraPreview`)와 같은 인스턴스여야 셔터가 그 화면을 찍는다.
    public static let liveValue = CameraCaptureClient(
        capturePhoto: { flashMode, filterID in
            @Dependency(\.cameraCaptureSession) var session
            let data = try await session.capturePhoto(isFlashOn: flashMode == .on)
            return CameraFilterCatalog.filteredJPEG(from: data, filterID: filterID) ?? data
        }
    )

    public static let testValue = CameraCaptureClient()

    /// Xcode 미리보기에는 카메라가 없다 — live로 두면 구성 안 된 세션에 촬영을 걸어 크래시한다.
    public static let previewValue = CameraCaptureClient()
}

public extension DependencyValues {
    var cameraCapture: CameraCaptureClient {
        get { self[CameraCaptureClient.self] }
        set { self[CameraCaptureClient.self] = newValue }
    }
}
