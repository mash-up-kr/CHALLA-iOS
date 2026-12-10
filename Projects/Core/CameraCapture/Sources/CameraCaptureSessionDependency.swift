import Dependencies

/// 촬영과 프리뷰가 같은 세션을 봐야 해서 앱 전체가 인스턴스 하나를 공유한다.
private enum CameraCaptureSessionKey: DependencyKey {
    static let liveValue = CameraCaptureSession()
}

public extension DependencyValues {
    var cameraCaptureSession: CameraCaptureSession {
        get { self[CameraCaptureSessionKey.self] }
        set { self[CameraCaptureSessionKey.self] = newValue }
    }
}
