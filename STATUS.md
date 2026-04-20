# PhotoID 프로젝트 현황 보고서

> **생성일**: 2026-04-17
> **목적**: iOS USB 실기기 배포(카메라 기능 검증) 직전 현황 문서화
> **분석 범위**: Flutter 앱 / iOS 배포 / 백엔드 연결 / 키·환경변수

---

## 1. Executive Summary

| 항목 | 결론 |
|------|------|
| **현재 카메라 단독 테스트** | **가능** (촬영·얼굴감지·품질검증까지 실기기에서 동작) |
| **배경제거 E2E 테스트** | **불가능** (API URL 하드코딩 + 서버 미기동) |
| **로그인 테스트** | **불가능** (카카오/LINE 키 플레이스홀더) |
| **iOS USB 배포 자체** | **4개 블로커 해결 후 가능** |
| **추정 블로커 해결 시간** | 30~60분 (키 발급 제외) |

**권장 최단 경로**: 카메라 단독 시연 → 백엔드 ngrok 띄우고 배경제거 E2E → 로그인은 이후

---

## 2. 기능별 구현 매트릭스

| 화면 | 상태 | 실기기 작동 | 핵심 누락 |
|------|------|------------|----------|
| 홈 | ✅ 완성 | ✓ | — |
| 인증 | ✅ 완성 | ⚠️ (키 필요) | Kakao/LINE 실제 키 |
| 규격 선택 | ✅ 완성 | ✓ | — |
| 카메라 | 🟡 부분 | ✓ (촬영만) | — |
| 갤러리 | ✅ 완성 | ✓ | — |
| 편집 | 🟡 부분 | ✗ | API URL + 백엔드 기동 |
| 결과 | 🔴 스텁 | ✗ | PDF 생성, 갤러리 저장 |

**테스트**: 3/3 통과하지만 커버리지 최소 (DB 2개 + widget 1개). 카메라·API·Auth 미커버.

---

## 3. iOS USB 배포 블로커 (해결 순서대로)

### 블로커 1: CocoaPods 미설치 ⚠️ 필수
- **증상**: `ios/Pods/` 없음, `Podfile.lock` 없음
- **해결**:
  ```bash
  cd /Users/blee/Desktop/Blee-project/new/app
  flutter clean
  flutter pub get
  cd ios && pod install --repo-update
  ```

### 블로커 2: Deployment Target 불일치 ⚠️ 필수
- **증상**: Xcode 프로젝트 `IPHONEOS_DEPLOYMENT_TARGET = 12.0` / Podfile `platform :ios, '15.5'` / ML Kit은 15.5+ 요구
- **해결** (Xcode에서):
  - `Runner.xcworkspace` 열기 → Runner 타겟 → General → Minimum Deployments → **iOS 15.5**로 변경

### 블로커 3: Sign in with Apple entitlements 누락 ⚠️ iOS 심사 시 필수
- **증상**: `Runner.entitlements` 파일 없음
- **해결** (Xcode에서):
  - Runner → Signing & Capabilities → **+ Capability → Sign in with Apple** 추가
  - 자동으로 `Runner.entitlements` 생성됨
  - Apple Developer 포털에서 해당 App ID에도 capability 등록 필요 (심사용)
- **주의**: 카메라 단독 테스트에는 필수 아님 (로그인 UI에서 Apple 버튼만 작동 안 함)

### 블로커 4: env.json 미생성 ⚠️ 필수
- **증상**: `app/env.json` 없음 → `flutter run` 시 플레이스홀더 값 그대로 사용 → Kakao/LINE 런타임 에러, API 호출 실패
- **해결**:
  ```bash
  cd /Users/blee/Desktop/Blee-project/new/app
  cp env.json.example env.json
  # env.json 편집 (아래 §5 참조)
  ```

### 이미 해결됨 ✅
- Xcode 16.4 설치됨
- CocoaPods 1.16.2 설치됨
- Team 35646FR43X 자동 서명 설정됨
- Bundle ID `kr.codeb.photoid.photoid` 설정됨
- Info.plist 권한 메시지 (카메라/사진) 한국어로 설정됨
- 모든 네이티브 플러그인 `GeneratedPluginRegistrant.m`에 등록됨

---

## 4. 백엔드 연결 전략 (3옵션)

### 옵션 A: 로컬 Wi-Fi + HTTP (비추천)
- Mac에서 서버 실행 → `http://<MacIP>:8080`
- **문제**: iOS ATS가 HTTP 차단 → Info.plist에 예외 추가 필요

### 옵션 B: ngrok 터널 (**권장**)
- `ngrok http 8080` → HTTPS URL 자동 발급
- ATS 예외 불필요
- 재시작마다 URL 바뀜 (유료 플랜은 고정)
- ```bash
  # 서버 터미널
  cd server && npm run dev
  # 다른 터미널
  ngrok http 8080
  # → https://xxxx-xx-xx.ngrok.io 복사 → env.json PHOTOID_API_BASE에 붙여넣기
  ```

### 옵션 C: CodeB 프로덕션 배포
- `/we:deploy photoid-api` → `https://api.photoid.codeb.kr`
- 실제 키·쿼터·Redis 전부 필요
- 심사 전 최종 단계에서

**추천 흐름**: A는 건너뛰고 → **B(ngrok)로 E2E 검증** → C(CodeB)로 최종 배포

---

## 5. 키/환경변수 전체 (9개)

### 최소 테스트 경로별 필요 키

| 시나리오 | 필요한 키 | 비고 |
|---------|----------|------|
| **카메라 단독 촬영** | 없음 (플레이스홀더 OK) | 로그인 없이 홈→규격→카메라 진입 |
| **배경제거 E2E** | `GEMINI_API_KEY` + `PHOTOID_API_BASE` | 서버 기동 필요 |
| **카카오 로그인** | `KAKAO_NATIVE_APP_KEY` + iOS URL Scheme 교체 | |
| **LINE 로그인** | `LINE_CHANNEL_ID` | |
| **프로덕션 심사** | 위 + Apple Team + Google OAuth | |

### 키 발급처

| 키 | 발급처 | 용도 |
|----|--------|------|
| `GEMINI_API_KEY` | https://aistudio.google.com/app/apikey | 서버: Gemini 배경제거 |
| `KAKAO_NATIVE_APP_KEY` | https://developers.kakao.com | 앱: 카카오 로그인 (한국) |
| `LINE_CHANNEL_ID` | https://developers.line.biz | 앱: LINE 로그인 (일본) |
| `PHOTOID_API_BASE` | ngrok URL 또는 배포 도메인 | 앱: 백엔드 연결 |
| `REDIS_URL` | CodeB `db.codeb.kr:6379` | 서버: 쿼터 (선택, 없으면 fail-open) |
| Apple Team ID | Apple Developer | iOS 빌드 (이미 35646FR43X 설정됨) |
| Google OAuth Client ID | Google Cloud Console | Google 로그인 (아직 미설정) |

### 교체 파일 매핑

**Kakao 키 교체 시 4개 파일 수정 필요**:
1. `app/env.json` (KAKAO_NATIVE_APP_KEY)
2. `app/ios/Runner/Info.plist:68` (`kakaoKAKAO_NATIVE_APP_KEY_HERE` → `kakao<실제키>`)
3. `app/android/app/src/main/res/values/strings.xml:7` (kakao_app_key)
4. `app/android/app/src/main/AndroidManifest.xml:55-56` (intent-filter scheme)

**LINE/PHOTOID_API_BASE**: env.json만 수정하면 됨 (dart-define)

### env.json 템플릿

```json
{
  "KAKAO_NATIVE_APP_KEY": "REPLACE_ME",
  "LINE_CHANNEL_ID": "REPLACE_ME",
  "PHOTOID_API_BASE": "https://your-ngrok-url.ngrok.io"
}
```

### server/.env 템플릿

```bash
GEMINI_API_KEY=AIza...  # aistudio에서 발급
GEMINI_MODEL=gemini-2.5-flash-image
PORT=8080
NODE_ENV=development
CORS_ORIGINS=*
# REDIS_URL 생략 시 fail-open 동작
```

---

## 6. 권장 실행 계획 (단계별)

### Phase 1: 카메라 단독 시연 (30분)
목적: USB 연결된 iOS 기기에서 촬영·얼굴감지 확인

```bash
# 1. Flutter 의존성 + CocoaPods
cd /Users/blee/Desktop/Blee-project/new/app
flutter clean && flutter pub get
cd ios && pod install --repo-update && cd ..

# 2. Xcode 설정
open ios/Runner.xcworkspace
# → Runner 선택 → General → Deployment Target 15.5로 변경
# → Signing & Capabilities → + Capability → Sign in with Apple 추가
# → Xcode 닫기

# 3. env.json (최소)
cat > env.json <<EOF
{
  "KAKAO_NATIVE_APP_KEY": "REPLACE_ME",
  "LINE_CHANNEL_ID": "REPLACE_ME",
  "PHOTOID_API_BASE": "https://api.photoid.local"
}
EOF

# 4. 기기 연결 확인
flutter devices

# 5. 실행 (기기 ID 지정)
flutter run -d <iPhone-device-id> --dart-define-from-file=env.json
```

**검증 포인트**:
- 홈 → "새 사진 만들기" → 규격 선택 (예: 한국 여권) → "촬영" → 카메라 권한 팝업 → 프리뷰 + 얼굴 타원 오버레이 → 촬영 → editor 진입
- editor에서 "배경제거 중…" 후 에러 (API URL 미설정) — **여기서 stop**

### Phase 2: 배경제거 E2E (60분)
목적: 실제 배경제거 결과 확인

```bash
# 1. GEMINI_API_KEY 발급 (aistudio.google.com)
# 2. 서버 .env 설정
cd /Users/blee/Desktop/Blee-project/new/server
cp .env.example .env
# GEMINI_API_KEY=... 추가

# 3. 서버 실행
npm install && npm run dev
# → Listening on :8080

# 4. ngrok 터널 (다른 터미널)
ngrok http 8080
# → https://xxxx.ngrok.io 복사

# 5. env.json 업데이트
# PHOTOID_API_BASE를 ngrok URL로 교체

# 6. 앱 재빌드 + 배포
cd ../app
flutter run -d <iPhone-device-id> --dart-define-from-file=env.json
```

**검증 포인트**:
- 촬영 → editor → 배경제거 결과 이미지 표시 → 배경색 변경 → 저장

### Phase 3: 로그인 테스트 (키 발급 시간에 따라 1~3일)
- Kakao Developers에 앱 등록 → 네이티브 앱 키 복사
- LINE Developers에 채널 생성 → Channel ID 복사
- env.json + Info.plist + AndroidManifest + strings.xml 교체
- Apple Developer 포털에서 Sign in with Apple capability 활성화

### Phase 4: 저장/PDF/인앱결제 마무리
- `gallery_saver` 추가 또는 `photo_manager.saveImage`로 갤러리 저장
- PDF 생성 실제 동작 확인 (pdf_layout_service 연결)
- 인앱결제 로직 구현

### Phase 5: CodeB 프로덕션 배포 + 심사 준비
- `/we:deploy photoid-api`
- Redis 연결 (`db.codeb.kr:6379`)
- CORS_ORIGINS 프로덕션 도메인
- 앱스토어 심사 자료 (개인정보 처리방침, 스크린샷 등)

---

## 7. 플레이스홀더 전수 리스트 (9개)

| 위치 | 플레이스홀더 |
|------|-------------|
| `app/lib/main.dart:33` | `KAKAO_NATIVE_APP_KEY_HERE` |
| `app/lib/main.dart:39` | `LINE_CHANNEL_ID_HERE` |
| `app/env.json.example:2` | `REPLACE_ME` (Kakao) |
| `app/env.json.example:3` | `REPLACE_ME` (LINE) |
| `app/ios/Runner/Info.plist:68` | `kakaoKAKAO_NATIVE_APP_KEY_HERE` |
| `app/android/.../AndroidManifest.xml:55-56` | `kakaoKAKAO_NATIVE_APP_KEY_HERE` |
| `app/android/.../strings.xml:7` | `KAKAO_NATIVE_APP_KEY_HERE` |
| `app/lib/src/services/api/photoid_api_client.dart:16` | `https://api.photoid.local` (기본값) |
| `server/.env.example:9` | `your-key-here` (Gemini) |

---

## 8. 주요 TODO / 향후 작업

- `app/lib/src/features/editor/controllers/editor_controller.dart:98` — 갤러리 저장 (gallery_saver 또는 photo_manager)
- `app/lib/src/features/result/result_screen.dart:74-76` — PDF 생성 실제 구현
- `app/lib/src/data/database.dart:18` — SQLite 암호화 (encrypted_drift)
- 테스트 커버리지 확대 (현재 3개 → 플로우별 통합 테스트 추가)
- 아이콘/스플래시/런치스크린
- i18n 전체 번역 (ko/ja/en arb 파일)

---

## 9. 참고 링크

- [Gemini API 발급](https://aistudio.google.com/app/apikey)
- [Kakao Developers](https://developers.kakao.com)
- [LINE Developers](https://developers.line.biz)
- [Apple Developer - Sign in with Apple](https://developer.apple.com/sign-in-with-apple/)
- [Flutter iOS 배포 가이드](https://flutter.dev/docs/deployment/ios)
- [ngrok 설치/사용법](https://ngrok.com/docs/getting-started/)
- 프로젝트 내부: `PRD.md`, `docs/API.md`, `docs/ADR-*.md`
