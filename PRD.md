# PhotoID — 여권/증명사진 편집앱 PRD

> **버전**: 0.1 (초안)
> **작성일**: 2026-04-17
> **플랫폼**: Flutter (iOS / Android)
> **타겟 시장**: 한국, 일본

---

## 1. 개요

### 1.1 제품 정의
Flutter 기반 여권/증명사진 전용 모바일 편집 앱. 사용자가 카메라로 촬영하거나 갤러리에서 사진을 불러온 뒤, Gemini (Nano Banana) API를 통해 배경을 자동 제거하고 규격에 맞게 편집·출력한다.

### 1.2 핵심 가치 제안
- **간단함**: 3탭 이내로 완성 (선택 → 편집 → 저장)
- **자동화**: AI 기반 배경 제거로 포토샵 불필요
- **정확한 규격**: 한국/일본 공식 증명사진 규격 내장
- **인쇄 가능**: 4×6인화 레이아웃 PDF 지원

### 1.3 비-목표 (Non-Goals)
- 일반 사진 편집 기능 (필터, 보정 등)
- 소셜 기능 (공유, 피드)
- 동영상 편집
- AI 얼굴 보정/성형

---

## 2. 타겟 & 규격

### 2.1 주 사용자
- 한국/일본 여권·비자 발급 대상자
- 취업/학교 지원용 증명사진 필요자
- 스튜디오 방문 부담을 줄이려는 20–40대

### 2.2 지원 규격 (v1)

| 국가 | 용도 | 규격 (mm) | DPI |
|------|------|-----------|-----|
| 🇰🇷 한국 | 여권 | 35 × 45 | 300 |
| 🇰🇷 한국 | 주민등록증 | 35 × 45 | 300 |
| 🇰🇷 한국 | 반명함 | 30 × 40 | 300 |
| 🇯🇵 일본 | 여권 | 35 × 45 | 300 |
| 🇯🇵 일본 | 비자 | 45 × 45 | 300 |
| 🇯🇵 일본 | 마이넘버 카드 | 30 × 40 | 300 |
| 🇯🇵 일본 | 이력서(履歴書) | 30 × 40 | 300 |

### 2.3 배경색 옵션
- **기본**: 흰색 (#FFFFFF)
- **선택**: 하늘색 (#B3D9FF), 파란색 (#4A90E2), 회색 (#D3D3D3), 베이지 (#F5F0E1)

---

## 3. 핵심 기능

### 3.1 기능 목록 (MVP)

| # | 기능 | 우선순위 | 설명 |
|---|------|---------|------|
| F1 | 카메라 촬영 | P0 | 가이드라인 오버레이 포함 |
| F2 | 갤러리 불러오기 | P0 | 기기 저장소 사진 선택 |
| F3 | 규격 선택 | P0 | 국가 → 용도 선택 UI |
| F4 | AI 배경 제거 | P0 | Gemini Nano Banana 서버 경유 호출 |
| F5 | 배경색 변경 | P0 | 팔레트에서 선택 |
| F6 | 얼굴 크롭 자동화 | P0 | 얼굴 위치·크기 규격 맞춤 |
| F7 | 수동 조정 | P1 | 위치·크기 미세 조정 |
| F8 | 갤러리 저장 | P0 | PNG, 원본 해상도 |
| F9 | 인쇄 레이아웃 PDF | P1 | 4×6인화지에 n장 배치 |
| F10 | 결제/워터마크 제거 | P1 | 건당 결제 or 구독 |
| F11 | 다국어 (ko/ja/en) | P0 | 시스템 언어 기반 |

### 3.2 규격 검증 규칙
- **얼굴 비율**: 전체 높이의 70–80%
- **눈 위치**: 상단에서 30–40%
- **여백**: 머리 위 상단 여백 5–10%
- **얼굴 정면**: ±15° 이내 (v2에서 검증)
- **해상도**: 최소 600×800px 이상 권장

---

## 4. 서비스 플로우

### 4.1 플로우 A: 촬영 → 편집

```
[홈] → [규격 선택] → [카메라 촬영 (가이드 오버레이)]
  → [AI 배경 제거 중…] → [편집 화면]
  → [배경색 선택] → [위치 조정]
  → [저장 / PDF 생성]
```

### 4.2 플로우 B: 갤러리 사진 → 편집

```
[홈] → [규격 선택] → [갤러리에서 선택]
  → [AI 배경 제거 중…] → [편집 화면]
  → [배경색 선택] → [위치 조정]
  → [저장 / PDF 생성]
```

### 4.3 공통 에러 플로우
- **얼굴 미감지** → "얼굴이 보이지 않아요. 다시 찍어주세요" 안내
- **복수 얼굴 감지** → "혼자 찍어주세요" 안내
- **네트워크 오류** → 재시도 버튼
- **API 쿼터 초과** → "잠시 후 다시 시도" 안내

---

## 5. 기술 스택

### 5.1 클라이언트 (Flutter)

| 영역 | 패키지/도구 | 비고 |
|------|-----------|------|
| 프레임워크 | Flutter 3.38+ (Dart 3.9+) | |
| 상태관리 | flutter_riverpod ^2.x | |
| 라우팅 | go_router ^14.x | |
| HTTP | dio ^5.x | |
| **카메라** | camera ^0.11.x (+ camera_android_camerax 자동) | CameraX 1.5.2 기반 안정성 개선 |
| **얼굴 감지** | google_mlkit_face_detection | Euler 각도로 정면 검증 |
| **갤러리 선택** | wechat_assets_picker ^9.x | iOS14+ Limited Access + HEIC→JPEG 자동 |
| EXIF 보정 | flutter_exif_rotation / image.bakeOrientation | Gemini 업로드 전 필수 |
| 이미지 처리 | image ^4.x | 리사이즈/Laplacian 블러검사 |
| 이미지 압축 | flutter_image_compress | EXIF bake 후 사용 |
| PDF 생성 | pdf, printing | 4×6 인화 레이아웃 |
| **로컬 DB** | drift ^2.32 + drift_flutter + sqlite3_flutter_libs | 타입세이프, Riverpod StreamProvider 연동 |
| DB 암호화 | encrypted_drift + SQLite3MultipleCiphers | 키는 Keychain/Keystore |
| 보안 저장소 | flutter_secure_storage | 카카오 토큰, DB 암호키 |
| 빌드 | build_runner, drift_dev | 코드생성 |
| **카카오 로그인** | kakao_flutter_sdk_user (공식) | 한국 로케일 전용 노출 |
| **LINE 로그인** | flutter_line_sdk (공식) | 일본 로케일 전용 노출 |
| Apple 로그인 | sign_in_with_apple | iOS 심사 필수 (4.8 가이드라인) |
| Google 로그인 | google_sign_in | 양 시장 공통 |
| 결제 | in_app_purchase | IAP/Play Billing |
| 다국어 | flutter_localizations, intl | ko/ja/en |

### 5.2 백엔드

| 영역 | 기술 |
|------|------|
| 런타임 | Node.js (Express/Fastify) 또는 Python (FastAPI) |
| AI API | Google Gemini 2.5 Flash Image (Nano Banana) |
| 스토리지 | 임시 이미지 메모리 처리 (저장 안 함) |
| 인증 | API Key + 디바이스 ID 기반 Rate Limit |
| 배포 | CodeB Blue-Green (api.codeb.kr) |
| 로깅 | 요청 메타데이터만, 이미지는 저장 금지 |

---

### 5.3 카메라 구현 세부 (리서치 반영)

**핵심 원칙**
- `ResolutionPreset.veryHigh` + `AspectRatio(controller.value.aspectRatio)` 래핑 (iOS stretch 버그 회피)
- `lockCaptureOrientation(DeviceOrientation.portraitUp)` 필수 (iPad 크롭 이슈 대응)
- `enableAudio: false` (증명사진 앱 오디오 불필요, 권한 최소화)
- `imageFormatGroup`: Android=`yuv420`, iOS=`bgra8888` (ML Kit 호환)

**실시간 가이드 오버레이**
- `CustomPainter`로 반투명 마스크 + 얼굴 타원 `drawOval`
- ML Kit 프레임 처리: 300–500ms throttle + `isProcessing` 플래그
- 판정 기준: `|euler.y| < 8°`, `|euler.x| < 8°`, bbox 중심이 타원 중심 ±5%

**품질 검증 (캡처 직전)**
- **조명**: Y-plane 평균 밝기 80–200
- **블러**: 얼굴 bbox 영역 Laplacian variance > 100
- **얼굴 각도**: Euler ±8°
- **해상도**: 최소 413×531 (ICAO 여권)

**주의사항**
- EXIF orientation 자동 적용 안됨 → 업로드 전 `bakeOrientation()` 필수
- 전면 카메라 삼성/샤오미 mirrored 저장 → 후처리 `flip(horizontal)`
- 20MP 사진 UI isolate 디코딩 시 OOM → `compute()` / `Isolate.run` 분리
- 라우트 이탈 시 `stopImageStream()` (go_router `onExit`)
- Gemini 업로드 전 1024px 리사이즈 + JPEG q85 (평균 200KB)

### 5.4 로컬 DB 설계 (Drift)

**저장 원칙**: 이미지 파일은 `getApplicationDocumentsDirectory()`에 UUID 파일명으로 저장, DB는 경로·메타데이터만 보관 (BLOB 금지 — DB 팽창·백업 실패 원인).

**스키마 (v1)**

```dart
// edit_history: 편집 이력
class EditHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sourcePath => text()();           // 원본 상대경로
  TextColumn get outputPath => text()();           // 결과 상대경로
  TextColumn get thumbnailPath => text().nullable()();
  TextColumn get preset => text()();               // "kr_passport" etc
  TextColumn get paramsJson => text()();           // 배경색, 크롭 등
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();  // soft delete
}

// purchases: 결제 이력 (서버 검증의 보조 캐시)
class Purchases extends Table {
  TextColumn get id => text()();                   // PK
  TextColumn get productId => text()();
  TextColumn get platform => text()();             // ios/android
  TextColumn get transactionId => text()();
  TextColumn get receiptHash => text()();          // SHA-256
  DateTimeColumn get purchasedAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime().nullable()();
  TextColumn get status => text()();               // active/expired/refunded
}

// settings: KV 스토어
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get valueJson => text()();
  DateTimeColumn get updatedAt => dateTime()();
}
```

**암호화**: `encrypted_drift` + SQLite3MultipleCiphers. 암호키는 최초 실행 시 생성 → `flutter_secure_storage`(iOS Keychain / Android Keystore)에 보관.

**결제 검증**: DB는 캐시일 뿐. 재설치/복원 시 반드시 서버에서 App Store / Play Billing 영수증 재검증.

### 5.5 인증 전략 (리서치 반영)

**로케일 분기 UX**
- `ko` 로케일 → [카카오] + [Apple] + [Google] 순서
- `ja` 로케일 → [LINE] + [Apple] + [Google] 순서
- 카카오는 일본 인지도 낮음 → 일본 노출 안 함
- LINE은 한국 노출 안 함

**iOS 심사 요구사항**: 서드파티 소셜 로그인(카카오/LINE/Google) 제공 시 **Sign in with Apple 동등 노출 의무** (App Store 가이드 4.8).

**카카오 설정 체크**
- iOS: `Info.plist`에 `kakao{NATIVE_APP_KEY}` URL Scheme, `LSApplicationQueriesSchemes`에 `kakaokompassauth`, `kakaolink`, `kakaoplus` 등록
- Android: `AndroidManifest`에 `AuthCodeCustomTabsActivity` + intent-filter(`exported="true"` 필수), `<queries>`에 `com.kakao.talk`
- 플로우: `isKakaoTalkInstalled()` → 네이티브 앱 OAuth, 미설치 시 Chrome Custom Tabs 폴백
- 토큰: `TokenManagerProvider`를 `flutter_secure_storage` 기반으로 교체 (기본 SharedPreferences는 보안 취약)
- 범위: `account_email`, `profile_nickname` (전화번호는 비즈앱 전환 필요)
- 탈퇴 시 반드시 `unlink()` 호출

**LINE 설정 체크**
- LINE Developers 콘솔에서 채널 별도 생성 (한국 LINE과 분리)
- iOS URL Scheme: `line3rdp.{bundleId}`
- 로그인 scope: `profile`, `openid`, `email`

**백엔드 account linking**: 동일 이메일 기준으로 한 사용자의 여러 소셜 ID 병합.

### 5.6 계정 모델 DB

```dart
class Accounts extends Table {
  TextColumn get userId => text()();              // 서버 발급 UUID (PK)
  TextColumn get provider => text()();            // kakao/line/apple/google
  TextColumn get providerUserId => text()();      // 공급자 측 ID
  TextColumn get email => text().nullable()();
  TextColumn get displayName => text().nullable()();
  DateTimeColumn get linkedAt => dateTime()();
}
```

액세스/리프레시 토큰은 DB가 아니라 **`flutter_secure_storage`**에 저장.

---

## 6. 시스템 아키텍처

```
┌──────────────┐    HTTPS     ┌─────────────────┐
│  Flutter App │ ───────────→ │  PhotoID API    │
│              │              │  (Node/Python)  │
│  - 카메라    │ ←─────────── │                 │
│  - 편집기    │   PNG 응답   │  - Auth/Quota   │
│  - PDF       │              │  - 이미지 프록시 │
└──────────────┘              └────────┬────────┘
                                       │
                                       │ Gemini API
                                       ▼
                              ┌─────────────────┐
                              │ Google Gemini   │
                              │ 2.5 Flash Image │
                              │ (Nano Banana)   │
                              └─────────────────┘
```

**원칙**
- API 키는 절대 클라이언트에 노출하지 않음
- 서버는 이미지를 영구 저장하지 않음 (메모리 처리 후 폐기)
- 요청당 최대 크기 제한 (예: 10MB)
- Rate Limit: 디바이스 ID당 시간당 20건 (무료 체험 기준)

---

## 7. API 명세 (개략)

### 7.1 `POST /api/v1/remove-background`

**Request**
```json
{
  "device_id": "uuid",
  "image": "<base64>",
  "format": "png"
}
```

**Response**
```json
{
  "success": true,
  "image": "<base64>",
  "processing_time_ms": 1843
}
```

### 7.2 `POST /api/v1/face-detect` (v2, 선택)
얼굴 위치/크기 검증 결과 반환 (규격 검증용)

### 7.3 `GET /api/v1/quota`
현재 디바이스의 잔여 무료 할당량 조회

---

## 8. UI/UX 원칙

### 8.1 디자인 톤
- **미니멀**: 불필요한 요소 제거, 여백 중심
- **친숙함**: 한국/일본 모두 거부감 없는 중성 톤
- **명확함**: 각 화면에서 다음 액션이 즉시 보임

### 8.2 주요 화면
1. **홈**: "새 사진 만들기" CTA 하나
2. **규격 선택**: 국가 탭 → 용도 그리드
3. **촬영**: 반투명 가이드 오버레이 (얼굴 타원)
4. **편집**: 하단 바에 배경색/조정/저장
5. **완료**: 미리보기 + 저장/PDF/공유

### 8.3 접근성
- 최소 터치 영역 44×44pt
- 다크모드 지원
- 스크린리더 레이블 (VoiceOver / TalkBack)

---

## 9. 비기능 요구사항

| 항목 | 목표 |
|------|------|
| AI 처리 시간 | P95 < 5초 |
| 앱 콜드 스타트 | < 2초 |
| 앱 크기 | < 50MB (iOS), < 30MB (Android) |
| 크래시율 | < 0.5% |
| 지원 OS | iOS 14+, Android 8.0+ (API 26) |
| 오프라인 | 편집 화면은 오프라인 작동, AI만 온라인 |

---

## 10. 수익 모델

### 10.1 Freemium
- **무료**: 사진당 워터마크 포함, 월 3건 제한
- **건당 결제**: ₩2,900 / ¥300 (워터마크 제거)
- **월 구독**: ₩4,900 / ¥500 (무제한)

### 10.2 결제 플랫폼
- iOS: In-App Purchase (App Store)
- Android: Google Play Billing

---

## 11. 마일스톤

| 단계 | 기간 | 내용 |
|------|------|------|
| M1: 설계 | 1주 | 와이어프레임, API 스펙 확정 |
| M2: 백엔드 MVP | 1주 | Gemini 연동 API, Rate Limit |
| M3: Flutter MVP | 2주 | 플로우 A/B, 저장 |
| M4: 결제 연동 | 1주 | IAP, 워터마크 |
| M5: PDF/인쇄 | 0.5주 | 4×6 레이아웃 |
| M6: 다국어/QA | 1주 | ko/ja/en, 테스트 |
| M7: 스토어 배포 | 0.5주 | 심사, 출시 |

**총 예상**: 약 7주

---

## 12. 리스크 & 대응

| 리스크 | 영향 | 대응 |
|--------|------|------|
| Gemini API 품질 부족 | 높음 | 대체: remove.bg API, 자체 MLKit |
| API 비용 급증 | 중간 | 일일 쿼터, 결제 유도 |
| 규격 변경 (정부 기준) | 낮음 | 규격 데이터 원격 설정화 |
| 앱스토어 심사 반려 | 중간 | AI 이미지 처리 명시, 개인정보 정책 |

---

## 13. 개인정보 & 컴플라이언스

- **이미지 저장 금지**: 서버는 처리 후 즉시 폐기
- **로그**: 이미지 메타데이터 없이 요청 수/시간만 기록
- **개인정보처리방침**: 한국 PIPA, 일본 APPI 준수
- **연령**: 만 13세 이상 (COPPA/아동 보호)
- **권한**: 카메라, 사진 라이브러리, (결제 시) 과금 권한

---

## 14. 향후 확장 (v2+)

- 미국/중국/동남아 규격 추가
- 여러 사람 사진에서 1명만 추출
- 의상 AI 보정 (넥타이, 셔츠 합성)
- 스튜디오 방문 예약 연동
- 웹 버전 (Flutter Web)
