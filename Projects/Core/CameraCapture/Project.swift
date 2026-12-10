import ProjectDescription
import ProjectDescriptionHelpers

/// 유닛테스트를 두지 않는다 — 실기기 카메라가 있어야 의미 있는 코드라 시뮬레이터 테스트로 검증되지 않는다.
let project = Project.makeModule(
    name: "CameraCapture",
    hasTests: false,
    dependencies: [.dependencies] // swift-dependencies (TCA 전이 의존) — \.cameraCaptureSession 키
)
