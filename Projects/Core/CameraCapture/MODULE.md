# CameraCapture

## 레이어와 책임

**Core 레이어** (OS 접점). 실기기 카메라(`AVCaptureSession`)를 구성하고, 프리뷰 프레임을 흘려보내고, 사진을 찍는다.

- 세션 구성·입력 교체·배율·촬영은 `sessionQueue`, 프레임 콜백·프리뷰 LUT는 `videoQueue`에서만 처리한다.
- 전면은 프리뷰와 촬영본 모두 거울상이다 (#122). 입력을 갈아끼운 직후 회전·거울상이 덜 걸린 프레임은 버린다.
- **필터를 모른다.** 프리뷰에 입힐 LUT는 `CIFilter` 객체로 받고, 촬영은 원본 바이트만 돌려준다.
  필터 id → LUT 매핑과 촬영본 필터 처리는 `CameraFeature`(`CameraFilterCatalog`)가 한다 —
  Core가 Feature 타입을 알면 의존이 거꾸로 선다.

## 공개 API

| 타입 | 설명 |
| :-- | :-- |
| `CameraCaptureSession` | 세션 본체. `start(position:)` · `stop()` · `setCameraPosition(_:)` · `setZoomFactor(_:)` · `setPreviewLUT(_:)` · `capturePhoto(isFlashOn:)` → 원본 JPEG · `onPreviewImage`(LUT 입힌 프레임 콜백, `videoQueue`에서 불린다) |
| `\.cameraCaptureSession` | 세션 의존성. `liveValue` 하나를 앱 전체가 공유한다 — 촬영과 프리뷰가 같은 인스턴스를 봐야 한다. `testValue`는 두지 않는다(테스트는 `CameraFeature`의 `\.cameraCapture`를 갈아끼운다) |
| `CameraPosition` | 전면·후면 |
| `CameraCaptureError` | 촬영 데이터 생성 실패 |

## 권한

**카메라 권한은 이 모듈이 묻지 않는다.** 화면에 들어왔다는 것은 진입 버튼(홈의 촬영 뱃지 · 방 상세의 사진 찍기)이
이미 허용을 받아 뒀다는 뜻이라, `start(position:)`은 허용된 상태를 전제로 세션을 구성한다
(허용되지 않은 채로 부르면 입력이 붙지 않아 검은 화면이 남는다).
권한 요청은 `PhotoDomain.CameraPermissionProvider`(구현: `PhotoData`)가 맡는다.

촬영본은 **사용자 사진첩에 저장하지 않는다** — 찍은 사진은 업로드로만 이어지므로 사진첩 권한도 필요 없다.

실행 앱 Info.plist에 `NSCameraUsageDescription`이 있어야 한다 (없으면 접근하는 순간 크래시한다).

## 의존 관계

- 이 모듈이 의존하는 모듈: `Dependencies`(swift-dependencies) — 그 밖에는 시스템 프레임워크만
- 이 모듈에 의존하는 모듈: `CameraFeature` — 촬영(`CameraCaptureClient`)과 프리뷰(`LiveCameraPreview`)

## 테스트

유닛테스트를 두지 않는다 — 실기기 카메라가 있어야 의미가 있어 시뮬레이터에서 검증되지 않는다.
셔터 → 촬영 → 업로드 흐름은 `CameraFeature`가 `\.cameraCapture`를 갈아끼운 TestStore 테스트로 덮는다.
세션 동작(거울상, 센서 방향 보정, 입력 전환 직후 프레임 버림, 프리뷰 정지)은 실기기에서 확인한다.
