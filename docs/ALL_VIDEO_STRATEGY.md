# 인터넷 동영상 등록·스트리밍·저장 — 구현 방향 분석

> 목적: "인터넷의 모든 동영상을 등록·스트리밍·저장" 기능을 위해 **어떤 방법을 써야 하는지** 분석·정리한 설계 문서.
> (구현 코드가 아니라 방향 결정을 위한 원자료 통합본. fable 서브에이전트 2건의 분석을 메인에서 통합했다.)
> 관련 기존 문서: [`docs/VOD_FETCH.md`](./VOD_FETCH.md) — Cloudflare TLS 지문 차단·프록시 원리.

---

## 0. 요약 (한 페이지)

- **"모든 동영상"은 기술적으로도 법적으로도 완전 달성 불가**하다. 현실적 목표는 **"DRM 없는 공개/준공개 스트림의 최대 커버 + 사용자가 접근 권한을 가진 콘텐츠 정리"**로 재정의해야 한다.
- **재생 파이프라인은 이미 업계 최적에 가깝다.** libmpv(media_kit) 단일 엔진으로 HLS/DASH/progressive/TS를 모두 커버하고, `youtube_explode → HTML 스크레이핑 → yt-dlp → impersonate+프록시`의 계층적 폴백이 합리적이다.
- **데이터 원칙도 옳다.** "원본 페이지 URL만 영속화하고 스트림 URL은 재생 시마다 재추출"이 이미 자리 잡아 토큰 만료 문제를 구조적으로 회피한다.
- **가장 큰 3대 공백**:
  1. **Android에 yt-dlp 계층이 없다** → WebView가 "그냥 보기" 수준. ⇒ WebView 요청 스니핑으로 승격.
  2. **ffmpeg가 없다** → 고화질(video+audio 분리) 병합·DASH 무음 문제. ⇒ ffmpeg self-heal 번들.
  3. **다운로드가 모달 1건 블로킹** → 큐·재개·오프라인 보관 부재. ⇒ 관리형 다운로드 매니저.
- **절대 넘지 말아야 할 선**: DRM(Widevine/PlayReady/FairPlay) 해독·저장. 현재 코드는 "봇 차단 우회(impersonate) ≠ DRM 해독"의 선 안에 있으며, 이 구분을 코드·문서·UI에서 계속 유지하는 것이 최대의 법적 방어책이다.

---

## 0.1 2026-07 재조사 업데이트 (문서 작성 이후 변경점)

> 2026-07-19 재조사 반영. **이 블록은 아래 본문(특히 §2·§5·§11·§12)보다 우선한다.** 본문은 원안 보존을 위해 남겨두되, 상충하면 이 블록을 따른다. 구체 작업은 [`docs/IMPLEMENTATION_PLAN.md`](./IMPLEMENTATION_PLAN.md) 참조.

### A. [치명적·신규] yt-dlp가 YouTube 완전 지원에 **외부 JS 런타임(Deno)** 을 요구

- yt-dlp **2025.11.12**부터 YouTube의 `nsig`/서명 챌린지를 풀려면 **외부 JS 런타임**(Deno 권장, node ≥20 / quickjs / bun 가능)이 필요하다. **번들 바이너리는 2026.06.09 — 이미 이 요구가 적용된 빌드다.**
- 공식 `yt-dlp.exe`에는 `yt-dlp-ejs`(EJS 스크립트)만 들어있고 **Deno 자체는 미포함**이다. Deno가 PATH에 있거나 `--js-runtimes deno:<경로>`로 지정돼야 한다. yt-dlp의 자동탐지는 `shutil.which()`(PATH) 기반이라, 앱이 Deno를 앱-support 폴더에만 두면 **PATH에 없어서 못 찾는다** → 인자 주입이 필요.
- 런타임이 없으면: YouTube 포맷이 제한(로그인 콘텐츠는 특히 심함)되고 시간이 갈수록 악화. YouTube 지원은 런타임 없이는 "deprecated" 상태.
- **이 앱에 대한 정확한 영향**:
  - YouTube 1차 경로는 `youtube_explode_dart`(순수 Dart, `lib/services/youtube_resolver.dart`)라 **당장 전면 중단은 아니다.** 다만 youtube_explode도 YouTube 서명 변경마다 조용히 깨지는 취약 경로이고, 2026년 들어 서명 해독을 JS 솔버 쪽으로 옮기는 중이라 **같은 흐름에 노출**된다.
  - `yt-dlp`는 비-YouTube JS 사이트(X/TikTok/FB/Vimeo)와 Cloudflare VOD 위장 프록시에 쓰인다. 이들 대부분은 **오늘은 JS 런타임 불필요**(nsig 챌린지는 YouTube 고유)이지만, **YouTube-yt-dlp 폴백은 이미 저하**됐고 유사 챌린지를 채택하는 사이트는 늘고 있다.
- **→ 본문 §2.1의 "yt-dlp 유지보수 ≈ 0 (바이너리 업데이트만)" 서술은 무효.** 이제 "바이너리 업데이트 + (완전 YouTube엔) JS 런타임 의존"이 맞다.
- **대응(구현계획 참조)**: 기존 yt-dlp self-heal 패턴을 재사용해 **① Deno standalone(강력·권장, ~40MB 압축/~110MB 해제)을 1회 자동 다운로드 후 `--js-runtimes deno:<경로>` 주입**, 또는 **② QuickJS(수 MB, 직접 번들 가능하나 yt-dlp가 보안상 기본 비활성 → `--js-runtimes quickjs:<경로>`로 명시 활성)**. 트레이드오프는 IMPLEMENTATION_PLAN P1a에서 결정.
- 출처: [yt-dlp #15012](https://github.com/yt-dlp/yt-dlp/issues/15012), [#14404](https://github.com/yt-dlp/yt-dlp/issues/14404).

### B. [확정] ffmpeg-kit 완전 폐기 — 본문 §5.2 "아카이브됨" 갱신

- ffmpeg-kit은 **2025-01-06 은퇴**, **2025-04-01 Maven Central·CocoaPods·npm에서 바이너리 삭제**됐다. 사유: 업스트림 추종 부담 + 코덱 특허(MPEG LA→Via-LA 인수) 법적 불확실성.
- 즉 이제 "아카이브"를 넘어 **패키지 레지스트리에서 당겨올 수도 없다.** Android ffmpeg는 커뮤니티 재포크(`ffmpeg_kit_flutter_new` 류) 또는 자체 prebuilt `.so` + platform channel이 필요 → 비용 큼, **후순위 유지가 맞다.**
- **데스크톱 ffmpeg 전략은 무영향**: `ffmpeg.exe`를 yt-dlp와 똑같은 self-heal로 번들(§5.2 데스크톱 안)하면 된다 → **우선 진행.** 고화질(video+audio 병합)/DASH 무음/HLS→mp4 remux를 일괄 해결하는 핵심 레버리지는 그대로다.
- 출처: [Saying Goodbye to FFmpegKit](https://tanersener.medium.com/saying-goodbye-to-ffmpegkit-33ae939767e1), [arthenica/ffmpeg-kit](https://github.com/arthenica/ffmpeg-kit).

### C. [건강] media_kit 활발히 유지보수 — 버전 상향 가능

- media_kit는 2026년까지 활발히 유지보수된다. 현행 `media_kit 1.1.11 / media_kit_video 1.2.5 / libs 1.0.5` → 최신 `1.2.6 / 2.0.1 / 1.0.7`. **`media_kit_video` 1.2.5 → 2.0.1은 메이저 상향**이므로 호환성 확인 필요. 다중 FHD 재생 + `platform.setProperty('network-timeout')`(현 `board_controller.dart`의 `platform as dynamic` 경로) 회귀 테스트 후 상향 권장.

### D. 종합 함의

- YouTube가 JS 런타임을 강제하고 안티봇이 강화되는 흐름은 "모든 동영상"과 현실 사이 간극을 **더 벌린다.** 본문 §10의 재포지셔닝(개인 소장·접근 권한 있는 콘텐츠) 결론을 **강화**한다. P0(포지셔닝·고지)의 우선순위는 낮아지지 않는다.

---

## 0.2 신규 요구 (2026-07-19): 웹페이지 동영상 '가져오기' 컨텍스트 메뉴 + 백그라운드 상주

> 요구 원문: "백그라운드에서 실행되면서 다른 웹페이지의 동영상을 **길게 누르거나 우클릭**해서 해당 동영상의 링크를 얻어올 수 있는 것도 내장." 이를 3개 실현 축으로 분해한다. 구체 작업·API는 [`IMPLEMENTATION_PLAN.md`](./IMPLEMENTATION_PLAN.md) F1~F3 참조.

### 실현 축

**F1. 앱 내장 브라우저 + "가져오기" 컨텍스트 메뉴** — 가장 확실한 '내장' 해석

- `flutter_inappwebview`(Android) + `flutter_inappwebview_windows`(WebView2, Windows 0.6.x 안정)로 **단일 코드베이스 인앱 브라우저**를 양 플랫폼에 둔다.
- 롱프레스(Android)/우클릭(Windows)에 커스텀 컨텍스트 메뉴 **"이 동영상 링크 가져오기"** 를 붙인다.
- 링크 획득은 **3중 결합**으로(단일 수단은 취약):
  1. `getHitTestResult()`/`onLongPressHitTestResult` → `<a>`·이미지앵커의 URL(`extra`).
  2. **주입 JS** → 대상 요소가 `<video>`면 `currentSrc`/`src`, 아니면 페이지 내 모든 `<video>` 열거.
  3. `shouldInterceptRequest`/`onLoadResource` **네트워크 스니핑** → 실제 스트림(m3u8/mp4/mpd) 캡처(기존 광고 호스트 필터 재사용).
- 획득한 URL은 기존 `resolveMedia` → 라이브러리/보드/다운로드 파이프라인에 그대로 투입.
- **이 기능이 본문 §2의 "Android WebView 요청 스니핑(P1)"을 흡수·양 플랫폼으로 확대**한다. 현 `webview_player_page.dart`(webview_flutter)는 flutter_inappwebview로 이관.

**F2. 외부 브라우저 → 앱 핸드오프** — 실제 크롬/엣지 등에서

- ⚠️ **한계(정직 고지)**: 서드파티 브라우저의 **네이티브** 롱프레스/우클릭 메뉴에 우리 항목을 직접 삽입하는 것은 **브라우저 확장 없이는 불가.** 동일한 2탭 UX를 아래로 제공한다.
- **Android**: **공유 타깃 등록**(`receive_sharing_intent`; intent-filter `ACTION_SEND` `text/plain`+`video/*`, `ACTION_VIEW`, `launchMode=singleTask`). 크롬에서 동영상/링크 롱프레스 → 공유 → **Media Canvas** 선택 → 앱이 URL 수신·자동 해석.
- **Windows**: **트레이 상주 + 클립보드 감시.** 브라우저에서 "링크 주소 복사" 시 상주 앱이 URL을 감지해 트레이/토스트로 "가져오기" 제안. 전역 핫키 병행. (선택) 앱의 로컬 HTTP 수신부(StreamProxy 인프라 재사용) + 북마클릿/미니 확장으로 현재 페이지 URL 푸시 — 더 견고하나 사용자 설치 필요.

**F3. 백그라운드 상주 인프라**

- **Windows**: 트레이 최소화 상주(`tray_manager` + `window_manager`), 시작 시 자동실행 옵션, 전역 핫키(`hotkey_manager`).
- **Android**: 공유 인텐트는 상주 불필요(인텐트가 앱을 깨움). 장시간 다운로드 상주는 별건(다운로드 매니저의 foreground service, 본문 §7.1).

### 캡처 한계 (본문 §2.1·§4와 동일)

- `blob:`/MSE 스트림·DRM 세그먼트는 여전히 캡처 불가. 컨텍스트 메뉴는 뜨되 "가져올 스트림을 못 찾음"으로 정직히 실패시킨다.
- Windows는 WebView2 런타임 필요(대개 Win10/11 기본 탑재; 없으면 Evergreen 부트스트래퍼 안내).
- 이 기능은 **새 재생/저장 엔진이 아니라 입력 채널 추가**다 — 데이터·다운로드·재추출 파이프라인은 그대로 재사용한다.

---

## 1. 현재 아키텍처 스냅샷

| 계층 | 현재 구현 | 근거 파일 | 플랫폼 |
|---|---|---|---|
| 재생 엔진 | libmpv (`media_kit`/`media_kit_video`) | `pubspec.yaml` | Windows·Android 공통 |
| 등록/라이브러리 | `SavedLink { url, title, thumbnail, addedAt }`, 단일 `links.json` 전체 재기록 | `lib/services/link_store.dart`, `lib/models/video_source.dart` | 공통 |
| 추출 결과(휘발) | `VideoSource { pageUrl, streamUrl, referer, needsImpersonation, ... }` 메모리에만 | `lib/models/video_source.dart` | 공통 |
| 보드 아이템 | `MediaItem.source = 원본 페이지 URL`, 재생 시마다 재추출 | `lib/models/media_item.dart`, `board_controller.dart` | 공통 |
| 1차 추출 | YouTube: `youtube_explode_dart` / 직접 미디어 URL / HTML 정규식 스크레이퍼(og·JSON-LD·iframe 1단, 광고 호스트 필터 내장) | `lib/services/media_url_resolver.dart`, `youtube_resolver.dart`, `instagram_resolver.dart` | 공통(순수 Dart) |
| 2차 추출 | 번들 yt-dlp (`-g`/`-J`), 자가복구 자동 다운로드 | `lib/services/ytdlp.dart` | **Windows만** |
| 보호 우회 | yt-dlp `--impersonate chrome`(curl_cffi TLS 위장) + 루프백 HTTP 프록시(MPEG-TS 중계) | `lib/services/stream_proxy.dart`, `hls_ad_filter.dart` | Windows만 |
| Android 폴백 | `webview_flutter`로 페이지 자체 재생 (요청 스니핑 없음) | `lib/widgets/webview_player_page.dart` | Android만 |
| 다운로드 | progressive HTTP 저장 + **순수 Dart HLS/DASH 조립기**(AES-128 복호=pointycastle, DASH=xml) + yt-dlp 경로. 매번 `FilePicker.saveFile`, 큐·재개 없음 | `lib/services/download/*` (`adaptive_downloader.dart` 등) | 공통 / Windows |
| Android 권한 | `INTERNET`만 (스토리지 권한 없음, SAF 의존) | `android/app/src/main/AndroidManifest.xml` | Android |

**핵심 관찰**: 재생·데이터 원칙은 견고. 부족한 것은 ① Android yt-dlp 부재, ② ffmpeg 부재, ③ 다운로드 관리(큐/재개/오프라인 연결), ④ 추출 결과 캐싱, ⑤ 데이터 규모 확장.

---

## 2. 스트림 추출 방법 — 무엇을 써야 하는가

### 2.1 방법별 비교

| 방법 | 커버리지 | 안정성 | 유지보수 | 크로스플랫폼 제약 | 판정 |
|---|---|---|---|---|---|
| **yt-dlp/youtube-dl** | ~1,800 사이트 | 높음 (upstream이 사이트 변경을 고침) | **거의 0**(바이너리 업데이트만) ⚠️ **§0.1-A로 갱신**: YouTube 완전 지원엔 Deno 등 외부 JS 런타임 의존이 추가됨 | 데스크톱 OK. **Android는 공식 바이너리 없음** → Chaquopy 등 Python 임베드(APK +30~50MB, curl_cffi 임퍼서네이션 빌드 난해) | **1순위**(데스크톱). Android는 비용 큼 |
| **사이트별 HTML/JSON 파싱**(현 스크레이퍼) | 사이트당 1개(정적 노출 사이트만) | 낮음(개편 시 즉시 깨짐) | 높음 | 순수 Dart → 전 플랫폼 동일(Android에서 유일한 순수 Dart 수단) | **보조**(빠른 1차 시도) |
| **브라우저 자동화(headless)** | JS 렌더 사이트 대부분 | 중(headless 탐지) | 중 | Android 불가, Flutter 데스크톱 성숙 패키지 없음, +150MB | **비권장**(이 앱 특성상 무거움) |
| **WebView 요청 스니핑** | WebView에서 재생되는 사이트 전반 | 중~높음(실 브라우저 TLS/JS라 봇 차단에 강함) | 낮음(휴리스틱만) | **Android: `shouldInterceptRequest` 가능**(`flutter_inappwebview` 필요). 응답 바디·`blob:`(MSE) 캡처는 불가 | **Android 공백의 최적 후보** |
| **oEmbed / 공식 API** | 지원 사이트만 | 매우 높음 | 거의 0 | 직접 스트림 URL은 안 줌(iframe·메타데이터뿐) | **메타데이터용**만 |

### 2.2 실패 모드 요점

- **yt-dlp**: 미지원 사이트, 사이트 변경~upstream 수정 공백기, 백신 격리(현 self-heal 대응), 로그인 필수 콘텐츠(`--cookies-from-browser`, 데스크톱만), **Android 부재**.
- **자체 파싱**: JS 렌더 사이트에서 전멸(X/TikTok 등), 광고/미리보기 URL 오탐.
- **WebView 스니핑**: DRM·`blob:` MSE는 못 잡음, iframe 광고 스트림 오탐(→ 기존 광고 호스트 필터 재사용).
- **headless**: Cloudflare Turnstile류 인터랙티브 챌린지에서 정지.

> **결론**: yt-dlp가 커버리지/유지보수에서 압도적 1순위(현 선택이 옳음). 자체 파싱은 "빠른 1차 + yt-dlp 없는 Android + 소규모 사이트"용 보조. **스니핑은 Android의 yt-dlp 공백을 메우는 최적 후보.** headless·oEmbed(스트림 용도)는 비권장.

---

## 3. 스트리밍 프로토콜 — 재생 방법

| 프로토콜 | libmpv(media_kit) | ExoPlayer(Android 네이티브) | 재생 방법 / 비고 |
|---|---|---|---|
| **Progressive MP4/WebM** | 완전 지원 | 완전 지원 | URL 직접. 가장 단순·확실(현 `_pickBest` 우선이 타당) |
| **HLS (m3u8)** | 완전 지원(ffmpeg demuxer, AES-128 포함) | 완전 지원 | URL 직접. 헤더는 mpv `http-header-fields`로 주입 |
| **MPEG-DASH (mpd)** | 지원(HLS보다 엣지케이스 취약) | **가장 강함**(기준 구현) | DRM 결합 빈도 높음 → 실제 재생 불가 케이스 다수 |
| **MPEG-TS(파이프/라이브)** | 완전 지원 | 지원 | 현 StreamProxy가 이를 활용(수신 중 재생) |
| **WebRTC** | **미지원** | 미지원(별도 libwebrtc) | WebView로만. **범위 제외 권장**(라이브 초저지연 전용, VOD엔 안 씀) |

**포인트**:
- libmpv 하나로 HLS/DASH/progressive/TS를 모두 커버 → **재생 계층은 현 구조 유지가 정답.** ExoPlayer 병용은 DASH+Widevine 목적일 때만 의미가 있는데 그 경우도 "저장"은 불가라 실익이 작다.
- **Referer/Cookie가 필요한 스트림**은 libmpv에 `Media(url, httpHeaders: {...})`로 헤더를 주입하면 **프록시·yt-dlp 없이** 풀리는 케이스가 있다(가장 싼 개선).

---

## 4. 보호된 콘텐츠 — 가능/불가능 경계

### 4.1 보호 유형별 대응

| 보호 유형 | 증상 | 대응 | 현 구현 |
|---|---|---|---|
| Referer/hotlink | 직접 열면 403 | Referer 헤더 추가(libmpv 헤더 or yt-dlp `--add-header`) | O(yt-dlp), libmpv 직접 주입은 미적용 |
| 쿠키/세션 토큰 | 페이지는 되나 추출 URL 403 | 페이지 쿠키를 스트림 요청에 전파 / `--cookies-from-browser`(데스크톱) / WebView 쿠키 추출 | 부분 |
| 서명·만료 URL(`?token=`,`exp=`) | 시간 뒤 403 | **URL 저장 대신 원본 페이지 저장 후 재생 시 재추출** | O(이미 채택) |
| Cloudflare TLS 지문 차단 | 모든 비브라우저 403 | yt-dlp `--impersonate chrome`(데스크톱) / 실제 WebView(Android) | O(핵심 기능) |
| Cloudflare JS 챌린지/Turnstile | 챌린지 페이지 | 실 브라우저(WebView) 통과 후 쿠키 획득만 유효 | 부분(스니핑 미연동) |
| **DRM(Widevine/PlayReady/FairPlay)** | 매니페스트·세그먼트 받아도 복호 불가 | **재생만** 조건부 가능, **저장은 원천 불가·위법** | 해당 없음(미접근) |

### 4.2 DRM 경계 (반드시 UI에 고지)

- **재생**: Widevine **L3(SW)**는 Android에서 라이선스 서버 허용 시 가능하나 Netflix/Disney+ 등은 **L1(HW)**만 허용 → 앱 내 임의 재생 불가. **Windows libmpv는 Widevine 미지원** → 데스크톱은 DRM 재생 자체 불가.
- **저장**: **원천적으로 불가.** 키 추출·복호는 CDM 우회를 요구하고 DMCA §1201·한국 저작권법 104조의2(기술적 보호조치) 위반. **기능 범위에서 명시 제외**하고 감지 시 안내.
- **감지 방법**: HLS `#EXT-X-KEY:METHOD=SAMPLE-AES` + `com.widevine`/`com.apple.streamingkeydelivery` KEYFORMAT, DASH `<ContentProtection schemeIdUri="urn:uuid:edef8ba9-79d6-4ace-a3c8-27dcd51d21ed">`(Widevine UUID). ⚠️ **일반 AES-128 암호화(현 조립기가 이미 복호)와 DRM을 코드에서 구분**해야 한다.

---

## 5. 저장(다운로드) — 무엇이 되고 무엇이 필요한가

### 5.1 방식별 현황

| 방식 | 대상 | 현 구현 | 한계 |
|---|---|---|---|
| Progressive 직접 저장 | mp4/webm | O | Range 재개 미확인 |
| HLS 세그먼트 병합 | m3u8 | O(AES-128 복호, SSAI 광고 제거) | fMP4 concat seek 주의 |
| DASH 병합 | mpd | **영상만 저장(무음)** | **ffmpeg 부재의 직접 결과 — 최대 약점** |
| yt-dlp 다운로드 | ~1800 사이트 | O(병합 회피 위해 muxed만 선택) | **고화질(≤720p 제한)** |
| 부분/재개 | 전체 | 미구현 | 대용량·불안정망 취약 |

### 5.2 ffmpeg 도입이 최대 레버리지

현재 "muxed만 / DASH 무음 / 고화질 미지원"이 전부 ffmpeg 부재에서 온다. 도입 시 `bestvideo+bestaudio` 병합(1080p+), DASH 분리 A/V mux, HLS→mp4 remux가 일괄 해결.
- **데스크톱**: ffmpeg.exe 번들(+~80MB) 또는 yt-dlp와 동일한 self-heal 다운로드 패턴 재사용.
- **Android**: yt-dlp 임베드 시 ffmpeg-kit(아카이브됨 → 포크 필요) 동반 필요 → 비용 큼(후순위).

---

## 6. "동영상 등록" 데이터 모델

### 6.1 현행 한계

| 항목 | 현행 | 문제 |
|---|---|---|
| 키 | `url` 완전일치 | 트래킹 파라미터로 중복 등록, 정규화 없음 |
| 스트림 URL | 미저장(옳음) | 그러나 "마지막 추출 성공 시각/결과"조차 없어 목록에서 생사 판별 불가 |
| 썸네일 | 원격 URL | CDN 토큰 만료·핫링크 차단 → 깨진 이미지 |
| 메타데이터 | title뿐 | 길이·해상도·사이트명·업로더 없음 |
| 다운로드 연결 | 없음 | 받은 파일과 라이브러리 항목 분리 → 오프라인 보관 개념 부재 |
| 저장 | 단일 JSON 전체 재기록 | 상태(진행률)를 넣으면 경합·부분손상 위험 |

### 6.2 권장 스키마 — 3계층 분리

원칙: **원본 URL = 유일한 진실, 추출 산출물 = 캐시, 파일 = 파생물.**

```
LibraryEntry (영속, 사용자의 "등록")
├─ id (UUID, PK)         ├─ originalUrl / canonicalUrl(dedup 키; 트래킹 파라미터 제거)
├─ title, siteName(host), description?, durationSec?, width?, height?
├─ thumbnailPath (★ 로컬 캐시), thumbnailUrl(원격 별도)
├─ addedAt, lastPlayedAt?, tags?[]
└─ status: ok | unresolvable | gone   // 최근 추출 결과 요약

ExtractionCache (캐시, 언제든 폐기 가능)
├─ entryId(FK), streamUrl, referer, needsImpersonation, headers?
├─ container/format 힌트, extractedAt, expiresAt?   // 8절 만료 정책
└─ extractor: builtin | ytdlp | youtube_explode      // 재추출 시 같은 경로 우선

DownloadRecord (파생물, 오프라인 보관)
├─ entryId(FK), filePath | contentUri(★ 경로 종류 구분), quality, bytes, container
├─ state: queued | running | paused | done | failed
├─ progressBytes / totalBytes?    // 재개용
└─ downloadedAt, checksum?
```

### 6.3 저장소: JSON 유지 vs SQLite 전환

| 기준 | links.json | SQLite(`drift`/`sqflite`) |
|---|---|---|
| 수백 항목 읽기 위주 | 충분 | 과함 |
| 다운로드 상태·진행률·3엔티티 관계 | 전체 재기록 경합·통째 손상 | 트랜잭션·부분 갱신·인덱스 |
| 검색/태그/정렬 | 메모리 정렬로 버팀 | 수천 건도 즉답 |

> **권장**: 다운로드 큐·오프라인 보관을 넣는 시점에 **drift(SQLite) 전환**. 그 전에도 즉시 반영 가치가 있는 3가지 — (1) **임시파일 쓰고 rename하는 원자적 쓰기**, (2) 스키마 `version` 필드, (3) **썸네일 로컬 캐싱**(`/media_canvas/thumbs/<entryId>.jpg`). 마이그레이션은 "links.json 존재 && DB 없음 → 임포트 후 `.bak` 리네임" 1회성으로 단순.

---

## 7. 사용자 흐름 — 스트리밍 vs 저장 라이프사이클

```
[URL 붙여넣기]
  → resolving ─실패→ unresolvable (수동 재시도 / WebView 열기 제안)
  → resolved(미리보기: 제목·썸네일·보호 여부·화질 목록)
       ├─ "앱에서 재생"   → 보드 추가(source=pageUrl, 재생 시 재추출) — 현행 유지
       ├─ "라이브러리 저장" → LibraryEntry 생성(스트리밍 전용)
       └─ "다운로드"      → DownloadRecord(queued) → running ⇄ paused → done|failed
                                                  done → 오프라인 보관(로컬 파일 우선 재생)
```

### 7.1 다운로드 UX 격차 → 권장

| 격차(현행) | 권장 |
|---|---|
| 모달 1건 블로킹 | **DownloadManager 싱글턴 + 백그라운드 큐**(동시 1~2개), 라이브러리 화면 진행 배지 |
| 재개 없음 | progressive: `Range`+`progressBytes` / HLS: 세그먼트 인덱스 이어받기(세그먼트 단위라 유리) / yt-dlp: `--continue` |
| 매번 저장 위치 물음 | 기본 다운로드 폴더(settings.json) + "다른 위치" 옵션, 파일명은 `suggestName` 재사용 |
| 완료 파일-라이브러리 무연결 | `DownloadRecord`로 연결, 오프라인 아이콘 → 로컬 재생(네트워크·만료 문제 소멸) |
| 부분파일 삭제만 | `.part`로 받고 완료 시 rename(yt-dlp 관례) |

> 구현 관점: 현 `BoardController`가 `ChangeNotifier`이므로 `DownloadManager extends ChangeNotifier`(항목별 `ValueNotifier<double>`)면 충분. 별도 상태관리 프레임워크 불필요. 앱 종료 시 running→paused 강등·DB 기록으로 다음 실행 재개 제안. Android 장시간 다운로드는 foreground service 없이 죽을 수 있음(현 `wakelock_plus`가 보드 열림 중 완화, 필요 시 `flutter_foreground_task` 검토).

---

## 8. 만료·재추출 (토큰 URL)

### 8.1 현행 — 절반은 이미 맞음

- **재생/다운로드 모두 페이지 URL에서 호출 시점 재추출** → "죽은 토큰 URL" 문제 원천 회피(우수).
- **빈틈**: (a) 미리보기↔다운로드 사이 만료는 재추출로 안전, (b) **재생 도중 만료**(긴 VOD, TTL 30분 등)에 대응 없음(403 → 오류 종료), (c) 매 재생 풀 재추출로 연속 재생 시 지연.

### 8.2 권장 정책

| 상황 | 정책 |
|---|---|
| 재생 시작 | (유지) 페이지 URL 재추출 + **ExtractionCache TTL 캐시**: `extractedAt + min(휴리스틱 TTL, URL 내 expires/token 파싱값)` 이내면 재사용. 기본 TTL 보수적 5~15분 |
| 만료 추론 | URL 쿼리 `expires`/`e=`/`exp=`(unix) 파싱 → yt-dlp JSON 힌트 → 없으면 짧은 기본값. **추론 실패 = 캐시 안 함**(틀린 캐시보다 재추출이 쌈) |
| 재생 중 403/네트워크 오류 | **1회 자동 복구**: 캐시 무효화 → 재추출 → 같은 seek 지점 재개. 2회 연속 실패 시에만 사용자 오류 표출 |
| 다운로드 중 403(세그먼트 토큰 만료) | 자체 조립기: 매니페스트 재추출 → 동일 인덱스부터 계속. yt-dlp: 자체 재시도 |
| 라이브러리 표시 | 목록 진입 시 재추출 **안 함**(N개 fetch 폭탄 방지). `status`·`extractedAt` 배지만, 실패는 항목 열 때 갱신 |
| 영구 소멸 | 재추출 3회 연속 실패 + 404 → `status: gone`. 자동 삭제 안 함 → "재시도 / WebView 열기 / 삭제" 제공 |

---

## 9. 크로스플랫폼 저장소 전략

| 데이터 | Windows | Android | 근거 |
|---|---|---|---|
| 라이브러리 DB·설정 | `Documents/media_canvas/`(현행) → 장기적으로 `getApplicationSupportDirectory()` 검토 | 앱 내부(`getApplicationDocumentsDirectory()`, 현행 OK) | 데스크톱 관례상 Documents 오염 회피(우선순위 낮음) |
| 썸네일 캐시 | `getApplicationSupportDirectory()/thumbs` | 동일 또는 `getTemporaryDirectory()` | 재생성 가능한 캐시 |
| yt-dlp 바이너리 | 번들 + app-support 자가복구(현행) | 미번들(현행 유지가 맞음) | Python 임베딩은 크기·유지비 과다 |
| **다운로드(앱 내 오프라인 보관)** | `Videos/MediaCanvas/` 또는 설정 폴더 | **앱 전용 외부** `getExternalStorageDirectories(movies)` — 권한 불필요(앱 삭제 시 소실) | 오프라인 재생은 앱이 경로를 알아야 → 직접 경로가 관리 쉬움 |
| **다운로드(사용자 소유 내보내기)** | `FilePicker.saveFile`(현행) | **MediaStore `Movies/` 삽입**(scoped storage 정공법, API29+ 자기앱 항목 권한 불필요) | 갤러리 노출·앱 삭제 후 보존 |

**Android 상세**:
- 현 `INTERNET`만 선언한 최소권한 구성 **유지**. `WRITE_EXTERNAL_STORAGE`는 API29+에서 무의미 → 추가 금지.
- **두 저장 모드 분리가 핵심**: "앱 내 보관"(앱 전용 외부 디렉터리, 권한 0, DB `filePath` 관리, 앱 삭제 시 소실 명시) vs "기기에 저장"(MediaStore `RELATIVE_PATH=Movies/MediaCanvas`, `IS_PENDING`으로 쓰는 동안 숨김).
- SAF(`FilePicker.saveFile`)는 **content URI**를 돌려줄 수 있어 `File(path)` 기반 재개·삭제와 충돌 → `DownloadRecord`에 **경로 종류(file | contentUri) 구분 저장**.

**Windows**: 기본 폴더(`%USERPROFILE%\Videos\MediaCanvas`) + 설정 변경, 파일명 충돌 시 `(1)` 접미사. `suggestFileName` 재사용.

---

## 10. 법적·ToS·리스크

> ⚠️ 일반 정보이며 법률 자문이 아니다. **"인터넷의 모든 동영상"은 법적으로 달성 불가능한 표현**이므로 제품 문구에서부터 피하는 것이 첫 완화책이다.

### 10.1 리스크 지도

| 리스크 | 내용 | 심각도 |
|---|---|---|
| **DRM 우회**(DMCA §1201 / 저작권법 104조의2) | Widevine/PlayReady/FairPlay 해독·회피 도구 배포 자체가 위법 소지 | **치명적** |
| 플랫폼 ToS 위반 | 대부분 약관이 다운로드·스크레이핑 금지 | 높음 |
| 봇 차단 우회 = 무단 접근 논란 | `--impersonate`, `usesCleartextTraffic=true` | 중~높음 |
| 저작권 침해 방조 | "모든 동영상 저장" 전면화 시 유도책임(Grokster형) | 높음 |
| 썸네일 핫링크/추적 | 원격 썸네일 직접 로드 시 추적 픽셀 | 낮음 |

### 10.2 반드시 지켜야 할 선

1. **DRM 보호 스트림은 절대 해독·저장하지 않는다.** CDM 우회·라이선스 서버 흉내·복호 키 처리 코드 금지. 감지 시 "DRM 보호 콘텐츠는 지원하지 않습니다" **명시적 거부**. (현 `needsImpersonation`은 봇 차단 우회이지 DRM 해독이 아님 — 이 구분 유지가 방어의 핵심.)
2. **우회를 "보호 콘텐츠 접근" 도구로 광고하지 않는다.** 임퍼서네이션은 "정상 접근 가능 콘텐츠를 광고 없이 재생"하는 부수효과로 위치.
3. **유료·페이월·인증 콘텐츠의 크리덴셜을 저장·우회하지 않는다.**

### 10.3 설계상 완화책

| 완화책 | 방법 |
|---|---|
| 포지셔닝 재정의 | "모든 동영상 저장기"❌ → **"개인이 접근 권한을 가진 동영상을 한 화면에서 재생·정리하는 도구"**✅. README·스토어·앱 내 문구 통일 |
| 최초 실행 고지 | "저작권·약관 준수는 사용자 책임, 개인적·합법적 용도로만" 1회 동의(설정에 동의 시각 기록) |
| DRM 미지원 명시 | 10.2-1을 UI 오류로 노출 → "회피하지 않음"을 제품이 증명 |
| 다운로드 시 재확인 | 저장 다이얼로그에 "권리 보유/허용 콘텐츠 확인" 문구 |
| 로그 최소화·마스킹 | 진단 로그의 **URL 토큰 파라미터 마스킹**(현재 URL 전문 기록 중) |
| yt-dlp 사용 투명화 | "오픈소스 yt-dlp 사용" 명시(은닉하지 않음이 신뢰·방어에 유리) |

---

## 11. 확장성·유지보수

- **두 추출기 취약도**: 자체 스크레이퍼(마크업 변경에 조용히 실패, JS 사이트 무력) < yt-dlp(커뮤니티 빠른 대응). ⇒ **"자체 스크레이퍼는 빠른 1차, 실패 시 즉시 yt-dlp" 현행 순서 유지가 정답.**
- **yt-dlp 유지보수 개선**: (1) 시작/주기적 `--version` 확인 후 N일 경과 시 백그라운드 업데이트, (2) 추출 실패 반복 시 "yt-dlp 업데이트 시도" 자동 트리거(사이트 변경 대응의 실질 핵심), (3) yt-dlp 버전을 진단 로그·설정에 표시(앱 버전 옆).
- **추출 실패 UX**: "재생 못 찾음" 토스트에 **[WebView로 열기] · [yt-dlp 업데이트 후 재시도] · [진단 로그 보기]** 3버튼. DRM은 별도 "미지원" 메시지 분기. 실패 리포트에 추출 경로·yt-dlp 버전·host 포함(**토큰 마스킹**).
- **코드 구조**: `lib/services/download/`가 http/xml/pointycastle에만 의존하도록 격리된 좋은 경계 → 다운로드 매니저/큐도 이 모듈 안에. 사이트별 리졸버 분리 패턴 유지, 신규 사이트는 yt-dlp에 위임하고 특수 케이스만 리졸버 추가.

---

## 12. 종합 로드맵 (우선순위)

> 2026-07 재조사·신규 요구(§0.1·§0.2) 반영본. 상세 단계는 [`IMPLEMENTATION_PLAN.md`](./IMPLEMENTATION_PLAN.md).

| 순위 | 항목 | 이유 |
|---|---|---|
| **P0** | 제품 포지셔닝·DRM 미지원 명시·최초 고지 (§10) | 코드량 적고 법적 노출 즉시 감소 |
| **P0** | 로그 URL 토큰 마스킹 (§10.3) | 저비용·프라이버시 |
| **P0** | **[신규] yt-dlp JS 런타임(Deno) 진단·안내** (§0.1-A) | YouTube 완전 지원 전제 붕괴를 가시화·경고(저비용) |
| **P1** | **[신규] 웹페이지 동영상 '가져오기' — 인앱 브라우저 + 롱프레스/우클릭 컨텍스트 메뉴**(양 플랫폼, `flutter_inappwebview`) (§0.2 F1) | 사용자 신규 요구의 핵심. 본문 §2 Android 스니핑을 흡수·확대 |
| **P1** | **[신규] 외부 브라우저 핸드오프**: Android 공유 타깃 / Windows 트레이·클립보드·백그라운드 상주 (§0.2 F2·F3) | "다른 웹페이지에서 가져오기"의 실제 진입점 |
| **P1** | **[신규] Deno self-heal 번들 + `--js-runtimes` 주입**(데스크톱) (§0.1-A) | yt-dlp YouTube/JS챌린지 완전 지원 복구 |
| **P1** | ExtractionCache + 재생 중 403 자동 재추출 (§8) | 체감 큰 안정성 |
| **P1** | 다운로드 매니저(큐·진행·재개·`.part`) + DownloadRecord (§7) | 핵심 기능 완성도 |
| **P1** | Android 저장 2모드 분리(앱 내 보관 vs MediaStore 내보내기) (§9) | 오프라인 보관 성립 조건 |
| **P2** | **ffmpeg self-heal 번들**(데스크톱 먼저) (§5, §0.1-B) | 고화질·DASH 무음·병합 일괄 해결 |
| **P2** | DRM 감지 게이트 (§4.2) | 헛수고 방지 + 법적/UX 명확성 |
| **P2** | libmpv 헤더(Referer/Cookie) 직접 주입 (§3) | 프록시 없이 풀리는 보호 스트림 확대(싼 개선) |
| **P2** | drift(SQLite) 전환 + URL 정규화 + 썸네일 로컬 캐시 (§6) | 규모 확장 대비 |
| **P2** | **[신규] 의존성 상향**: media_kit 1.2.6 / media_kit_video 2.0.1 / libs 1.0.7 (§0.1-C) | 메이저 상향, 회귀 테스트 후 |
| **P3** | yt-dlp 주기 업데이트·버전 표시 + **JS 런타임 상태 표시** (§11, §0.1-A) | 장기 유지보수 |
| **P3**(선택) | Android yt-dlp 임베드(youtubedl-android/Chaquopy) (§2) | 최대 커버리지, 단 APK·유지비 큼(+Deno 동반 필요) |

**한 줄 결론**: 재생 파이프라인과 "원본 URL만 영속화" 원칙은 이미 견고하다. 남은 일은 ① 등록/추출 캐시/파일을 **3계층으로 명시 분리**, ② 다운로드를 모달에서 **관리형 큐로 승격**, ③ "모든 동영상"을 **법적으로 방어 가능한 "개인 소장·접근 권한 있는 콘텐츠"로 재정의**하는 것이다. **2026-07 재조사가 더한 것**: ④ yt-dlp의 **외부 JS 런타임(Deno) 의존**에 대응(진단→self-heal 번들), ⑤ 신규 요구인 **웹페이지 동영상 '가져오기'(인앱 브라우저 컨텍스트 메뉴 + 외부 브라우저 핸드오프 + 백그라운드 상주)** 내장. DRM 우회는 절대 넘지 말 선이며, 현재 코드가 그 선 안(봇 차단 우회 ≠ DRM 해독)에 있음을 코드·문서·UI에서 계속 유지하는 것이 최대 방어책이다.

---

### 부록: 주요 관련 파일

- `lib/services/media_url_resolver.dart` — 해석 체인
- `lib/services/ytdlp.dart` — yt-dlp 연동·self-heal·impersonate
- `lib/services/stream_proxy.dart` — MPEG-TS 루프백 프록시
- `lib/services/download/adaptive_downloader.dart` — HLS/DASH 조립(ffmpeg 부재 한계)
- `lib/services/link_store.dart`, `lib/models/video_source.dart` — 등록/라이브러리·데이터 모델
- `lib/models/media_item.dart`, `lib/services/board_controller.dart` — 보드·재추출
- `lib/widgets/webview_player_page.dart` — Android WebView 폴백(스니핑 미연동)
- `lib/services/youtube_resolver.dart`, `instagram_resolver.dart` — 사이트별 순수 Dart 파서
- `docs/VOD_FETCH.md` — Cloudflare 차단·프록시 원리
