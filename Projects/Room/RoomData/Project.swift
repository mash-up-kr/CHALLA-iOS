import ProjectDescription
import ProjectDescriptionHelpers

let project = Project.makeModule(
    name: "RoomData",
    hasTests: true,
    dependencies: [.roomDomain, .network], // .network: DefaultRoomRepository가 HTTPClient로 서버를 부른다
    // .roomDomain: 테스트가 Room 엔티티·RoomError로 저장소 동작을 검증한다.
    // .networkTesting: 공용 MockHTTPClient. .network: 테스트가 Response·NetworkError를 직접 만든다.
    testDependencies: [.roomDomain, .network, .networkTesting]
)
