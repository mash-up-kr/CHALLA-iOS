# CHALLAImageKit

## 책임 (레이어: Core)

자체 구현 이미지 로딩 스택. 원본 이미지 바이트를 뷰에 필요한 픽셀 크기로만 디코딩해
(다운샘플링) 그리드·셀 표시 시 메모리 사용량을 줄이고, 메모리·디스크 2단 캐시로
재디코딩·재다운로드를 피한다.

시스템 프레임워크(Foundation · CoreGraphics · ImageIO · UIKit · SwiftUI · CryptoKit · UniformTypeIdentifiers)만 사용하며,
CHALLA 모듈·외부 패키지를 하나도 import하지 않는다. `CHALLANetwork`와도 무관하다
(아키텍처 규칙 6 저촉 없음 — "OS를 만지면 Core").

> 다운샘플러 + 2단 캐시(메모리·디스크) + 로더(`ImageLoader`) + 업로드용 압축기(`ImageCompressor`) +
> 원격 SVG를 도형으로 읽는 벡터 경로(`VectorDrawingLoader`)까지가 이 모듈 범위다.
> 화면 쪽 짝인 DS 뷰(`CHALLAAsyncImage`)는 `CHALLADesignSystem`에 있다 (#43).

전체 도해(파이프라인 · 타입 변환 · 캐시 삭제 정책 · 테스트 60개 카탈로그): [`docs/imagekit-map.html`](../../../docs/imagekit-map.html) — 브라우저로 열면 경로별 인터랙티브 구조도가 나온다.

## 캐시 정책

이 모듈의 캐시가 따르는 규칙 전체. 여기 없는 캐시 동작은 없다.

| 항목 | 정책 |
| :-- | :-- |
| 구조 | 메모리 · 디스크 2단. 메모리는 디코딩된 `UIImage`(표시 즉시 사용), 디스크는 다운샘플된 JPEG 바이트(재실행 생존) |
| 키 | `URL + 타깃 픽셀 크기(ceil(pt × scale))`. 같은 URL이라도 표시 크기가 다르면 별도 항목 |
| 상한 | 메모리 = 기기 총 메모리의 10%, 최대 512MB(cost 합산) · 디스크 500MB — `.default` 기준, 생성자 주입으로 변경 가능 |
| 메모리 삭제 | 자체 LRU — 저장할 때마다 cost 합산, 상한 초과분을 가장 오래 사용하지 않은 항목부터 삭제. 조회 적중 시 사용 순서 갱신 |
| 메모리 경고 | App이 `UIApplication.didReceiveMemoryWarningNotification`을 구독해 `ImageLoader.evictMemoryCache()` 호출. Core는 `UIApplication`을 직접 구독하지 않는다(레이어 규칙) — 신호는 App이 받고 정리는 로더가 한다 |
| 디스크 삭제 | 자체 LRU — 상한 초과 시 파일 수정일이 오래된 순으로 **방출 목표(상한의 90%)까지** 삭제. 조회 적중 시 수정일 갱신 |
| 디스크 스캔 | 추정 총량이 상한을 넘겼을 때만 디렉터리를 읽는다. 저장마다 전체 스캔하면 파일 수만큼 비용이 늘고, 이 저장은 로더가 이미지를 반환하기 직전이라 표시 지연이 된다 |
| 작은 이미지 보호 | 100KB 미만 파일(홈 목록 썸네일·방 상세 그리드)에 상한의 10%(기본 50MB)를 예약. 방 하나가 약 4.6MB(그리드 72 + 썸네일 4)이므로 약 11개 방 분량이 보호된다. 그 안에 있는 동안 큰 사진이 밀어내지 못하고, 예약분을 넘긴 초과분은 오래된 것부터 방출 |
| 만료 삭제 | 보관 기간(기본 30일)을 넘긴 파일을 `ImageLoader.removeExpiredDiskCache()`로 제거한다. 호출 시점은 App이 정한다(앱 시작 등). 판정은 서버가 주는 만료 시각이 아니라 **파일 생성일**로 한다 — 서버는 방을 삭제할 때 목록에서 빼기만 해 앱이 통보받지 못하고, 캐시 키가 `URL + 픽셀 크기`라 파일이 어느 방 것인지도 모른다. 방 생성 ≤ 사진 다운로드 시각이므로 이 기준은 늦게 판정할 뿐 이르게 지우지 않는다 |
| 보관 기간 | 30일 — 서버가 방 생성일 + 30일에 방을 삭제한다(2026-08-09 확인). `ImageCacheConfiguration.diskRetention`으로 주입하며 정책이 바뀌면 이 값만 조정 |
| 저장 위치 | `Caches/CHALLAImageCache` — OS가 저장 공간 부족 시 지울 수 있는 위치를 일부러 선택 (재다운로드로 복구 가능한 데이터만 보관) |
| OS 삭제 | 관리 수단으로 쓰지 않음(시점 보장 없음). 파일이 사라져도 미스 처리 → 네트워크 폴백으로 견딤 |
| 전체 정리 | 상위 계층이 `ImageLoader.removeAll()` 호출(로그아웃 등) — 진행 중 작업 취소 + 두 캐시 모두 비움. 메모리만 비우려면 `evictMemoryCache()` |
| HTTP 캐시 | `URLCache` 미사용 — 켜면 원본이 세션 캐시에, 가공본이 디스크 캐시에 이중 저장됨 |

## 공개 API

| API | 설명 |
| :-- | :-- |
| `ImageDownsampler` | `Sendable` 값 타입. ImageIO 썸네일 디코딩으로 타깃 픽셀 크기만큼만 디코딩 |
| `ImageDownsamplingError` | `invalidData` / `thumbnailCreationFailed` / `invalidTargetSize` |
| `ImageCompressor` | `Sendable` 값 타입. 파일 크기 상한에 맞춰 JPEG 재인코딩 (업로드용 — 로딩 파이프라인과 무관) |
| `ImageThumbnailMaker` | `Sendable` 값 타입. 원본 바이트를 긴 변 상한 이하의 JPEG 축소본으로 (업로드용 — 목록·필름이 원본을 받지 않게) |
| `ImageCompressionError` | `invalidData` / `invalidLimit` / `encodingFailed` / `unableToFit` |
| `PixelSize` | pt·scale을 정수 픽셀로 환산·보관. 캐시 키의 크기 성분 |
| `ImageCacheKey` | `URL + PixelSize` 조합 키. 디스크 파일명용 `storageIdentifier`(SHA256) |
| `ImageCacheConfiguration` | 메모리/디스크 용량·경로·보관 기간 설정. `.default`(메모리 = 기기 메모리의 10%, 최대 512MB / 디스크 500MB / 보관 30일) |
| `DiskImageCache` | `actor`. 다운샘플 바이트를 디스크 저장, 용량 초과 시 LRU 삭제 |
| `ImageLoader` | `actor`. 메모리→디스크→네트워크 조회 오케스트레이터. 같은 키 중복 제거(coalescing), 캐시 승격 |
| `ImageDataFetching` | 네트워크 페치 추상화(주입 지점). 기본 구현 `URLSessionImageDataFetcher`(URLCache 끈 세션) |
| `ImageLoadingError` | `invalidResponse` / `httpStatus` / `emptyData` / `downsampling` / `encodingFailed` / `networkFailed` / `cancelled` |
| `ImageDataBatchDownloader` | 원본 바이트 여러 장을 병렬로 받는다(저장·공유용). 입력 순서 보장, 소비 속도에 맞춰 당겨 받아 메모리는 동시 개수만큼만 |
| `NetworkCondition` | 셀룰러·저데이터·저전력 여부. 배치의 동시 개수를 정한다. 기본 구현 `SystemNetworkCondition` |

### 배치 다운로드 (원본 저장용)

`ImageLoader`가 화면용이라면 `ImageDataBatchDownloader`는 저장용이다 — 다운샘플도 캐시도 하지 않고 원본 바이트를 그대로 준다.

- **순서 보장** — 넘긴 URL 순서대로 결과가 나온다. 사진첩에 들어가는 순서를 화면 순서와 맞추기 위해서다
- **당겨 받기** — 소비자가 한 장 꺼낼 때 다음 한 장을 시작한다. 밀어 넣는 방식이면 저장보다 다운로드가 빨라
  원본이 메모리에 쌓인다(72장 × 최대 5MB). 이 구조에서는 항상 동시 개수(기본 4장)만큼만 올라온다
- **동시 개수** — 평소 4, 셀룰러·저데이터·저전력이면 2. 호스트당 동시 연결 기본값이 4라 더 늘려도 빨라지지 않는다.
  시작 시점에 한 번만 정한다
- **재시도** — 기본 1회(1초). 배치는 실패한 장을 건너뛰고 넘어가는 편이 전체적으로 빠르다
- 전송·검증(`RemoteImageData`)은 `ImageLoader`와 공유한다 — HTTP 상태·빈 본문 검사가 한 벌이라
  에러 응답 본문이 이미지로 저장되는 일이 없다
| `VectorDrawing` | `Sendable` 값 타입. 다각형 목록으로 표현한 벡터 도형. `path(in:)`으로 SwiftUI `Path` 생성 |
| `SVGShapeParser` | `Sendable` 값 타입. SVG 바이트 → `VectorDrawing` (rect · 직선 path만) |
| `VectorDrawingError` | `invalidEncoding` / `missingSize` / `noShapes` |
| `VectorDrawingLoader` | `actor`. 원격 SVG를 `VectorDrawing`으로 받아 메모리에만 캐시. 비트맵 파이프라인과 독립 |

### 다운샘플링

```swift
public struct ImageDownsampler: Sendable {
    public init()
    /// maxPixelSize = ceil(max(pointSize.width, pointSize.height) * scale).
    /// EXIF 회전 반영, 생성 시 즉시 디코딩. 원본이 타깃보다 작으면 업스케일하지 않는다.
    public func downsample(data: Data, pointSize: CGSize, scale: CGFloat) throws -> CGImage
}

public enum ImageDownsamplingError: Error, Sendable, Equatable {
    case invalidData            // 디코딩 가능한 이미지 데이터가 아님
    case thumbnailCreationFailed
    case invalidTargetSize      // pointSize·scale이 0 이하
}
```

동기 CPU 작업이므로 호출부(로더)가 백그라운드(`@concurrent`)에서 실행할 책임을 진다.

### 압축 (업로드용)

```swift
public struct ImageCompressor: Sendable {
    public init()
    /// 상한 이하면 원본 그대로(무손실), 넘으면 상한에 가장 근접하는 품질을 이분 탐색(0.4~1.0)으로
    /// 찾는다. 최저 품질로도 안 들어가면 픽셀을 30%씩 줄이고 다시 탐색. EXIF 회전은 픽셀에 굽는다.
    public func compress(data: Data, maxBytes: Int) throws -> Data
}

public enum ImageCompressionError: Error, Sendable, Equatable {
    case invalidData      // 디코딩 가능한 이미지 데이터가 아님
    case invalidLimit     // maxBytes가 0 이하
    case encodingFailed
    case unableToFit      // 축소를 반복해도 상한 이하가 안 됨
}
```

로딩 파이프라인(다운샘플러·캐시·로더)과는 독립인 단품 유틸이다 — 서버 업로드처럼
파일 크기 상한이 있는 곳(현재: `PhotoData.DefaultPhotoUploader`)이 쓴다.
다운샘플러와 마찬가지로 동기 CPU 작업이므로 백그라운드 실행은 호출부 책임이다.

### 캐시 키

```swift
public struct PixelSize: Hashable, Sendable {
    public init(width: Int, height: Int)             // 음수는 0으로 보정
    public init(pointSize: CGSize, scale: CGFloat)   // ceil(pt * scale)
    public let width: Int
    public let height: Int
}

public struct ImageCacheKey: Hashable, Sendable {
    public init(url: URL, pixelSize: PixelSize)
    public let url: URL
    public let pixelSize: PixelSize
    public var storageIdentifier: String   // SHA256 16진수 64자 (디스크 파일명)
}
```

키에는 pt·scale이 아니라 **최종 픽셀 크기**가 들어간다. `100pt@3x`와 `150pt@2x`는 둘 다
300px라 같은 항목으로 합쳐져 중복 저장을 막는다. 같은 URL이라도 크기가 다르면
(그리드 300px vs 상세 1200px) 다른 키다.

### 캐시

```swift
public struct ImageCacheConfiguration: Sendable {
    public init(memoryCostLimitBytes: Int, diskDirectory: URL, diskCapacityBytes: Int,
                diskRetention: TimeInterval = ImageCacheConfiguration.defaultDiskRetention)
    public static var `default`: ImageCacheConfiguration   // 메모리 = 기기 메모리 10%(최대 512MB) / 디스크 500MB / 보관 30일
    public static let defaultDiskRetention: TimeInterval   // 30일 — 서버의 방 삭제 정책
}

// MemoryImageCache는 public이 아니다 — ImageLoader(actor)의 내부 상태로만 존재한다. 아래 설명 참고.

public actor DiskImageCache {
    public init(directory: URL, capacityBytes: Int) throws
    public func data(for key: ImageCacheKey) -> Data?     // 적중 시 수정일 갱신(LRU)
    public func store(_ data: Data, for key: ImageCacheKey)
    public func removeExpired()                           // 보관 기간을 넘긴 파일 제거
    public func removeAll()
    public func totalBytes() -> Int
}
```

- 메모리 캐시는 디코딩된 `UIImage`(즉시 표시용), 디스크 캐시는 다운샘플 바이트(`Data`)를 저장한다.
- 두 캐시 모두 방출 정책을 이 모듈이 직접 정한다 — 메모리는 cost 합산 기반 LRU, 디스크는 파일 수정일 기반 LRU.
  `NSCache`를 쓰지 않는 이유: 방출 시점·순서가 OS 재량이라 동작을 테스트로 고정할 수 없고,
  시스템 메모리 압박 대응은 App이 메모리 경고를 받아 `evictMemoryCache()`를 호출하는 경로로 대체된다.
- `MemoryImageCache`가 `internal`이고 동시성 보호 장치가 없는 이유: `ImageLoader`(actor)의 private
  상태로만 존재해 모든 접근이 그 액터 격리 안에서 직렬화된다. 딕셔너리 조회는 액터를 잡는 시간이
  무시할 수준이라 `DiskImageCache`처럼 별도 actor로 뺄 이유가 없다 — 파일 I/O(ms 단위)만 빼서 로더를 놓아준다.
- `ImageDataEncoder`는 **디스크 캐시 저장 전용** JPEG 인코더다. 업로드 포맷과는 별개 정책이므로 공유하지 않는다 —
  서버는 업로드에 `image/jpeg`·`png`·`webp`만 허용하고 다르면 S3가 403을 낸다(`POST /api/v1/uploads`).
  업로드 인코딩은 그 요청을 담당하는 Data 레이어에 둔다.
- `URLCache`(HTTP 캐시)는 사용하지 않는다 — 원본만 캐싱돼 다운샘플·크기별 캐싱과 맞지 않고
  이중 저장을 유발한다.

### 로더

```swift
public protocol ImageDataFetching: Sendable {
    func fetch(_ url: URL) async throws -> (Data, URLResponse)   // 실패 시 URLError
}
public struct URLSessionImageDataFetcher: ImageDataFetching {
    public init(session: URLSession = ...)   // 기본값: URLCache를 끈 전용 세션
}

public enum ImageLoadingError: Error, Sendable, Equatable {
    case invalidResponse          // HTTPURLResponse 아님
    case httpStatus(Int)          // 2xx 벗어남
    case emptyData                // 0바이트 응답
    case downsampling(ImageDownsamplingError)
    case encodingFailed           // 디스크 저장용 JPEG 재인코딩 실패
    case networkFailed(URLError.Code)  // 서버 응답 전 전송 실패(오프라인·타임아웃)
    case cancelled
}

public actor ImageLoader {
    public init(configuration: ImageCacheConfiguration = .default,
                fetcher: ImageDataFetching = URLSessionImageDataFetcher(),
                retryDelays: [Duration] = [.seconds(1), .seconds(2), .seconds(4)]) throws
    public func image(from url: URL, pointSize: CGSize, scale: CGFloat) async throws -> UIImage
    public func evictMemoryCache()  // 메모리 캐시만 비우기 (메모리 경고 대응)
    public func removeExpiredDiskCache() async  // 보관 기간 넘긴 디스크 파일 정리 (앱 시작 등)
    public func removeAll() async   // 진행 중 작업 취소 + 메모리·디스크 비우기 (로그아웃)
}
```

- 조회 순서: **메모리 히트 → 중복 제거(진행 중 동일 요청 공유) → 디스크 히트(디코딩·메모리 승격,
  실패 시 조용히 네트워크 폴백) → 네트워크(다운샘플·JPEG 인코딩 후 디스크·메모리 저장)**.
- 무거운 CPU 작업(다운샘플·인코딩·디코딩)은 `Task.detached(.utility)`로 액터 밖에서 실행한다
  (iOS 17이라 `@concurrent` 대신 detached). 비-Sendable `CGImage`는 detached 클로저 안에 가둔다.
- 같은 URL이라도 표시 크기(픽셀)가 다르면 별도 항목이다. `scale`은 호출부(뷰)가 넘긴다 —
  Core는 `UIScreen`을 만지지 않는다. 반환 `UIImage`에는 `scale`을 실어 표시 크기를 논리 pt로 맞춘다.
- 네트워크는 **일시적 전송 실패**(타임아웃·연결 끊김·DNS 등)만 `retryDelays` 간격으로 지수 백오프 재시도한다.
  `.cancelled`·재시도 불가 코드(`.badURL` 등)·HTTP 상태 오류(404 등)는 재시도하지 않는다.
  **오프라인(`.notConnectedToInternet`)도 재시도하지 않는다** — 사용할 인터페이스가 없다는 시스템 판정이라
  백오프를 기다려도 달라지지 않는다. 전송 중 끊긴 `.networkConnectionLost`는 재시도한다.
- **취소는 세 반환 경로가 동일하게 처리한다** — 메모리 히트·중복 제거 편승·신규 작업 모두,
  호출자가 취소됐으면 이미지 대신 `.cancelled`를 던진다. (다운로드 자체는 취소하지 않고 끝까지 받아 캐시를 채운다)
- **메모리 캐시 방출은 이 모듈이 정한다** — cost 총합이 상한을 넘으면 가장 오래 사용하지 않은 항목부터
  지운다(LRU). 조회로 적중하면 사용 순서가 갱신돼 뒤로 밀린다.
- **만료 파일 정리**는 App이 `ImageLoader.removeExpiredDiskCache()`를 호출한다(앱 시작 등).
  서버가 방을 삭제해도 목록에서 빠질 뿐이라 앱은 통보받지 못하므로, 파일 생성일이 보관 기간(30일)을
  넘겼는지로 판정한다. 방 생성 ≤ 사진 다운로드 시각이라 이르게 지우지 않는다.
- **메모리 경고 대응**은 App이 `UIApplication.didReceiveMemoryWarningNotification`을 구독해
  `ImageLoader.evictMemoryCache()`를 호출한다. Core가 `UIApplication`을 직접 구독하면 레이어 위반이므로,
  신호를 받는 쪽은 App이고 비우는 쪽이 로더다. 디스크는 남기므로 다음 요청은 네트워크 없이 복구된다.
  로그아웃 등 사용자 데이터 정리는 메모리·디스크를 모두 비우는 `removeAll()`이다.

### 벡터 로딩 (원격 SVG)

방 커버 스티커는 서버가 SVG로만 준다. 위 비트맵 파이프라인으로는 못 그린다 —
**iOS는 SVG를 런타임에 디코딩하지 못하고**(`CGImageSourceCreateWithData`가 count 0 / status -4를 낸다.
에셋 카탈로그의 SVG는 빌드 때 벡터로 컴파일되는 것이라 런타임 로딩과 무관하다),
설령 비트맵으로 만들 수 있어도 디스크 캐시 포맷이 JPEG라 스티커의 알파가 날아간다.
그래서 비트맵을 거치지 않고 **도형(다각형 목록)으로 파싱해 SwiftUI `Path`로 그린다.**

```swift
public struct VectorDrawing: Equatable, Sendable {
    public init(size: CGSize, subpaths: [[CGPoint]])
    public let size: CGSize            // viewBox, 없으면 width/height
    public let subpaths: [[CGPoint]]   // 닫힌 다각형들. 그리는 순서가 nonzero 감김을 정한다
    public var isEmpty: Bool
    public func path(in rect: CGRect) -> Path   // 비율 유지로 채우고(aspect fill) 가운데 정렬
}

public struct SVGShapeParser: Sendable {
    public init()
    public func parse(_ data: Data) throws -> VectorDrawing
}

public enum VectorDrawingError: Error, Sendable, Equatable {
    case invalidEncoding   // UTF-8 텍스트가 아님
    case missingSize       // viewBox·width/height 모두 없음
    case noShapes          // 그릴 도형이 하나도 없음
}

public actor VectorDrawingLoader {
    public init(fetcher: any ImageDataFetching = URLSessionImageDataFetcher(), maxCount: Int = 32)
    public func drawing(from url: URL) async throws -> VectorDrawing
}
```

- **색은 담지 않는다.** 서버 파일에는 색이 박혀 있지만(파일당 단색) 기획이 색 × 도안 조합이라
  파일의 `fill`은 무시하고 호출부가 칠한다.
- 파서가 다루는 문법은 서버 스티커가 쓰는 좁은 부분집합이다 — `<rect>`(rx/ry 없음)와
  직선 명령(`M` `L` `H` `V` `Z`, 대문자 절대 / 소문자 상대)만인 `<path d>`. `XMLParser` 대신 문자 스캔으로 읽는다.
  `<defs>`·`<clipPath>` 안의 도형은 건너뛴다 — 서버 파일의 clipPath는 viewBox 전체를 덮는 `<rect>`라
  그리면 스티커가 통짜 사각형이 된다.
- **모르는 명령(곡선 `C`·`Q`·`A` 등)이 나오면 그 서브패스만 버리고 나머지는 그린다** — 도안이 바뀌어도
  화면이 통째로 비지 않게. 크기를 못 읽거나 남는 도형이 하나도 없을 때만 던진다.
- 로더에 **디스크 캐시는 두지 않는다** — 스티커는 7개·수 KB라 메모리로 충분하고, `DiskImageCache`는
  JPEG 바이트 저장소라 형식이 달라 섞을 수 없다(섞으려면 알파를 살리는 PNG 인코더가 따라온다).
  메모리 캐시는 URL 키 LRU(기본 32개)이며, 같은 URL 동시 요청은 진행 중 `Task`를 공유해 한 번만 받는다.
- HTTP 상태·전송 실패는 `ImageLoader`와 같은 규칙으로 `ImageLoadingError`에 매핑한다(2xx만 성공).
  재시도는 하지 않는다 — 스티커는 없으면 그 자리가 비는 장식이라 사진처럼 붙잡을 이유가 없다.
- `DependencyValues`에는 넣지 않는다 — 이 모듈은 Dependencies를 모르고, 주입은 상위(App·뷰)가 한다.

## 의존 관계

- 이 모듈이 의존하는 모듈: 없음 (외부 패키지 0개, CHALLA 모듈 0개 — 시스템 프레임워크만)
- 이 모듈에 의존하는 모듈: `CHALLADesignSystem` — `CHALLAAsyncImage`가 `ImageLoader`를 (이슈 #43),
  `CHALLAVectorImage`가 `VectorDrawingLoader`를 사용 (#137) ·
  `CHALLADesignSystemApp` — Vector Image 검수 화면이 샘플 도안 로더를 주입하려고 직접 의존

## 테스트 실행 방법

이미지 픽스처는 번들 리소스 없이 `Tests/Support/TestImageFactory.swift`가 런타임 생성한다.
디스크 캐시 테스트는 테스트마다 고유한 임시 디렉터리를 만들어 서로 격리한다.
로더 테스트는 `Tests/Support/MockImageDataFetcher.swift`(호출 횟수 계수)를 주입해 네트워크 없이
캐시 히트·중복 제거·에러 매핑을 검증한다 — 시뮬레이터 위에서 돌지만 실제 서버에 붙지 않는다.
벡터 쪽은 SVG 문자열을 테스트 안에 직접 써서(서버 스티커와 같은 모양의 축약본 포함) 파서를 검증하고,
`VectorDrawingLoader`도 같은 목 페처를 주입해 캐시·요청 합치기·실패 전파를 확인한다.

```bash
mise exec -- tuist generate --no-open
xcodebuild -workspace CHALLA.xcworkspace -scheme CHALLAImageKit \
  -destination 'platform=iOS Simulator,name=iPhone 16' test
```
