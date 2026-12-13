import ProjectDescription
import ProjectDescriptionHelpers

let project = Project.makeModule(
    name: "RoomTesting",
    hasTests: true,
    dependencies: [.roomDomain], // InMemory 구현이 RoomDomain의 Repository 프로토콜을 채택한다
    testDependencies: [.roomDomain] // 테스트가 Room 엔티티·RoomError로 InMemory 동작을 검증한다
)
