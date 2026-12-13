import ProjectDescription
import ProjectDescriptionHelpers

/// 데모앱은 앱 조립 지점이므로 예외적으로 Data(Mock/실 구현)를 주입할 수 있다 (아키텍처 규칙 2의 유일한 예외).
let project = Project.makeAppProject(
    name: "HomeFeatureDemo",
    displayName: "CHALLA Home 데모",
    bundleId: "\(Environment.bundleIdPrefix).homefeature.demo",
    marketingVersion: "1.0.0",
    buildNumber: "1",
    usesAPIEnvironment: false, // 서버 미확정 — InMemory 저장소만 쓴다
    dependencies: [
        .homeFeature, .roomDomain, .photoDomain,
        .roomTesting, // InMemory 저장소·샘플 데이터. 서버 구현(RoomData)은 배포용 앱만 의존한다
        .composableArchitecture
    ]
)
