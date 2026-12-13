# RoomTesting

## 이 문서에서 쓰는 용어

- **InMemory 구현**: 서버를 부르지 않고, 데이터를 메모리(배열·딕셔너리)에 두고 응답하는 저장소 구현이다.
  앱을 끄면 데이터가 사라진다.
- **서버 구현**: 실제 서버 API를 부르는 저장소 구현이다. `RoomData` 모듈의 `DefaultRoomRepository` 등이 여기에 해당한다.
- **합성 루트**: 앱이 시작할 때 "어떤 인터페이스에 어떤 구현을 쓸지" 정해서 등록하는 곳이다.
  각 앱의 `Sources/CompositionRoot.swift`가 이 일을 한다.
- **데모 앱**: Feature 하나만 단독으로 띄워 보는 앱이다(`HomeFeatureDemo` 등). 서버 없이 실행한다.

## 레이어와 책임

**Room 그룹의 데모 · 테스트 전용 모듈이다.** 두 가지를 담는다.

1. `RoomDomain`이 정의한 저장소 인터페이스(`RoomRepository` 등)의 InMemory 구현
2. 데모 앱이 화면 상태별로 보여 줄 샘플 데이터(`RoomSamples`)

이 모듈을 쓰는 것은 데모 앱 세 개(HomeFeatureDemo · RoomDetailFeatureDemo · CameraFeatureDemo)뿐이다.
배포용 앱(CHALLAApp)은 이 모듈에 의존하지 않고, `RoomData`의 서버 구현을 쓴다.

**왜 RoomData와 나눴나.** 예전에는 이 코드가 `RoomData` 안에 있었다. 그래서 두 가지 문제가 있었다.

- 배포용 앱은 `RoomData`에 의존하므로, 쓰지 않는 데모 코드도 배포용 앱에 함께 링크됐다.
- 데모 앱은 이 코드 때문에 `RoomData`에 의존해야 했고, `RoomData`가 의존하는 네트워크 모듈(`CHALLANetwork`)까지 빌드했다.

이슈 #139(RoomTesting 모듈 도입)에서 이 모듈로 분리했다.

**구현을 고르는 곳.** 서버 구현과 InMemory 구현은 같은 인터페이스를 따른다. 그래서 어느 쪽을 쓸지는 합성 루트가 정한다.
배포용 앱의 합성 루트는 서버 구현을, 데모 앱의 합성 루트는 이 모듈의 InMemory 구현을 등록한다.
Feature는 인터페이스만 알기 때문에 어느 구현이 들어왔는지 모른다.

## 공개 API

### `actor InMemoryRoomRepository: RoomRepository`

방 목록 · 생성 · 입장 · 상세 · 참여자 · 이름 변경 · 커버 수정을 메모리에서 처리한다.

**생성자 `init(cards:inviteCodes:membersByRoom:coverOptions:latency:failure:)`** — 모든 인자에 기본값이 있다.

| 인자 | 뜻 | 기본값 |
| :-- | :-- | :-- |
| `cards` | 처음에 들어 있는 방 목록 | 빈 배열 |
| `inviteCodes` | 초대 코드 → 방 id 대응표. 여기 없는 코드로 입장하면 `.roomNotFound`를 던진다 | 빈 딕셔너리 |
| `membersByRoom` | 방 id → 참여자 목록. 방 상세 화면의 참여자 구성을 정한다 | 빈 딕셔너리 |
| `coverOptions` | 커버 수정 화면이 보여 줄 스티커 · 색 선택지 | `.preview` |
| `latency` | 모든 호출 앞에 넣는 대기 시간. 데모 앱이 로딩 화면을 보여 줄 때 쓴다 | `.zero` |
| `failure` | 넣으면 모든 호출이 이 오류를 던진다. 데모 앱이 실패 화면을 보여 줄 때 쓴다 | `nil` |

**서버와 같은 결과를 만드는 방식**

- **방 만들기**: 서버가 정하는 값(id, 촬영 중 상태, 인원 1명, 찍은 사진 0장, 생성 시각, 30일 뒤 만료 시각)을 저장소가 채운다.
  만든 방은 목록 맨 앞에 넣는다. 홈으로 돌아왔을 때 방금 만든 방이 맨 위에 보이게 하기 위해서다.
- **id는 음수다**: -1000부터 하나씩 줄여 가며 붙인다. 서버는 항상 양수 id를 주므로, 음수 id는 "서버가 발급하지 않은 데이터"라는 표시가 된다.
  Xcode 프리뷰용 방(-1 ~ -3), 샘플 방(-10번대)과 번호가 겹치지 않는다.
- **방 상세의 초대 코드**: `inviteCodes`에 등록된 방이면 그 코드를 돌려준다.
  등록되지 않은 방(데모 앱에서 "방 만들기"로 방금 만든 방)은 발급해 줄 서버가 없으므로, id로 일곱 자리 코드를 만든다(예: id -1000 → `"0001000"`).
- **촬영 가능한 방 목록(`shootableRooms()`)**: 목록 중 촬영 중 상태인 방만 돌려준다. 서버의 기준과 같다.
- **입장 · 인화 완료 확인 · 이름 변경 · 커버 수정**: 목록 안의 해당 방을 새 값으로 바꾼다.
  서버는 이런 변경을 다음 목록 조회 결과에 반영한다. InMemory 구현은 메모리의 목록을 바로 고쳐서 같은 결과를 낸다.
- **커버 수정(`updateCover`)**: 스티커 id와 색 id를 `coverOptions`에서 찾아 커버를 만든다.
  스티커를 고르고 색 id를 생략하면 팔레트의 첫 색을 쓴다. 스티커 id가 없으면 색은 무시하고 사진만 커버에 넣는다.
  선택지에 없는 id를 넘기면 `.unknown`을 던진다(서버라면 잘못된 요청으로 거절할 상황이다).
  없는 방이면 `.roomNotFound`를 던진다.

**actor로 만든 이유.** `RoomRepository`는 여러 작업에서 동시에 불릴 수 있어야 한다(`Sendable`).
그런데 이 구현은 방 목록을 계속 바꾼다. 동시에 바꿔도 안전하려면 actor가 필요하다.
actor 안에서는 `await`로 멈춘 사이에 다른 호출이 끼어들어 상태를 바꿀 수 있다.
그래서 기다리는 일(대기 시간, 실패 확인)은 메서드 맨 앞의 `waitAndCheckFailure()` 한 곳에서만 하고,
그 뒤로는 `await` 없이 상태를 읽고 바꾼다.

### `struct InMemoryRoomCoverImageUploader: RoomCoverImageUploader`

커버 사진을 실제로 올리지 않고, `https://example.com/cover/<무작위 값>.jpg` 형태의 URL을 돌려준다.
- 이 URL에는 실제 사진이 없다. 커버 수정 화면은 원래 방금 고른 사진 데이터를 그리고 URL을 다시 내려받지 않으므로,
  사진이 없는 URL이어도 데모 앱 화면이 깨지지 않는다.
- 생성자 `init(failure:)`에 오류를 넣으면 업로드가 그 오류를 던진다. 저장 실패 화면을 보여 줄 때 쓴다.

### `actor InMemoryPrintNoticeRepository: PrintNoticeRepository`

방마다 "인화 완료 안내를 봤는지"를 메모리에 기록한다.
- 생성자 `init(seenRoomIDs:)`에 이미 본 방 id를 넣어 둘 수 있다. 비워 두면 아직 어느 방의 안내도 보지 않은 상태로 시작한다.
  RoomDetailFeatureDemo는 `--state printNotice`일 때만 비워 둔다.
- 앱을 끄면 기록이 사라지므로, 데모 앱을 다시 켤 때마다 안내부터 다시 볼 수 있다.

### `enum RoomSamples`

HomeFeatureDemo가 보여 줄 방 목록과 초대 코드다. RoomDetailFeatureDemo와 CameraFeatureDemo는 각자 데모 앱 안에서 방을 만들어 쓴다.

| 이름 | 내용 | HomeFeatureDemo의 `--state` |
| :-- | :-- | :-- |
| `mixed` | 촬영 중인 방과 촬영이 끝난 방이 섞인 목록 | `default` · `loading` · `error` |
| `shootingOnly` | 촬영 중인 방만 있는 목록 | `shooting` |
| `completedOnly` | 촬영이 끝난 방(인화 대기 · 인화 완료)만 있는 목록 | `printed` |
| `inviteCode` | 디자인 시안(Zeplin 화면)에 적힌 초대 코드 `1928121` | — |
| `inviteCodes` | `inviteCode` → 촬영 중인 방 id 대응표. `InMemoryRoomRepository`의 `inviteCodes`에 넣는다 | — |

- **`RoomDomain`의 `RoomCard.previewXxx`와 다른 점**: 그쪽은 Xcode 프리뷰용이라 네트워크를 쓰지 않도록 사진 URL이 비어 있다.
  이쪽은 사진 URL이 채워져 있다. 인화 카드는 사진이 있어야 여러 장이 쌓인 모습과 남은 장수를 나타내는 "+N" 표시가 그려지므로, 시안과 대조하려면 이쪽이 필요하다.
- 사진은 picsum(무료 샘플 이미지 서비스)의 고정 URL이고, 날짜도 고정값이다. 그래서 데모 앱을 다시 켜도 같은 화면이 나온다.
  단, 인화 대기 방의 인화 완료 시각은 카운트다운이 줄어드는 모습을 보려고 실행 시각 기준으로 잡는다(켤 때마다 2:15:32에서 시작).
- 촬영 중인 방에는 스티커 커버가 들어 있다. 홈 카드의 스티커 커버를 시안과 대조하기 위해서다.

## 의존성

- **이 모듈이 의존**: `RoomDomain`(저장소 인터페이스 · 엔티티 · 오류 타입)
- **이 모듈에 의존**: `HomeFeatureDemo` · `RoomDetailFeatureDemo` · `CameraFeatureDemo`의 합성 루트.
  배포용 앱(`CHALLAApp`)과 Feature 모듈은 의존하지 않는다.

## 테스트

### 무엇을 확인하나

데모 앱은 이 InMemory 구현을 서버 대신 쓴다. 그래서 InMemory 구현이 서버와 다르게 동작하면,
데모 앱에서 본 화면이 실제 앱과 달라진다. 테스트는 **InMemory 구현이 서버와 같은 결과를 내는지**를 확인한다.

**`InMemoryRoomRepositoryTests` — 방 저장소**

| 상황 | 확인하는 것 |
| :-- | :-- |
| 처음 목록 조회 | 넣어 둔 방들이 순서 그대로 나온다 |
| 방 만들기 | 입력한 이름 · 장수가 들어가고, 서버가 정할 값(촬영 중 상태, 인원 1명, 사진 0장, 음수 id)을 저장소가 채운다 |
| 방을 만든 뒤 목록 조회 | 만든 방이 목록에 남는다. 여러 번 만들면 최근 방이 맨 앞에 오고 id가 서로 다르다 |
| 초대 코드로 입장 | 인원이 1명 늘고, 다시 조회한 목록에도 늘어난 인원이 보인다. 등록되지 않은 코드는 `.roomNotFound`를 던진다 |
| 방 상세 조회 | 등록된 방은 등록된 초대 코드를, 등록되지 않은 방은 id로 만든 일곱 자리 코드를 돌려준다 |
| 참여자 조회 | 생성자에 넣은 참여자가 그대로 나온다 |
| 인화 완료 확인 | 그 방의 확인 시각만 채워지고, 다른 방은 그대로다 |
| 이름 변경 | 제목만 바뀌고, 같은 방의 다른 값은 그대로다 |
| 없는 방에 대한 요청 | 상세 · 참여자 · 인화 완료 확인 · 이름 변경 모두 `.roomNotFound`를 던진다 |
| `failure`를 넣은 경우 | 방 목록 · 생성 · 입장 · 상세 · 참여자 · 인화 완료 확인 · 이름 변경이 모두 그 오류를 던진다 (데모 앱은 이 동작으로 실패 화면을 띄운다) |
| 촬영 가능한 방 목록 | 촬영 중 상태인 방만 나온다 |

**`InMemoryRoomCoverTests` — 커버 수정과 커버 사진 업로드**

| 상황 | 확인하는 것 |
| :-- | :-- |
| 커버 선택지 조회 | 생성자에 넣은 선택지가 나오고, 넣지 않으면 `.preview`가 나온다 |
| 스티커 · 색을 골라 저장 | 선택지에서 찾은 스티커 · 색으로 커버가 바뀌고, 방의 다른 값은 그대로다 |
| 색을 고르지 않고 저장 | 팔레트의 첫 색이 들어간다 |
| 사진 · 스티커 · 색을 모두 비우고 저장 | 빈 커버가 된다 |
| 선택지에 없는 스티커 · 색 id | `.unknown`을 던진다 |
| 없는 방 | `.roomNotFound`를 던진다 |
| `failure`를 넣은 경우 | 선택지 조회와 커버 저장 모두 그 오류를 던진다 |
| 커버 사진 업로드 | `https://example.com/cover/…jpg` 형태의 URL이 나오고, 호출할 때마다 다르다. `failure`를 넣으면 그 오류를 던진다 |

`RoomSamples`는 값만 선언한 것이라 테스트하지 않는다.

### 실행 방법

```bash
mise exec -- tuist test RoomTestingTests
```

시뮬레이터 없이 도는 Swift Testing 유닛테스트다.

스킴 이름은 `RoomTesting`이 아니라 `RoomTestingTests`로 적어야 한다.
Tuist가 이 모듈의 테스트를 `RoomTesting` 스킴에 넣지 않고 `RoomTestingTests` 스킴을 따로 만들기 때문이다.
`tuist test RoomTesting`으로 실행하면 테스트를 하나도 돌리지 않고 성공으로 끝난다.
CI는 `tuist test`로 바뀐 코드에 영향받는 모듈의 테스트를 돌린다. 그래서 이 모듈이나 RoomDomain이 바뀌면 이 테스트도 실행된다.
