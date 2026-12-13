import ProjectDescription
import ProjectDescriptionHelpers

/// 데모 앱은 앱 조립 지점이라 Domain 인터페이스의 구현을 직접 골라 주입한다.
/// Room 저장소는 서버 구현(RoomData) 대신 RoomTesting의 InMemory 구현을 쓴다.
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
