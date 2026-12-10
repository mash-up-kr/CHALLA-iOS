# RoomDetailFeature

## 레이어와 책임

**Feature 레이어**. 방 상세 화면 — 제목·슬롯 그리드, 참여자 아바타와 초대 코드 팝오버,
인화 카운트다운을 그린다. 처음 들어온 기기면 팝오버를 열어 초대 안내 툴팁을 붙이고,
인화 대기 방이면 토스트로 알린다 (이슈 #57 · #99).
인화가 끝난 방에 처음 들어오면 그리드 대신 인화 완료 안내(필름 화면)를 먼저 띄운다 (이슈 #102).

`RoomDomain`·`PhotoDomain`의 UseCase만 주입받고(규칙 2), 화면 전환(뒤로가기·촬영·채팅)은
전부 `delegate`로 App에 알린다(규칙 3).

방 설정 화면(이름 수정 드로어 포함)도 이 모듈이 갖는다 — 상세에서만 들어가는 화면이라
별도 Feature로 쪼개지 않았다 (#82). 설정에서만 들어가는 커버 이미지 수정 화면도 같은 이유로 여기 둔다 (#107).

**사진 찍기는 요청만 올리고 준비는 App이 한다.** 버튼을 누르면 로딩으로 바뀌고
`delegate(.shootRequested(roomID))`가 나간다. 촬영 가능 방 목록·필터(LUT 포함)·카메라 권한 준비는
카메라를 띄우는 `MainFeature`가 하고, 끝나면 `shootPreparationFinished(alert)`로 결과를 돌려준다 —
성공이면 `nil`이라 로딩만 풀리고, 실패면 실려 온 얼럿(권한이면 설정 앱으로, 조회 실패면 그 문구)을 띄운다.
준비 중 재탭은 여기서 막는다(`isPreparingShoot`). 준비 중에 이 화면을 나가면 App이 준비를 버린다.
준비 규칙은 홈의 촬영 뱃지와 같다 — 상세는 `CameraFeature/MODULE.md`의 '진입 준비'.

두 도메인을 함께 쓰는 이유: 방 상세 API(`GET /rooms/{id}`)는 사진 URL을 주지 않고
대표 이미지 한 장만 준다. 그리드를 채울 사진은 `GET /photos`가 유일한 출처라
`PhotoDomain`의 조회를 쓴다 (`docs/ARCHITECTURE.md`의 "결과 목록은 RoomDetailFeature로 흡수").

## 화면이 갈리는 기준

기준이 둘로 나뉜다 — 하나만 보고 판단하면 어긋난다.

| 영역 | 기준 | 규칙 |
| :-- | :-- | :-- |
| 슬롯 그리드 | **사진 개수** | 찍힌 자리는 사진, 남은 자리는 빈 칸. 사진은 인화 완료면 선명하게, 그 전이면 블러 |
| 하단 동작 | **방 상태** | 촬영 중은 채팅+사진 찍기, 인화 대기는 채팅+카운트다운, 인화 완료는 채팅 버튼 가운데. 셋 다 뒤에 투명→검정 그라데이션. 인화 완료 안내 필름이 떠 있는 동안은 숨김 |
| 인화 완료 안내 | **방 상태 + 노출 기록** | 인화 완료 + 이 방에서 아직 안 봤으면 그리드 대신 필름 화면 |

촬영 중에 찍은 사진도 블러로 보인다(기획 확인) — 그래서 그리드는 상태가 아니라 사진 유무로 갈린다.

## 공개 API

### RoomDetailFeature (리듀서)

- `State(room:highlightsNewestPhoto:)` — 홈에서 받은 `Room`을 품고 시작한다. 첫 프레임부터 제목·슬롯 그리드가 그려지고,
  초대 코드·참여자·사진은 진입 후 조회로 채운다
  - `room` · `detail`(초대 코드+참여자) · `photos` · `detailLoad` · `isInvitePopoverPresented` ·
    `isInviteGuidePresented`(첫 진입 툴팁) · `isSharePresented`(공유 시트) · `toast` ·
    `hasShownPrintWaitingToast` · `alert`
- `highlightsNewestPhoto` — 촬영을 마치고 들어온 경로(App이 카메라의 `captureFinished`를 받아 조립)에서만 켠다.
  사진이 도착하면 **마지막 한 장**의 테두리를 테마색으로 1초간 두르고 거둔다 (시안 '4.촬영 이후 상세 화면 강조 효과').
  서버 응답에 새 사진의 id가 없어 순서(마지막 = 방금 올린 것)로 짚는다. 한 번 강조하면 꺼져서 재조회로 되풀이되지 않는다
- `Action.delegate` — `closeTapped` · `settingsTapped`(설정 화면 요청 — App이 조립) ·
  `shootRequested(Room.ID)`(촬영 요청 — App이 준비한다) · `chatTapped` ·
  `photoTapped(Photo.ID)`(사진 슬롯 탭 → 사진 상세)
- `isPreparingShoot` — 촬영 준비 중. 사진 찍기 버튼이 로딩으로 바뀐다
- `Action.shootPreparationFinished(AlertState<Action.Alert>?)` — App이 촬영 준비를 마치고 보낸다. 실패면 띄울 얼럿이 실려 온다
- `isPrintNoticePresented` — 인화 완료 안내를 띄우고 있는지. 참이면 그리드 대신 필름 화면을 그린다
- `downloadAll` — 전체 다운로드 상태(`idle` / `running(completed:total:)`).
  인화 완료 방의 하단 버튼이 이 값을 그린다: 받는 중에는 `12/24 저장 중`, 끝나면 원래 문구로 돌아간다.
  버튼을 잠그지 않는다 — 앱은 사진첩에서 지워졌는지 알 수 없어 잠그면 다시 받을 길이 막힌다.
  사진첩 권한 거부는 설정으로 보내는 얼럿으로 알린다
- 저장 중에 뒤로가기를 누르면 바로 닫지 않고 **확인 드로어로 멈출지 먼저 묻는다** — 중간까지 받은 사진은
  사진첩에 남고, 다시 받으면 그 장들이 중복되기 때문이다.
  되돌리기 어려운 동작은 드로어(`CHALLADrawer`), 얼럿은 조회·저장 실패 안내 전용이다
- `toast` — 안내 문구와 뜨는 자리(`top`/`bottom`)를 함께 들고 다닌다.
  초대 코드 복사는 상단(시안), 전체 다운로드 완료는 방금 누른 버튼 가까이인 하단에 뜬다
- 진입 시 상세와 사진을 병렬 조회한다. 방 상태로 거르지 않는다 — 촬영 중에도 찍은 사진이 필요하고,
  거르면 홈에서 받은 상태가 낡은 경우를 따라잡는 분기가 더 생긴다
- 상세 조회가 실패하면 홈과 같은 방식으로 얼럿을 띄운다("다시 시도" / "확인").
  다시 시도해도 실패하면 얼럿이 또 뜬다 — 성공할 때까지 복구 경로가 남는다
- 사진만 실패하면 얼럿을 띄우지 않는다. 상세가 성공했으면 화면 대부분이 그려져 있고,
  상세까지 실패했다면 그 얼럿의 "다시 시도"가 사진도 함께 부른다
- 상세 조회가 성공했고 방이 인화 완료면 확인을 서버에 기록한다(`CheckPrintCompletionUseCase`) —
  다음 홈 조회부터 이 방이 하단 "인화 완료" 목록으로 옮겨진다
  - 홈이 아니라 상세가 부르는 이유: 화면 전환으로 홈 State가 사라지면 걸어 둔 이펙트도
    취소돼 요청이 유실됐다. 도착한 화면이 부르면 수명이 요청과 같이 간다
  - 실패해도 알리지 않는다 — 다음 진입에서 다시 기록된다. 같은 상세에서 두 번 보내지 않게
    `hasReportedPrintCompletionCheck`로 1회 제한
- 첫 상세 성공에 한 번, 이 기기에서 처음 들어왔는지 확인해 처음일 때만 팝오버를 열고 툴팁을
  붙인다(`ShouldShowInviteGuideUseCase`) — 참여자 바가 그려진 뒤라 여는 모션이 보이고, 조회가
  실패한 화면 뒤에 열림 상태가 남지 않는다. 팝오버가 어떤 경로로든 닫히면 툴팁을 내리고
  본 것으로 기록한다(`MarkInviteGuideSeenUseCase`) — 기록은 기기에만 남는다
- 인화 대기 방은 상세 응답 시점에 토스트("인화 대기 중이에요!…")를 띄운다. 화면당 한 번 —
  알람 재조회가 같은 대기 응답을 줘도 다시 띄우지 않는다
- 공유 아이콘을 누르면 시스템 공유 시트를 연다 — 시트에는 초대 링크(`InviteLink.url`)가 실리고,
  딤·닫기는 시스템이 관리해 리듀서는 열림 Bool(`isSharePresented`)만 소유한다

#### 인화 완료 안내 (1회성)

- 인화 완료 방 + `ShouldShowPrintNoticeUseCase`가 참이면 그리드 대신 `PrintNoticeView`를 띄운다.
  기록은 방마다 남는다 — 다른 방에 처음 들어가면 그 방에서 다시 뜬다
- **사진이 도착한 뒤에 확인한다.** 필름에 실을 것이 없는 채로 띄우면 빈 필름이 나온다.
  그래서 확인은 상세·사진 응답 양쪽에서 걸되(어느 쪽이 먼저 오는지는 이펙트 순서에 달렸다)
  `didCheckPrintNotice`로 한 번만 묻는다. 사진 조회가 끝내 실패하면 안내는 뜨지 않고
  기록도 남지 않아 다음 진입에 다시 뜬다
- **기록은 닫을 때 남긴다.** 띄우자마자 남기면 앱이 강제 종료된 사용자는 안내를 못 본 채 놓친다
- 인화 대기로 들어왔다가 화면에서 완료로 넘어간 경우(카운트다운 0초 → 재조회)도 같은 경로로 뜬다

### RoomDetailView

- `RoomDetailView(store:)` — `@ViewAction`으로 뷰 액션을 보낸다
- 카운트다운은 State에 두지 않는다. `TimelineView`가 `photoPrintCompletedAt`에서 매초 계산한다 —
  초마다 상태를 바꾸면 화면 전체가 다시 그려지고 테스트에 타이머가 섞인다

### RoomSettingsFeature / RoomSettingsView (`Sources/Settings/`)

- `State(roomID:title:)` — 방 이름 행의 값과 이름 수정 드로어(`@Presents rename`)를 든다.
  이름 수정이 성공하면 행 값이 갱신된다
- `Action.delegate` — `closeTapped`(뒤로) · `coverEditRequested`(커버 수정 화면 요청 — App이 조립)
- 상세 ↔ 설정 전환은 App이 한다. 돌아갈 때 App이 설정의 최신 제목으로 `Room`을 다시 조립해
  (`Room.renamed(to:)`) 재조회가 오기 전에도 새 이름이 보인다

### RenameRoomFeature / RenameRoomDrawer

- `State(roomID:title:)` — 현재 이름이 미리 채워진다. `canSubmit`은 요청 중이 아니고
  규칙에 맞는 이름이며 실제로 달라졌을 때만 참이다
- 타이핑은 `BindingReducer`가 20자로 자르고, 제출은 `UpdateRoomTitleUseCase`가 규칙을 적용한다 —
  방 만들기와 같은 규칙(`RoomNameRule`) 하나를 쓴다
- 성공하면 `delegate(.renamed(정제된 이름))`만 보낸다 — 행 값 갱신과 드로어 닫기는 부모(방 설정)가 한다

### RoomCoverEditFeature / RoomCoverEditView (`Sources/CoverEdit/`)

- `State(roomID:title:memberCount:cover:)` — 제목·인원은 미리보기 카드에 그리기만 하고, `cover`는 진입 시점의
  `Room.cover`(서버 값)다
  - `options`(색·스티커 목록, 진입 후 조회) · `cover`(화면이 그리는 값) · `savedCover`(진입 값, 저장 성공 시 갱신) ·
    `localImageData`(방금 고른 사진 바이트) · `selectedColor`(칩 선택) · `isUploadingPhoto`(사진 업로드 중) ·
    `isSaving`(뒤로가기 저장 진행 중) · `isPhotoPickerPresented` · `photoPickerItem` · `toast` · `alert`(저장 실패)
  - `hasChanges`(computed) — `cover != savedCover`. App(`MainFeature`)이 스와이프로 닫힐 때 대신 저장할지 판단하는 데 쓴다
- `Action.delegate` — `closeTapped`(뒤로). 설정 ↔ 커버 전환은 App이 하고, 돌아갈 때 `savedCover`를
  `Room.withCover(_:)`로 방에 되돌려 넣는다
- **뒤로가기 때 한 번 저장한다.** 완료 버튼이 없다 — 색·스티커·X 버튼·사진 선택은 `cover`만 바꾸고 저장하지 않는다.
  `backButtonTapped`는 순서대로 판단한다:
  1. `isUploadingPhoto`면 "사진을 올리는 중이에요. 잠시만 기다려 주세요" 토스트만 띄우고 나가지 않는다 —
     화면이 사라지면 업로드 이펙트가 취소돼 URL이 유실된다
  2. `isSaving`이면 무시한다 (뷰는 `isSaving` 동안 화면 전체를 `.disabled`로 잠그고 상단 바에 `CHALLALoadingDots`를 얹는다)
  3. `hasChanges`가 아니면 바로 `delegate(.closeTapped)`
  4. 변경이 있으면 그 시점의 `cover`로 `RoomCoverDraft`(사진 URL · 스티커 id · 색 id)를 만들어 `UpdateRoomCoverUseCase`를
     부른다. 성공하면 `savedCover`를 갱신하고 `delegate(.closeTapped)`. 실패하면 얼럿 "커버를 저장하지 못했어요" —
     "다시 시도"는 저장을 다시 부르고, "저장 안 함"은 `cover`를 `savedCover`로 되돌리고 `localImageData`를 버린 뒤 나간다
  - 스와이프로 닫히면 이 순서를 거치지 않는다. App(`MainFeature`)이 `popFrom`에서 `hasChanges`면 대신 저장한다 —
    스와이프를 막지는 않으므로 업로드 중에 스와이프하면 그 사진은 실리지 않는다 (`CHALLAApp/MODULE.md`)
- 색은 스티커가 있을 때만 서버에 실린다. 스티커 없이 색을 탭하면 `selectedColor`만 바뀐다 —
  다음에 붙이는 스티커가 그 색을 쓴다. 스티커가 있으면 그 스티커의 색을 바꾼다. 같은 색을 다시 탭하면 아무 일도 없다.
  스티커는 같은 것을 다시 탭하면 빠지고, 다른 것을 탭하면 교체된다
- 색·스티커 목록은 서버(`GET /rooms/cover-options`)가 준다 — `FetchRoomCoverOptionsUseCase`. 조회에 실패하면
  "커버 옵션을 불러오지 못했어요" 토스트만 띄우고 재시도하지 않는다(뒤로 나갔다 들어오면 다시 조회).
  옵션은 편집과 무관하므로 편집이 시작돼도 취소하지 않는다.
  스티커 그림은 앱이 갖지 않는다 — 서버 `imageURL`(SVG)을 디자인 시스템의 `CHALLAVectorImage`가 도형으로 받아 선택한 색(`CHALLAColor.parsed(hex:)`)으로 칠한다. 그림 주소가 없는 선택지는 셀을 그리지 않는다
- 사진은 카메라 버튼 → 사진첩 권한(`PhotoLibrary`) → `PhotosPicker`. 고른 사진은 `CoverImageEncoder`가
  카드 크기 여유분(400×532@3x)으로 줄여 JPEG로 인코딩한 뒤 `localImageData`에 넣고 화면에 바로 그린다.
  **업로드는 고른 즉시 한다** — `UploadRoomCoverImageUseCase`로 URL을 받아(`isUploadingPhoto`) `cover.imageURL`에 싣는다.
  뒤로가기 저장 한 번에 URL까지 실으려면 그때 이미 URL이 있어야 한다. `localImageData`는 저장 뒤에도 그대로 둔다 —
  방금 올린 사진을 다시 내려받지 않는다
  - 업로드 실패는 "사진을 올리지 못했어요"와 함께 `localImageData`를 버린다
  - 권한이 거부되면 "설정에서 사진 접근을 허용해 주세요", 읽기·인코딩 실패는 "사진을 불러오지 못했어요"
- X 버튼(`clearButtonTapped`)은 사진(로컬·서버)과 스티커를 함께 비운다 — 색은 다음 선택에 쓰이므로 남긴다.
  둘 다 없으면 무시. 올리던 사진이 있으면 업로드를 취소한다 — 늦게 온 URL이 지운 사진을 되살리지 않게
- `RoomCoverEditView(store:)` — 시안 '커버 이미지' 4장 + '스티커' 7장. 미리보기는 DS `CHALLARoomCard`의
  `.plain` 변형을 그대로 쓴다(홈 카드와 같은 층 구조라 결과가 홈에서 그대로 재현된다).
  사진은 `localImageData`가 있으면 `RoomCoverPhoto`로, 없으면 `cover.imageURL`을 `CHALLAAsyncImage`로 그린다.
  스티커 셀의 접근성 라벨은 목록 순번("스티커 1"…)이다 — 서버가 도안 이름을 주지 않는다(TODO: 이름이 생기면 교체)

### PrintNoticeView (internal)

- `PrintNoticeView(photos:onFinished:)` — 인화 완료 안내 화면. 모양과 당기는 동작만 맡고,
  노출 기록·화면 전환은 하지 않는다 (끝났다는 사실만 `onFinished`로 알린다)

**`ScrollView`를 쓰지 않는다.** 스크롤은 손가락 따라오기·관성·가상화를 공짜로 주지만
손을 뗀 시점을 알려주지 않는다 — 스크롤이 제스처를 가져가면 `onEnded`가 오지 않고,
iOS 17에는 이를 관찰하는 API가 없다(`onScrollPhaseChange`는 iOS 18).
"잡으면 멈추고 놓으면 이어서 내려간다"가 이 화면의 핵심이라 직접 다룬다.

- **`pulled` 하나가 필름과 툴팁을 함께 정한다.** 슬롯 밖으로 나온 필름 길이다.
  한쪽을 여백으로 옮기면 보간 방식이 달라 움직이는 동안 둘이 어긋난다 — 그래서 둘 다 `offset`이다
- 크기가 아니라 `offset`으로 움직인다. 크기를 애니메이션하면 매 프레임 배치를 다시 잡아 끊긴다
- **잘리는 창은 출구 아랫변에 고정한다.** 잘린 결과를 통째로 옮기면 출구와 필름 사이가 벌어져
  필름이 끊겨 보인다. 출구에 가려지는 부분(`filmHiddenByBezel`)은 아예 그리지 않는다
- **당길 곳을 알리는 튕김은 툴팁만 받는다.** 필름까지 움직이면 출구에서 밀려 나왔다
  들어가는 것처럼 보여 무겁다
- 튕김은 놓을 때 감쇠를 낮춰(bounce 0.7) 제자리를 여러 번 넘나들며 잦아든다.
  감쇠를 높이면 튕김이 아니라 밀림으로 보인다
- 당기는 동안 손가락을 1:1로 따라온다. `minimumDistance: 0`이라 **누르기만 해도** 반응한다 —
  값을 주면 내려가는 필름을 누르는 것만으로는 못 세운다
- 손을 뗐을 때 72pt 넘게 나와 있으면 나머지가 이어서 내려가고(1,700pt/초, 0.6~4초),
  아니면 스프링으로 되감긴다. 중간에 잡으면 그 자리에 서고, 떼면 다시 이어진다
- 내려가는 곡선은 `.linear`다. 곡선이면 중간에 잡았을 때 지금 자리를 역산해야 한다 —
  일정 속도라 `RunInFlight.position(at:)`이 지난 시간만으로 구한다
- 중간에 잡아 멈춘 움직임도 완료 통보가 온다. `runID`로 걸러내지 않으면 잡고 있는 동안 화면이 닫힌다
- **사진이 실린 뒤에 튕긴다.** 로딩 중에 움직이면 이미지가 하나씩 채워지며 필름이 변하는 것처럼 보인다.
  4초 안에 안 실리면(오프라인 등) 그냥 시작한다
- 안내가 끝나면 받아 둔 사진을 놓는다(`onDisappear`). 붙들고 있으면 로더 캐시가 같은 이미지를
  비우려 해도 해제되지 않는다 — 72장이면 70MB쯤 된다
- 필름에는 **인화된 사진을 전부** 싣는다. 칸 하나가 이미지 한 장이라 72칸도 가볍다
- 사진 순서는 뒤집어 싣는다. 필름은 아래쪽 끝부터 빠져나오므로, 뒤집어야 먼저 찍은 사진이 먼저 보인다

### FilmFrame · FilmPerforation (internal)

- **`CHALLAAsyncImage`를 쓰지 않는다** (이미지 로딩 규칙의 예외). 그쪽은 칸이 화면에 나타난 뒤에
  사진을 받기 시작하고 0.25초에 걸쳐 서서히 나타내는데, 이 필름은 칸 하나가 0.3~0.5초 만에 지나가
  **사진이 다 나타나기 전에 화면을 벗어난다**. 받아오는 창구는 그대로 `ImageLoader`다
- 칸 안의 사진은 `Color.clear`가 크기를 잡고 그 위에 얹는다 (`CHALLAFilmCard`와 같은 방식).
  사진을 그대로 넣으면 `scaledToFill`로 넘친 크기가 칸 크기가 돼 이미지를 한 번 더 받아온다
- 천공은 필름 전체를 잇는 기둥으로 그린다. 구멍 간격(24)이 칸 높이(151.25)로 나누어떨어지지 않아
  칸마다 나눠 그리면 경계에서 어긋난다

### ActivityShareSheet

- 시스템 공유 시트(`UIActivityViewController`)의 SwiftUI 래퍼 (internal).
  `ShareLink`는 자기 버튼으로만 열 수 있어, 디자인 시스템 콜백 → 리듀서 → State로 여는
  이 화면에서는 컨트롤러를 직접 감싼다. 다른 화면이 쓰게 되면 공용 모듈로 승격한다
- 클립보드 복사(`CopyToPasteboard`)는 #100에서 삭제했다 — 공유 시트 안의 복사가 같은 일을 한다

## 의존성

- **이 모듈이 의존**: `RoomDomain` · `PhotoDomain` ·
  `PhotoLibrary`(사진첩 권한) · `CHALLAImageKit`(커버 사진 다운샘플) ·
  `ComposableArchitecture` · `CHALLADesignSystem`
- **이 모듈에 의존**: `CHALLAApp`(조립) · `RoomDetailFeatureDemo`(데모)

## 알려진 미구현

- **인화 완료 안내의 연출 세부** — 시안에 안내 움직임의 폭·횟수, 당기는 문턱이 정해져 있지 않다.
  현재 값(14pt 2회 · 문턱 72pt)은 눈으로 잡은 것이라 디자이너 검수로 확정한다.
  내려가는 속도는 이제 상수가 아니라 스크롤의 감속이 정한다
- **빠르게 내려갈 때의 사진 로딩** — 보이는 칸만 받으므로, 손을 세게 뿌리면 뒤쪽 칸이
  검은 필름으로 지나갈 수 있다. 필요해지면 스크롤 위치보다 앞선 칸을 미리 받는 처리를 넣는다
- **카운트다운 0초 도달 뒤 서버 전환 지연** — 0초에 도달하면 상세·사진을 재조회한다
  (완료 예정 시각에 한 번 깨어나는 알람 이펙트). 재조회 결과가 여전히 인화 대기면
  `0:00:00`을 유지하고 알람은 다시 걸지 않는다 — 그 공백의 처리(재시도 간격 등)는 기획 확인 필요

## 테스트 실행 방법

```bash
mise exec -- tuist test RoomDetailFeature
```

TCA `TestStore`로 리듀서를 검증한다 — 진입 조회(상세+사진), 실패 얼럿과 재시도,
공유 시트 열림, 인화 대기 토스트 타이머(`TestClock`), delegate 위임, 카운트다운 표기 규칙.
`RoomDetailInviteGuideTests`는 첫 진입 안내와 인화 대기 토스트를 본다 — 팝오버 자동 열림,
닫으면 기록, 이미 봤으면 없음, 토스트 1회 제한. `RoomDetailShootEntryTests`는 촬영 진입만 따로 본다 — 준비 중 표시와 촬영 요청, 재탭 무시, 준비 완료 시 로딩 해제,
실패 얼럿과 설정 열기. 준비 자체는 `MainShootEntryTests`(CHALLAApp)와 `ShootPreparationTests`(CameraFeature)가 본다.
`RoomDetailPrintNoticeTests`는 인화 완료 안내의 노출·기록 규칙을 본다 — 첫 진입에 뜨는지,
이미 본 방·사진 없는 방·촬영 중인 방에서는 안 뜨는지, 닫으면 기록하는지, 닫은 뒤 재조회에 다시
안 뜨는지. 어느 응답이 먼저 오는지는 이펙트 순서에 달려 있어 액션 순서 대신 조회가 끝난 상태를 본다.
커버 수정은 두 파일로 나뉜다 — `RoomCoverEditFeatureTests`가 편집(옵션 조회·색·스티커·사진 권한·X 버튼),
`RoomCoverEditSaveTests`가 사진 업로드와 뒤로가기 저장(실패 얼럿·재시도·저장 안 함)을 본다.

화면 확인은 데모앱으로 한다. 상태별로 실행 인자를 받는다:

```bash
xcrun simctl launch booted com.challa.roomdetailfeature.demo \
  --screen detail \
  --state <shooting|shootingPartial|printWaiting|printed|printNotice|invite|inviteGuide|error> \
  [--photos <장수>]   # 인화가 끝난 방의 사진 장수 (기본 72). 장수가 필름 길이와 시간을 정한다
xcrun simctl launch booted com.challa.roomdetailfeature.demo \
  --screen coverEdit --state <empty|sticker|stickerImage|permissionDenied|saveError>
```

커버 수정의 앞 셋은 시안 3장에 대응하고(`stickerImage`는 번들의 `DemoCoverPhoto.jpg`를 `localImageData`에 시드 —
서버가 없어 URL 사진은 못 그린다), `permissionDenied`는 카메라를 눌렀을 때의 권한 토스트,
`saveError`는 스티커를 고른 뒤 뒤로가기를 눌렀을 때의 저장 실패 얼럿(사진은 업로드 실패 토스트)을 재현한다. 옵션은 `RoomCoverOptions.preview`,
저장소는 `InMemoryRoomRepository` + `InMemoryRoomCoverImageUploader`라 앱을 다시 켜면 초기 상태로 돌아간다.

데모앱에는 카메라 화면이 없어 사진 찍기는 진입 요청(delegate)까지가 끝이다 —
버튼이 로딩으로 바뀌었다 풀리는 것까지만 보인다. 권한도 값으로 갈아끼워 시스템 팝업이 뜨지 않는다.

## 방 참여 실시간 반영 (추가)

참여 이벤트를 **신호로만** 쓰고 참여자 목록은 `fetchRoomDetailUseCase`로 다시 조회한다 —
이벤트 페이로드에 참여자의 user id가 없어서 그것만으로 `RoomMember`를 만들면 재입장·중복 참여에서 어긋난다.

재조회는 `detailLoad`를 건드리지 않고, 실패해도 얼럿을 띄우지 않는다(배경 조회라 사용자가 부른 적이 없다).
토스트는 이 화면이 아니라 앱 루트(`RootFeature`)가 띄운다 — 어느 화면에 있든 보여야 하기 때문이다.
