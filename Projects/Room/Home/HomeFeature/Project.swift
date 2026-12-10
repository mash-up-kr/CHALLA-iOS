import ProjectDescription
import ProjectDescriptionHelpers

/// 테스트 타깃이 ComposableArchitecture(TestStore)를 직접 import해야 해서 makeModule 대신 직접 구성한다.
let project = Project(
    name: "HomeFeature",
    organizationName: Environment.organizationName,
    options: .options(
        defaultKnownRegions: ["en", "ko"],
        developmentRegion: "ko"
    ),
    settings: .challaBase(), // Swift 6 언어 모드
    targets: [
        .makeModuleTarget(
            name: "HomeFeature",
            // .shootEntry: 촬영 뱃지가 카메라 진입 준비(목록·LUT·권한)를 방 상세와 공유한다.
            // .photoDomain: 인화 완료 안내에 쓸 사진을 홈에 있는 동안 미리 받아 둔다.
            dependencies: [
                .roomDomain, .photoDomain, .shootEntry,
                .composableArchitecture, .designSystem
            ]
        ),
        .target(
            name: "HomeFeatureTests",
            destinations: Environment.destinations,
            product: .unitTests,
            bundleId: "\(Environment.bundleIdPrefix).homefeaturetests",
            deploymentTargets: Environment.deploymentTarget,
            infoPlist: .default,
            sources: ["Tests/**"],
            // .roomDomain: 테스트가 Room 엔티티·RoomError로 리듀서 동작을 검증한다.
            dependencies: [
                .target(name: "HomeFeature"), .roomDomain, .photoDomain, .shootEntry,
                .composableArchitecture
            ]
        )
    ]
)
