# 구현 계획 — 인터넷 동영상 불러오기/재생/저장 + '가져오기' 내장

> 상위 전략·근거: [`ALL_VIDEO_STRATEGY.md`](./ALL_VIDEO_STRATEGY.md) (특히 2026-07 재조사 §0.1, 신규 요구 §0.2).
> 이 문서는 **"무엇을 어떤 파일에 어떻게"** 를 정하는 실행 계획이다. 작성 2026-07-19.
> 커밋/배포는 사용자가 명시 지시할 때만. **2026-07-19 구현 착수** — 아래 "진행 현황" 참조.

---

## 진행 현황 (2026-12-06)

### ✅ 2026-12-06 완료
- **F1·F2·F3 통합** — worktree 결과를 메인에 반영, `main.dart` 배선(툴바 "브라우저에서 가져오기", 공유/트레이/클립보드/Ctrl+Alt+V → `_addFromUrl`), Windows 실행 확인(Ctrl+Alt+V 로 추가·재생). Windows 빌드에 `nuget.exe` 필요(README).
- **P1-CACHE** — `lib/services/extraction_cache.dart`(URL 자체 만료 시각/기본 20분 TTL), `board_controller` 403/410 자동 재추출 + 같은 위치 재개(2분 내 재실패만 오류). libmpv 가 "Failed to open" 만 주므로 `streamRefused()` 로 재요청해 판별. 캐시분이 403 이면 위장 프록시로 오인하지 않고 먼저 재추출. 로컬 서버로 실기 검증.
- **P2-DRM** — `lib/services/drm_detector.dart`, 재생·다운로드 전 차단(일반 AES-128 통과). 실기 검증.
- **P2-HDR** — `Media(httpHeaders: {Referer})`, `MediaItem.referer`(인앱 브라우저 가져오기분). 실기 검증.
- **P2-DB** — drift(`lib/services/db/app_database.dart`, LibraryEntries/DownloadRecords), `LinkStore` DB 전환 + links.json 1회 이전(.bak), `url_normalizer.dart`(추적 파라미터·youtu.be/shorts), 썸네일 로컬 캐시(app-support/thumbs). ExtractionCache 는 수명이 짧아 메모리 유지(DB 테이블 생략).
- **P1-DL** — `lib/services/download_manager.dart`(동시 2, 일시정지/이어받기/취소, 재시작 시 중단분 paused + 이어받기 스낵바), 진행형 `.part`+Range, HLS/DASH 세그먼트 체크포인트, yt-dlp `--continue`. `lib/widgets/downloads_page.dart`, 기존 모달 → 큐.

### ⏳ 남은 작업
- **P1-STORE** Android 저장 2모드(앱 내 보관 vs MediaStore) — 실기기 필요
- **P2-FFMPEG** ffmpeg self-heal · **P2-DEP** media_kit_video 2.x 상향(현재 1.3.1) · **P3-UPD** yt-dlp 주기 업데이트 · (선택) P3-ANDROID-YTDLP
- webview_flutter 기반 `webview_player_page.dart` → 인앱 브라우저 이관
- 실기기: Android 공유 받기, 인앱 브라우저 롱프레스 가져오기

---

## 진행 현황 (2026-07-19)

### ✅ 완료 — 메인 트리 (`dart analyze` 신규 이슈 0)

- **P0-2 로그 URL 토큰 마스킹** — `lib/services/app_log.dart`: `AppLog.log()` 중앙에서 `maskText()` 적용(호출부 수정 없이 전 로그 커버). `maskUrl()`/`maskText()`가 민감 쿼리키 값을 `***`로.
- **P0-3 yt-dlp JS 런타임 진단** — `lib/services/ytdlp.dart`: `YtDlpStatus`/`ytDlpStatus()`(버전 + deno/node/quickjs PATH 탐지). `lib/widgets/settings_page.dart`: 설정 › **동영상 엔진** 상태 배지.
- **P1a Deno self-heal + `--js-runtimes` 주입** — `ytdlp.dart`: `ensureJsRuntimeAvailable()`/`_provisionDeno()`(공식 Deno zip 1회 다운로드 → `archive`로 해제 → app-support/bin), 4개 yt-dlp 호출부에 `_jsRuntimeArgs()` 주입. 설정에 "YouTube 완전 지원 준비"(진행률) 버튼. `pubspec.yaml`에 `archive: ^3.6.1`.
- **P0-1 포지셔닝·DRM 고지·최초 동의** — `lib/models/app_settings.dart`: `consentAt`. `lib/main.dart`: 최초 실행 1회 고지 다이얼로그(비-dismiss). `settings_page.dart`: 동의 시각. `README.md`: "모든 동영상"→"폭넓은" 완화 + DRM 미지원·JS 런타임 명시.

### 🔄 진행 중 — 백그라운드 에이전트 (통합 대기)

- **F1 인앱 브라우저 + 롱프레스/우클릭 '가져오기'** — `flutter_inappwebview`(+`_windows`). 신규 `lib/widgets/in_app_browser_page.dart`, `lib/services/grab/video_grabber.dart`. 격리 worktree에서 구현·self-verify 중.
- **F2+F3 외부 핸드오프 + Windows 상주** — `receive_sharing_intent`(Android 공유 타깃) + `tray_manager`/`window_manager`/`hotkey_manager`(트레이 상주·클립보드 감시·핫키). 신규 `lib/services/share/incoming_share.dart`, `lib/services/desktop/{tray_service,clipboard_watcher}.dart`.
- **⚠️ 통합 절차(에이전트 완료 후 필수)**: 각 worktree의 (1) pubspec 의존성, (2) 플랫폼 설정(AndroidManifest intent-filter·`singleTask`, WebView2 사용자데이터 폴더, `windowManager.ensureInitialized()`)을 메인에 반영 → (3) `main.dart` 배선(툴바 브라우저 열기, `onGrab`→`resolveMedia`→라이브러리, 공유/트레이 URL→라이브러리) → (4) `flutter pub get` + `dart analyze` + `flutter run -d windows` 실동작 확인 → (5) webview_flutter 기반 `webview_player_page.dart` 참조를 인앱 브라우저로 이관.

### ⏳ 남은 작업 — 착수 전

- **P1-CACHE** ExtractionCache + 재생 중 403 자동 재추출 (§P1-CACHE)
- **P1-DL** 다운로드 매니저(큐·재개·`.part`) + DownloadRecord — D3에 따라 drift 스키마로
- **P1-STORE** Android 저장 2모드(앱 내 보관 vs MediaStore)
- **P2-DB** drift(SQLite) 전환 + URL 정규화 + 썸네일 로컬 캐시 — D3=전환 확정 (P1-DL과 묶어 권장)
- **P2-FFMPEG** ffmpeg self-heal(데스크톱) · **P2-DRM** DRM 감지 게이트 · **P2-HDR** libmpv 헤더 주입 · **P2-DEP** media_kit 1.2.6/video 2.0.1 상향
- **P3-UPD** yt-dlp 주기 업데이트·JS 런타임 상태 표시 · **P3-ANDROID-YTDLP**(선택) Android yt-dlp 임베드

### 다음 세션 재개 지점

1. F1·F2·F3 에이전트 결과를 위 **통합 절차**로 메인에 반영.
2. 통합 후 `flutter run -d windows`로 인앱 브라우저 '가져오기'·트레이 상주·공유 수신 실동작 확인.
3. **P1-DL + P2-DB(drift)** 를 묶어 착수(다운로드 상태를 처음부터 drift로 저장).

---

## 0. 읽는 법 / 공통 원칙

- 각 작업 = **ID · 목표 · 대상 파일 · 핵심 포인트 · 수용 기준 · 규모(S≤1일 / M 2~4일 / L 1주+) · 선행**.
- **재사용 우선**: 이 계획의 대부분은 새 엔진이 아니라 **기존 파이프라인에 입력·상태를 더하는** 일이다. `resolveMedia → 라이브러리/보드/다운로드`, `board_controller`의 재해석, `ytdlp.dart`의 self-heal 패턴을 최대한 그대로 쓴다.
- **배포 크기 방어(중요)**: Deno(~110MB 해제)·ffmpeg(~80MB) 같은 대형 바이너리는 **번들하지 말고 yt-dlp와 동일한 self-heal(최초 1회 다운로드)** 로 처리한다. 릴리스는 exe·apk·zip 3종을 모두 배포([[media-canvas-release-packaging]])하므로 동봉 시 3종 모두 비대해진다.
- **넘지 말 선(불변)**: DRM 해독·저장 코드는 만들지 않는다. impersonation은 봇 차단 우회이지 DRM 해독이 아니라는 구분을 코드·UI에서 유지.
- **플랫폼 표기**: 🪟 Windows, 🤖 Android, ⛓ 공통.

---

## 1. 선행 결정 (사용자 확인 필요 — §7에 요약)

일부 작업은 방향 결정이 선행돼야 한다. 기본값을 제안하되 §7에서 최종 확인:

- **D1. yt-dlp JS 런타임**: Deno self-heal(권장) vs QuickJS 번들 vs "지금은 진단만".
- **D2. Windows 외부-브라우저 가져오기**: 클립보드 감시(무설치, 권장) vs 브라우저 확장+로컬 수신(견고, 설치 필요) vs 둘 다.
- **D3. 저장소**: 다운로드 큐 도입 시 drift(SQLite) 전환 시점(P1과 함께 vs P2로 미룸).

---

## 2. Phase 0 — 즉시 (저비용·법적/진단, 목표 ~3일)

### P0-1 · 제품 포지셔닝 + DRM 미지원 명시 + 최초 실행 고지 ⛓ · 규모 S
- **목표**: "모든 동영상 저장기" 문구 제거 → "접근 권한 있는 동영상을 한 화면에서 재생·정리". 최초 1회 동의(시각 기록), DRM 콘텐츠는 명시적 거부 메시지.
- **대상**: `lib/main.dart`(최초 고지 다이얼로그), `lib/models/app_settings.dart`(`consentAt` 필드), `lib/widgets/settings_page.dart`(문구·동의 시각 표시), `README.md`.
- **수용 기준**: 최초 실행에서 1회 동의 노출, 재실행 시 미노출. 설정에 동의 시각 표시. README/스토어 문구에 "모든 동영상" 표현 없음.

### P0-2 · 진단 로그 URL 토큰 마스킹 ⛓ · 규모 S
- **목표**: 로그에 남는 URL의 `token`·`sig`·`exp`·`e=`·서명 쿼리 마스킹.
- **대상**: `lib/services/app_log.dart`(마스킹 유틸 `maskUrl()` 추가), 호출부 — `media_url_resolver.dart`, `ytdlp.dart`, `board_controller.dart`, `stream_proxy.dart`의 `logDiag(... url ...)`.
- **핵심**: 쿼리 파라미터 화이트리스트 밖 값은 `***`로. host/path는 보존(디버깅용).
- **수용 기준**: 보호 VOD 재생 후 로그에 서명 토큰 원문이 없음. 기존 진단 유용성 유지.

### P0-3 · [신규] yt-dlp JS 런타임(Deno) 진단·안내 🪟 · 규모 S
- **목표**: yt-dlp 2025.11.12+ 의 외부 JS 런타임 요구를 **가시화**. (아직 self-heal 번들 전 단계 — 감지·경고만.)
- **대상**: `lib/services/ytdlp.dart`(`Future<JsRuntimeStatus> ytDlpJsRuntimeStatus()` 추가: `--version` + PATH의 deno/node/quickjs `which` 탐지), `lib/widgets/log_page.dart`·`settings_page.dart`(yt-dlp 버전 옆 "JS 런타임: 있음/없음" 배지), YouTube 추출 실패 UX에 "완전 지원엔 JS 런타임 필요" 힌트.
- **수용 기준**: 설정/로그에 yt-dlp 버전과 JS 런타임 유무가 표시. 런타임 없을 때 YouTube 저품질/실패 시 안내 문구 노출.

---

## 3. Phase 1 — 핵심 기능 (신규 요구 + 안정성, 목표 3~5주)

### F1 · 웹페이지 동영상 '가져오기': 인앱 브라우저 + 컨텍스트 메뉴 ⛓ · 규모 L ★신규 요구 핵심
- **목표**: 앱 내장 브라우저에서 **롱프레스(🤖)/우클릭(🪟)** → "이 동영상 링크 가져오기" → 라이브러리/보드/다운로드로 투입.
- **패키지**: `flutter_inappwebview`(🤖) + `flutter_inappwebview_windows`(🪟, WebView2). 현 `webview_flutter`는 이 기능으로 **대체**(playback fallback 포함 이관).
- **대상 파일**:
  - 신규 `lib/widgets/in_app_browser_page.dart` — 주소창·뒤로/앞으로·새로고침 + `ContextMenu(menuItems: [MenuItem("가져오기")])`.
  - 신규 `lib/services/grab/video_grabber.dart` — 3중 캡처 결합기.
  - 편집 `lib/services/media_url_resolver.dart` — grabber가 수집한 후보에 기존 광고 필터/`_pickBest` 재사용.
  - 삭제/이관 `lib/widgets/webview_player_page.dart` → inappwebview 기반으로.
  - `pubspec.yaml` — 의존성 추가, `android/`·`windows/` WebView2 설정.
- **3중 캡처(핵심)**:
  1. `onLongPressHitTestResult`/`getHitTestResult()` → `<a>`·이미지앵커 URL(`extra`).
  2. 주입 JS(`evaluateJavascript`) → 대상이 `<video>`면 `currentSrc||src`, 아니면 `document.querySelectorAll('video')` 열거 + `<source>`.
  3. `shouldInterceptRequest`(🤖)/`onLoadResource`(⛓) 네트워크 스니핑 → m3u8/mp4/mpd 축적(광고 호스트 필터 통과분만). 컨텍스트 메뉴 시점에 "이 페이지에서 감지된 스트림" 목록 제시.
- **한계 처리**: `blob:`/MSE·DRM은 캡처 불가 → "가져올 스트림을 못 찾음(브라우저에서 재생만 가능)"으로 정직 실패.
- **수용 기준**: (a) 일반 `<video>` 페이지에서 롱프레스/우클릭 → 스트림 URL 획득 → 라이브러리 저장·보드 추가 동작. (b) 스니핑으로 m3u8 감지·추가 동작(🤖에서 기존 yt-dlp 공백 사이트 1개 이상 실증). (c) 🪟에서 우클릭 메뉴·획득 동작.
- **선행**: 없음(독립). D2와 무관하게 착수 가능.

### F2 · 외부 브라우저 → 앱 핸드오프 ⛓ · 규모 M ★신규 요구
- **목표**: 실제 크롬/엣지 등에서 "공유/링크 복사"로 앱에 URL 전달.
- **🤖 Android — 공유 타깃**:
  - 패키지 `receive_sharing_intent`. `AndroidManifest.xml`에 intent-filter `ACTION_SEND`(`text/plain`, `video/*`) + `ACTION_VIEW`, `launchMode=singleTask`.
  - `lib/main.dart` — `getInitialMedia()`/`getMediaStream()` 구독 → 수신 URL을 `resolveMedia`로.
  - **수용 기준**: 크롬에서 링크 롱프레스 → 공유 → Media Canvas 선택 → 앱에 항목 추가.
- **🪟 Windows — 트레이·클립보드**(F3와 결합, D2 결정에 따름):
  - 클립보드 감시로 "링크 주소 복사" 감지(기본) 또는 확장+로컬 수신(옵션).
- **선행**: 🪟 부분은 F3 상주 인프라 필요.

### F3 · 백그라운드 상주 인프라 · 규모 M ★신규 요구
- **🪟 Windows**: `tray_manager` + `window_manager`(트레이 최소화 상주, 닫기=트레이로), `hotkey_manager`(전역 핫키 "클립보드 URL 가져오기"), 시작 시 자동실행 옵션(레지스트리 Run 키 or 시작폴더 바로가기). 클립보드 폴링(1~2s)로 새 URL 감지 → 트레이 알림.
  - **대상**: 신규 `lib/services/desktop/tray_service.dart`, `clipboard_watcher.dart`, `lib/main.dart` 초기화, `windows/runner` 창 닫기 훅.
  - **수용 기준**: 창 닫아도 트레이 상주, 브라우저에서 링크 복사 시 알림→클릭 시 가져오기, 핫키 동작.
- **🤖 Android**: '가져오기' 자체는 공유 인텐트로 충분(상주 불필요). **장시간 다운로드 상주**만 `flutter_foreground_task`로(다운로드 매니저 P1-DL과 함께, 선택적).
- **선행**: 없음(🪟). D2와 연동.

### P1-DL · 다운로드 매니저(큐·진행·재개·`.part`) + DownloadRecord ⛓ · 규모 L
- **목표**: 현 "모달 1건 블로킹"을 관리형 큐로. 재개·오프라인 보관.
- **대상**: 신규 `lib/services/download/download_manager.dart`(`extends ChangeNotifier`, 동시 1~2, 항목별 `ValueNotifier<double>`), 신규 `download_record.dart`(§6.2 스키마), 편집 `progressive_downloader.dart`(HTTP `Range`+`progressBytes` 재개, `.part`→완료 시 rename), `adaptive_downloader.dart`(세그먼트 인덱스 이어받기), `ytdlp.dart`(`--continue`, `--no-part` 제거), UI `source_page.dart`(진행 배지·일시정지/재개).
- **수용 기준**: 2건 이상 동시 큐, 진행률 표시, 앱 재시작 후 재개 제안, 중단 시 `.part` 잔존·완료 시 정상 파일명.
- **선행**: DownloadRecord 저장 → D3(JSON 유지 vs drift).

### P1-CACHE · ExtractionCache + 재생 중 403 자동 재추출 ⛓ · 규모 M
- **목표**: 토큰 만료로 재생 중 403 시 1회 자동 복구(캐시 무효화→재추출→같은 seek 재개). 연속 재생 지연 완화(TTL 캐시).
- **대상**: 신규 `lib/services/extraction_cache.dart`(entryId→streamUrl+extractedAt+expiresAt, URL 쿼리 `expires`/`exp`/`e=` 파싱), 편집 `board_controller.dart`(`player.stream.error`/libmpv 403 감지 → `_resolvePlayable` 재호출 + `seek` 복원, 2연속 실패만 사용자 표출), `media_url_resolver.dart`(재추출 시 캐시 우회).
- **수용 기준**: 만료 유발 케이스에서 재생이 끊기지 않고 자동 복구, 2회 실패 시에만 오류 노출.

### P1-STORE · Android 저장 2모드 분리 🤖 · 규모 M
- **목표**: "앱 내 보관"(앱 전용 외부 디렉터리, 권한 0) vs "기기에 저장"(MediaStore `Movies/MediaCanvas`, `IS_PENDING`).
- **대상**: 신규 `lib/services/storage/android_storage.dart`(MediaStore 삽입은 platform channel 또는 `saf`/`media_store` 플러그인), `download_manager` 연동, `DownloadRecord`에 **경로 종류(file|contentUri) 구분**.
- **수용 기준**: 앱 내 보관분은 오프라인 재생 가능(앱 삭제 시 소실 고지), 내보내기분은 갤러리 노출. `WRITE_EXTERNAL_STORAGE` 추가 없음.

---

## 4. Phase 2 — 품질·규모 (목표 2~4주)

### P1a · [신규] Deno self-heal 번들 + `--js-runtimes` 주입 🪟 · 규모 M ← D1 결정 시 P1로 승격
- **목표**: yt-dlp의 YouTube/JS-챌린지 완전 지원 복구.
- **대상**: `lib/services/ytdlp.dart` — `ensureJsRuntimeAvailable()`(Deno zip을 app-support/bin에 1회 다운로드·**압축 해제**), 모든 yt-dlp 호출 인자에 `--js-runtimes deno:<경로>` 주입(`_baseArgs` 확장), 설정 토글 "YouTube 완전 지원(JS 런타임) 활성".
- **주의**: Deno는 `.exe`가 아니라 **zip 배포**(`deno-x86_64-pc-windows-msvc.zip`) → self-heal에 unzip 필요(`archive` 패키지 추가 또는 내장 해제). QuickJS 대안 채택 시 소형 단일 바이너리라 해제 불필요하나 `--js-runtimes quickjs:<경로>`로 명시 활성 필요(yt-dlp 기본 비활성).
- **수용 기준**: 런타임 provision 후 YouTube-via-yt-dlp가 고포맷 반환, 진단에 런타임 경로 표시.
- **선행**: P0-3(진단), D1.

### P2-FFMPEG · ffmpeg self-heal 번들(데스크톱 먼저) 🪟 · 규모 M
- **목표**: `bestvideo+bestaudio` 병합(1080p+), DASH 분리 A/V mux, HLS→mp4 remux → "muxed만/DASH 무음/≤720p" 일괄 해소.
- **대상**: 신규 `lib/services/ffmpeg.dart`(ffmpeg.exe self-heal, yt-dlp 패턴 재사용), `ytdlp.dart`(muxed-only 제약 완화 + `--ffmpeg-location <경로>` + `bestvideo+bestaudio/best`), `download/adaptive_downloader.dart`(DASH A/V mux는 ffmpeg 있으면 위임).
- **Android**: ffmpeg-kit **폐기(§0.1-B)** → 커뮤니티 재포크 필요, **후순위 유지**.
- **수용 기준**: 🪟에서 1080p+ 병합 다운로드, DASH 무음 해소.

### P2-DRM · DRM 감지 게이트 ⛓ · 규모 S
- **대상**: 신규 `lib/services/drm_detector.dart`(HLS `#EXT-X-KEY:METHOD=SAMPLE-AES`+widevine/fairplay KEYFORMAT, DASH `ContentProtection` widevine UUID `edef8ba9-...`), `board_controller`·다운로드 경로에서 감지 시 "DRM 보호 콘텐츠 미지원" 분기. **일반 AES-128(현 조립기 복호)과 구분**.
- **수용 기준**: DRM 매니페스트에서 헛시도 없이 즉시 "미지원" 안내, 일반 AES-128은 정상 처리.

### P2-HDR · libmpv 헤더(Referer/Cookie) 직접 주입 ⛓ · 규모 S
- **대상**: `board_controller.dart` — `Media(url, httpHeaders: {...})`로 Referer/Cookie 주입(프록시·yt-dlp 없이 풀리는 케이스 확대), `video_source.dart` referer 전파.
- **수용 기준**: Referer만 필요한 hotlink 스트림이 프록시 없이 재생.

### P2-DB · drift(SQLite) 전환 + URL 정규화 + 썸네일 로컬 캐시 ⛓ · 규모 L
- **대상**: 신규 `lib/services/db/`(drift, §6.2 3계층 LibraryEntry/ExtractionCache/DownloadRecord), `link_store.dart` 대체, 마이그레이션("links.json 존재 && DB 없음 → 임포트 후 `.bak`"), URL 정규화(트래킹 파라미터 제거·dedup 키), 썸네일 `getApplicationSupportDirectory()/thumbs/<entryId>.jpg`.
- **수용 기준**: 기존 links.json 무손실 임포트, 트래킹 파라미터만 다른 URL 중복 제거, 썸네일 오프라인 표시.
- **선행**: D3. P1-DL/P1-STORE가 상태를 쓰므로 함께 가면 이득.

### P2-DEP · [신규] 의존성 상향 ⛓ · 규모 S~M
- **대상**: `pubspec.yaml` — `media_kit 1.1.11→1.2.6`, `media_kit_video 1.2.5→2.0.1`(**메이저**), `libs 1.0.5→1.0.7`, `youtube_explode_dart` 최신 추적.
- **주의**: media_kit_video 2.x 브레이킹 확인 + `board_controller`의 `platform as dynamic`/`setProperty('network-timeout')` 경로 회귀 테스트.
- **수용 기준**: 다중 FHD 동시 재생·보호 프록시 재생 회귀 없음.

---

## 5. Phase 3 — 장기 유지보수

### P3-UPD · yt-dlp 주기 업데이트 + JS 런타임 상태 표시 🪟 · 규모 S
- 시작/주기 `--version` 확인 후 N일 경과 시 백그라운드 업데이트, 추출 반복 실패 시 "업데이트 시도" 트리거, 버전·JS 런타임 상태 상시 표시(P0-3 확장).

### P3-ANDROID-YTDLP · (선택) Android yt-dlp 임베드 🤖 · 규모 L
- `youtubedl-android`(Python+yt-dlp 번들) 또는 Chaquopy. **이제 YouTube 완전 지원엔 Deno까지 동반** 필요 → 비용 더 큼. F1 인앱 브라우저 스니핑으로 상당 부분 커버되므로 **최후순위**. youtubedl-android가 JS 런타임 문제를 어떻게 다루는지 추적 후 판단.

---

## 6. 순서·의존 그래프

```
Phase 0 (병렬, 독립)
  P0-1 포지셔닝 · P0-2 마스킹 · P0-3 JS런타임 진단
        │
        ▼
Phase 1
  F1 인앱브라우저+가져오기 ──(입력)──┐
  F3 트레이 상주 ── F2 외부 핸드오프 ─┤
  P1-CACHE 403 자동복구            ├──→ resolveMedia/보드/다운로드 (기존)
  P1-DL 다운로드 매니저 ──┐         │
  P1-STORE Android 2모드 ─┴─(상태)─ D3 저장소 결정 ─→ (P2-DB와 합치면 이득)
        │
        ▼
Phase 2
  P1a Deno self-heal(D1) · P2-FFMPEG · P2-DRM · P2-HDR · P2-DB · P2-DEP
        │
        ▼
Phase 3  P3-UPD · (선택)P3-ANDROID-YTDLP
```

- **가장 먼저 착수 권장**: P0 3종(반나절~수일, 법적/진단 즉효) + **F1**(신규 요구 핵심, 독립).
- **묶으면 이득**: P1-DL + P1-STORE + P2-DB(상태 저장을 처음부터 drift로).

---

## 7. 사용자 확인이 필요한 선행 결정

1. **D1 — yt-dlp JS 런타임(YouTube 완전 지원)**: ⓐ Deno self-heal(권장, 강력하나 ~110MB 최초 다운로드) / ⓑ QuickJS 소형 번들(가볍지만 호환성·명시 활성 필요) / ⓒ 당장은 진단·안내만(P0-3)에서 멈춤.
2. **D2 — Windows 외부 브라우저 가져오기**: ⓐ 클립보드 감시(무설치, 권장) / ⓑ 브라우저 확장+로컬 수신(견고, 사용자 설치) / ⓒ 둘 다.
3. **D3 — 저장소 전환 시점**: ⓐ 다운로드 매니저(P1-DL)와 함께 drift 전환(권장) / ⓑ 우선 JSON 유지(원자적 쓰기+version 필드만) 후 P2에서 전환.
4. **우선순위 확인**: 신규 요구(F1~F3)를 P1 최상단에 두는 이 배치가 맞는지, 아니면 Deno 대응(P1a)을 먼저 올릴지.

---

## 8. 리스크·주의

- **배포 크기**: Deno/ffmpeg 번들 시 exe·apk·zip 3종 모두 비대 → **self-heal 다운로드 유지가 정답**. apk에는 flutter_inappwebview_windows 미포함(플랫폼 분리).
- **WebView2 런타임**: 🪟 F1은 WebView2 필요(대개 기본 탑재, 없으면 Evergreen 부트스트래퍼 안내 링크).
- **youtube_explode/yt-dlp 취약성**: YouTube 변경 시 조용히 깨짐 → P3-UPD의 자동 업데이트·진단이 실질 방어.
- **법적 선**: F1/F2가 "가져오기"를 쉽게 만들수록 §10 고지·DRM 게이트(P2-DRM)의 중요도 상승 — P0/P2-DRM을 미루지 말 것.
- **media_kit_video 2.x 메이저**: 회귀 테스트 없이 상향 금지.

---

### 부록: 신규 의존성 후보
`flutter_inappwebview`(+`_windows`), `receive_sharing_intent`, `tray_manager`, `window_manager`, `hotkey_manager`, (P2-DB) `drift`, (P1a Deno unzip) `archive`. — 모두 pub.dev 유지보수 활발 패키지.
