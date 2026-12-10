@testable import CameraFeature
import ComposableArchitecture
import Foundation
import PhotoDomain
import RoomDomain
import Testing

/// 셔터 → 하드웨어 촬영 → 업로드. 촬영은 `\.cameraCapture`를 갈아끼워 카메라 없이 흉내 낸다.
@MainActor
struct CameraFeatureCaptureTests {

    @Test("촬영 가능하면 셔터가 선택된 필터·플래시로 찍고, 촬영본을 선택된 방에 올린다")
    func shutterCapturesWithSelectedFilterAndFlash() async {
        let clock = TestClock()
        let calls = LockIsolated<[CaptureCall]>([])
        let store = TestStore(initialState: .fixture(selectedFilterID: "필터2")) {
            CameraFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.cameraCapture.capturePhoto = { flashMode, filterID in
                calls.withValue { $0.append(CaptureCall(flashMode: flashMode, filterID: filterID)) }
                return CameraFeatureTestFixtures.jpeg
            }
            $0.uploadPhotoUseCase.run = { _, _, _ in 5 }
        }

        await store.send(.view(.flashButtonTapped)) { $0.flashMode = .on }
        await store.send(.view(.shutterButtonTapped)) { $0.capture = CameraFeature.CaptureProgress() }
        await store.receive(.captureCompleted(roomID: 1, filterID: "필터2", jpegData: CameraFeatureTestFixtures.jpeg)) {
            $0.capture?.photoData = CameraFeatureTestFixtures.jpeg
        }
        await store.receive(.uploadResponse(roomID: 1, .success(5))) {
            $0.rooms[id: 1] = ShootableRoom(id: 1, title: "방1", remainedPhotoCount: 5, totalPhotoCount: 24)
            $0.capture?.uploadedRoomID = 1
        }
        await clock.advance(by: .seconds(1))
        await store.receive(.minimumCaptureDisplayElapsed) { $0.capture?.isMinimumDisplayElapsed = true }
        await store.receive(.delegate(.captureFinished(roomID: 1)))

        #expect(calls.value == [CaptureCall(flashMode: .on, filterID: "필터2")])
    }

    @Test("셔터를 연타해도 촬영은 한 번만 나간다")
    func shutterIgnoresRepeatedTapsWhileCapturing() async {
        let clock = TestClock()
        let captureCount = LockIsolated(0)
        let store = TestStore(initialState: .fixture(selectedFilterID: "필터2")) {
            CameraFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.cameraCapture.capturePhoto = { _, _ in
                captureCount.withValue { $0 += 1 }
                try await clock.sleep(for: .seconds(2))
                return CameraFeatureTestFixtures.jpeg
            }
            $0.uploadPhotoUseCase.run = { _, _, _ in 5 }
        }

        await store.send(.view(.shutterButtonTapped)) { $0.capture = CameraFeature.CaptureProgress() }
        // 촬영이 도는 동안의 추가 탭은 아무 일도 하지 않는다.
        await store.send(.view(.shutterButtonTapped))
        await store.send(.view(.shutterButtonTapped))

        await clock.advance(by: .seconds(1))
        await store.receive(.minimumCaptureDisplayElapsed) { $0.capture?.isMinimumDisplayElapsed = true }
        await clock.advance(by: .seconds(1))
        await store.receive(.captureCompleted(roomID: 1, filterID: "필터2", jpegData: CameraFeatureTestFixtures.jpeg)) {
            $0.capture?.photoData = CameraFeatureTestFixtures.jpeg
        }
        await store.receive(.uploadResponse(roomID: 1, .success(5))) {
            $0.rooms[id: 1] = ShootableRoom(id: 1, title: "방1", remainedPhotoCount: 5, totalPhotoCount: 24)
            $0.capture?.uploadedRoomID = 1
        }
        await store.receive(.delegate(.captureFinished(roomID: 1)))

        #expect(captureCount.value == 1)
    }

    @Test("업로드가 최소 노출 시간보다 빨리 끝나도 1초를 채운 뒤에 방 상세로 넘어간다")
    func captureWaitsForMinimumDisplay() async {
        let clock = TestClock()
        let store = TestStore(initialState: .fixture(selectedFilterID: "필터2")) {
            CameraFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.cameraCapture.capturePhoto = { _, _ in CameraFeatureTestFixtures.jpeg }
            $0.uploadPhotoUseCase.run = { _, _, _ in 5 }
        }

        await store.send(.view(.shutterButtonTapped)) { $0.capture = CameraFeature.CaptureProgress() }
        await store.receive(.captureCompleted(roomID: 1, filterID: "필터2", jpegData: CameraFeatureTestFixtures.jpeg)) {
            $0.capture?.photoData = CameraFeatureTestFixtures.jpeg
        }
        // 업로드가 끝나도 아직 넘어가지 않는다 — 최소 노출 시간이 남아 있다.
        await store.receive(.uploadResponse(roomID: 1, .success(5))) {
            $0.rooms[id: 1] = ShootableRoom(id: 1, title: "방1", remainedPhotoCount: 5, totalPhotoCount: 24)
            $0.capture?.uploadedRoomID = 1
        }

        await clock.advance(by: .seconds(1))
        await store.receive(.minimumCaptureDisplayElapsed) { $0.capture?.isMinimumDisplayElapsed = true }
        await store.receive(.delegate(.captureFinished(roomID: 1)))
    }

    @Test("최소 노출 시간이 먼저 지나면 업로드가 끝나는 즉시 방 상세로 넘어간다")
    func captureFinishesWhenUploadCompletesLast() async {
        let clock = TestClock()
        let store = TestStore(initialState: .fixture(selectedFilterID: "필터2")) {
            CameraFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.cameraCapture.capturePhoto = { _, _ in
                try await clock.sleep(for: .seconds(2))
                return CameraFeatureTestFixtures.jpeg
            }
            $0.uploadPhotoUseCase.run = { _, _, _ in 5 }
        }

        await store.send(.view(.shutterButtonTapped)) { $0.capture = CameraFeature.CaptureProgress() }

        await clock.advance(by: .seconds(1))
        await store.receive(.minimumCaptureDisplayElapsed) { $0.capture?.isMinimumDisplayElapsed = true }

        await clock.advance(by: .seconds(1))
        await store.receive(.captureCompleted(roomID: 1, filterID: "필터2", jpegData: CameraFeatureTestFixtures.jpeg)) {
            $0.capture?.photoData = CameraFeatureTestFixtures.jpeg
        }
        await store.receive(.uploadResponse(roomID: 1, .success(5))) {
            $0.rooms[id: 1] = ShootableRoom(id: 1, title: "방1", remainedPhotoCount: 5, totalPhotoCount: 24)
            $0.capture?.uploadedRoomID = 1
        }
        await store.receive(.delegate(.captureFinished(roomID: 1)))
    }

    @Test("촬영이 실패하면 연출이 풀리고 셔터가 다시 열린다")
    func shutterReopensAfterCaptureFailure() async {
        let clock = TestClock()
        let store = TestStore(initialState: .fixture(selectedFilterID: "필터2")) {
            CameraFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.cameraCapture.capturePhoto = { _, _ in throw CaptureFailure() }
        }

        await store.send(.view(.shutterButtonTapped)) { $0.capture = CameraFeature.CaptureProgress() }
        await store.receive(.captureFailed(message: "촬영에 실패했어요.")) {
            $0.capture = nil
            $0.toastMessage = "촬영에 실패했어요."
        }
        await clock.advance(by: .seconds(3))
        await store.receive(.toastDismissed) { $0.toastMessage = nil }
    }

    @Test("서버 필터가 하나도 없어도 무필터로 촬영이 나간다")
    func shutterUsesNoneFilterWhenListIsEmpty() async {
        let clock = TestClock()
        let filterIDs = LockIsolated<[CameraFilter.ID]>([])
        let store = TestStore(initialState: CameraFeatureTestFixtures.state(filters: [])) {
            CameraFeature()
        } withDependencies: {
            $0.continuousClock = clock
            // 어떤 필터로 찍었는지만 본다 — 실패로 끝내 업로드까지 가지 않는다.
            $0.cameraCapture.capturePhoto = { _, filterID in
                filterIDs.withValue { $0.append(filterID) }
                throw CaptureFailure()
            }
        }

        await store.send(.view(.shutterButtonTapped)) { $0.capture = CameraFeature.CaptureProgress() }
        await store.receive(.captureFailed(message: "촬영에 실패했어요.")) {
            $0.capture = nil
            $0.toastMessage = "촬영에 실패했어요."
        }
        await clock.advance(by: .seconds(3))
        await store.receive(.toastDismissed) { $0.toastMessage = nil }

        #expect(filterIDs.value == [CameraFilter.none.id])
    }
}

/// 셔터가 하드웨어 촬영에 넘긴 인자.
private struct CaptureCall: Equatable, Sendable {
    let flashMode: CameraFlashMode
    let filterID: CameraFilter.ID
}

private struct CaptureFailure: LocalizedError {
    var errorDescription: String? {
        "촬영에 실패했어요."
    }
}
