import ProjectDescription
import ProjectDescriptionHelpers

/// 데모 앱은 앱 조립 지점이라 Domain 인터페이스의 구현을 직접 골라 주입한다.
/// Room 저장소는 서버 구현(RoomData) 대신 RoomTesting의 InMemory 구현을 쓴다.
let project = Project.makeAppProject(
    name: "RoomDetailFeatureDemo",
    displayName: "CHALLA RoomDetail 데모",
    bundleId: "\(Environment.bundleIdPrefix).roomdetailfeature.demo",
    marketingVersion: "1.0.0",
    buildNumber: "1",
    additionalInfoPlist: [
        "NSPhotoLibraryUsageDescription": .string("커버 사진을 설정하려면 사진 접근이 필요해요.")
    ],
    signing: .manual(
        debugProfile: "CHALLA_Dev_Wildcard",
        releaseProfile: "CHALLA_Dev_Wildcard"
    ),
    usesAPIEnvironment: false, // InMemory 저장소만 쓴다 — 서버 주소 불필요
    dependencies: [
        .roomDetailFeature, .roomDomain,
        // TODO: PhotoData가 생기면 가짜 사진 조회 대신 실구현을 주입한다.
        .photoDomain,
        .photoLibrary, // 촬영 진입이 묻는 사진첩 권한을 값으로 갈아끼운다 (데모에 시스템 팝업을 띄우지 않는다)
        .roomTesting, // InMemory 저장소·샘플 데이터. 서버 구현(RoomData)은 배포용 앱만 의존한다
        .composableArchitecture
    ]
)
