# PhotoID 기술스택 & Nano Banana 역할 보고서

> **작성일**: 2026-04-17
> **버전**: 1.0
> **근거**: 3개 리서치 에이전트 + 사용자 방향 전환 + 다른 AI 검토
> **참고 문서**: `PRD.md`, `PRINT_LAYOUT.md`, `STATUS.md`

---

## TL;DR

**Nano Banana는 전체 스택이 아니라 "보정 레이어 하나"입니다.** 증명사진 앱 파이프라인은 최소 4개 레이어로 구성되며, 각 레이어는 **서로 다른 기술**이 맡는 게 정답입니다.

```
┌──────────────────────────────────────────────────────────┐
│ Layer 1: 온디바이스 비전 (Flutter + camera + ML Kit)      │ ← 결정적
│ Layer 2: 생성형 AI 보정 (Gemini 2.5 Flash Image)          │ ← 생성
│ Layer 2.5: 클라이언트 결정적 프레이밍 (ML Kit + image)     │ ← 결정적 (NEW)
│ Layer 3: 업스케일 (Vertex AI Imagen 4 upscale)            │ ← 생성
│ Layer 4: 결정적 시트 출력 (Flutter image / Dart)          │ ← 결정적
└──────────────────────────────────────────────────────────┘
```

> **L2.5 (Framing) 신설 이유**: Gemini 공식 문서가 "aspect ratio/crop은 보장
> 하지 않는다"고 명시. 정수리 짤림·상체 비율 불량을 사용자가 받기 전에 클라이언트
> 가 ML Kit으로 얼굴 bbox+랜드마크를 재검출 → preset별 머리/눈 비율 규칙으로
> crop·scale을 결정적으로 수행한다. AI는 배경/보정만, 픽셀 위치는 코드가.
> 구현: `lib/src/features/editor/services/face_framing_service.dart`.

---

## 1. 제품 방향 (컨텍스트)

**앱 정체성**: 관공서 제출용이 아니라 **일반 사진 인화소(Snapfish/스냅스류)에 업로드하는 컷 시트 생성기**. 사용자가 인화 후 가위로 잘라 사용.

**벤치마크**: snaps.com 증명사진 서비스
- 반명함 8매 (3×4cm) / 주민·여권 8매 (3.5×4.5cm) / 명함 3매 (5×7cm)
- 단일가 1,150원

**차별점**: snaps는 원본 사진을 인화만 / PhotoID는 **AI 보정 + 시트 데이터 파일 제공** (인화는 외부)

---

## 2. 4-Layer 기술스택 (확정)

| 레이어 | 책임 | 기술 | 결정적/생성 | 위치 |
|-------|------|------|-----------|------|
| **L1. 비전** | 카메라, 얼굴 감지, 정면성, 눈높이, 흐림 검사 | Flutter `camera` + `google_mlkit_face_detection` | 결정적 | 온디바이스 |
| **L2. 보정** | 피부톤 정리, 잡티 완화, 배경 단색 교체, 머리카락 경계 정돈, 조명 평탄화 | **Google Gemini 2.5 Flash Image (Nano Banana)** | 생성적 | 서버 |
| **L2.5. 프레이밍** | 얼굴 재검출, 머리비율 70~80% / 눈위치 35% 정렬, preset 픽셀(420×560/480×620/540×540/640×900) crop+scale | `google_mlkit_face_detection` + `image` | **결정적** | 클라이언트 |
| **L3. 업스케일** | 1024px → 2048px (2x) 고해상도 변환 | **Vertex AI Imagen 4 upscale-preview** | 생성적 | 서버 |
| **L4. 시트 출력** | 규격 크롭, 8매/3매 배치, 재단선, JPG/PNG 인코딩, EXIF 주입 | Dart `image` 패키지 | 결정적 | 클라이언트 (또는 서버 옵션) |

**원칙**: 결정적 작업(크롭·배치·픽셀 계산)은 코드가, 생성 작업(보정·업스케일)은 AI가. 거꾸로 하면 품질 불안정.

---

## 3. Nano Banana 역할 범위 (명시적 선긋기)

### Nano Banana가 **하는 것**
- 배경을 단색(흰/하늘/회색/베이지)으로 교체
- 조명 평탄화 (그림자 약화)
- 경미한 피부 보정 (잡티/여드름만)
- 머리카락/윤곽 경계 정돈

### Nano Banana가 **하지 않는 것**
- ❌ 얼굴 각도/정면성 판정 (L1이 담당)
- ❌ 규격 mm/DPI 크롭 (L4가 담당 — AI는 픽셀 정확성 보장 못함)
- ❌ 시트 배치 (L4가 담당 — 재단선/여백 흔들림 방지)
- ❌ 업스케일 (L3이 담당 — Gemini 출력은 1024px 고정)
- ❌ 과도한 미용 (이목구비 변형, 피부 플라스틱화) — 프롬프트로 차단

### Nano Banana의 본질적 한계 (수용)
- **신원 드리프트**: 미세한 눈 모양/코 변형 가능 → 컨슈머용으로는 허용, 여권 제출용은 비추천
- **SynthID 워터마크**: 불가역 삽입 (AI 탐지기에 감지됨) — 컨슈머 용도라 허용
- **1024px 출력 한계**: Nano Banana 2(3.1) 전까지는 고정 → L3 업스케일로 해결
- **투명 PNG 불안정**: 단색 배경 교체 방식으로 우회 (투명 알파 채널 요구 X)

---

## 4. 클라이언트 ↔ 서버 책임 분리

```
┌─────────────────────────────────────────────────────────────────┐
│ Flutter 클라이언트 (iOS/Android)                                 │
│                                                                 │
│  [L1 카메라/ML Kit] → 촬영 → 얼굴 검사 통과                      │
│       │                                                         │
│       ↓ HTTPS POST /api/v1/retouch-portrait                     │
│       │ multipart: image + preset + bg_color                    │
│                                                                 │
│                                  ┌──────────────────────────┐   │
│                                  │   서버 (Fastify + TS)    │   │
│                                  │                          │   │
│                                  │   [L2] Gemini 보정       │   │
│                                  │         ↓                │   │
│                                  │   [L3] Imagen 2x 업스케일│   │
│                                  │         ↓                │   │
│                                  │   image/png 바이너리 응답│   │
│                                  └──────────────────────────┘   │
│       │                                                         │
│       ↓ PNG 수신                                                 │
│                                                                 │
│  [L4 시트 배치] → 8매/3매 레이아웃 → JPG (sRGB 300dpi)           │
│       ↓                                                         │
│  갤러리/공유/PDF                                                 │
└─────────────────────────────────────────────────────────────────┘
```

**분리 이유**:
- **키 보안**: `GEMINI_API_KEY`, Imagen 키를 클라이언트에 노출 금지
- **쿼터/과금 통제**: 서버 Redis로 디바이스당 시간당 N회 제한
- **비용 관리**: AI 호출 로깅, 사용자별 과금 분리
- **모델 교체 자유도**: Nano Banana → 3.1 → 3 Pro → 대안 모델로 갈아타기 쉬움

---

## 5. API 계약 재정의 (현재 불일치 → 수정)

### 현재 문제
| 항목 | 앱 기대 | 서버 실제 | 문서 |
|------|---------|----------|------|
| 응답 포맷 | PNG 바이너리 | JSON `{success, image(base64), time}` | 3자 불일치 |
| 타임아웃 | — | AbortController 생성만 (강제 안 됨) | — |
| bg_color | 전송 | 무시 | — |
| preset | 전송 | 무시 | — |
| 엔드포인트 | `/remove-background` | `/remove-background` | 의미 협소 |

### 수정안

**엔드포인트 이름**: `POST /api/v1/retouch-portrait` (의미 명확)

**요청** (multipart/form-data):
```
image: File (PNG/JPEG/WebP, 최대 10MB)
preset: "id_sm" | "id_md" | "id_lg"    # 반명함/주민여권/명함
bg_color: "#FFFFFF" | "#B3D9FF" | "#D3D3D3" | "#F5F0E1"
retouch_level: "light" | "medium"     # 기본 light (보수적)
upscale: "2x" | "none"                # 기본 2x
```

**응답**: `image/png` 바이너리 (2048×2048 내외)

**헤더**:
```
X-Processing-Time-Ms: 3421
X-Quota-Remaining: 18
X-Synthid-Inserted: true
```

**에러** (JSON):
```json
{ "error": { "code": "FACE_NOT_FOUND", "message": "..." } }
```

---

## 6. AI 프롬프트 가드레일 (이목구비 보호 필수)

```text
Task: Studio-quality ID photo retouch.

IDENTITY LOCK (CRITICAL):
- Preserve facial features EXACTLY: eyes, nose, mouth, jaw, skin texture.
- Do NOT modify face shape, eye color, or proportions.
- Keep all moles, freckles, and permanent marks.
- Result must be biometrically similar to source.

EDITS ALLOWED:
- Replace background with solid {BG_COLOR}, no shadows.
- Smooth hair-background edge with clean alpha matting.
- Even studio lighting, remove harsh facial shadows.
- {IF retouch_level=light}: minimal smoothing of temporary blemishes only.
- {IF retouch_level=medium}: subtle skin tone evening + blemish reduction.

EDITS FORBIDDEN:
- Do NOT apply makeup, whiten teeth, enlarge eyes.
- Do NOT reshape face or add any beauty filter.
- Do NOT alter expression, clothing color, or hairstyle.
- Do NOT add or remove accessories.

OUTPUT:
- Single centered subject, neutral expression, eyes open looking at camera.
- Portrait orientation, full head + upper shoulders.
- High-resolution PNG.
```

---

## 7. 업스케일 전략

### 권장: `imagen-4.0-upscale-preview` (Vertex AI)
- Scale factor: **2x** (1024 → 2048)
- 4x는 얼굴 디테일 변형 리스크 있어 v1에서 **제외**
- 낱장 1장만 업스케일 (시트 전체 X — 재단선/여백 흔들림 방지)

### 대안 (비교)
| 옵션 | 장단점 |
|------|-------|
| Imagen upscale | 공식, 품질 안정, Vertex AI 과금 복잡도 |
| Replicate Real-ESRGAN | 오픈소스, 싸지만 콜드스타트 |
| Local `image` 패키지 bilinear | 무료/오프라인, 디테일 손실 큼 |
| 앱 단에서 스킵 | 1024px로 내보내기, L4에서 bilinear 확대 (MVP 수용 가능) |

**MVP 제안**: 첫 릴리스는 **업스케일 없이** 1024px로 내보내고 L4에서 필요 시 bilinear. 실사용 피드백 후 Imagen 도입 결정.
- 근거: 반명함 30×40mm @ 300 DPI = 354×472 px → 1024px로 충분. 명함 50×70mm @ 300 DPI = 591×827 px → 1024px도 살짝 모자라지만 허용 가능. **명함만 업스케일 옵션** 고려.

---

## 8. 모델 선택 (단기·중기)

| 모델 | 단가(장) | 출력 | 추천 시점 |
|------|---------|------|----------|
| `gemini-2.5-flash-image` (Nano Banana) | $0.039 | 1024px | **v1 시작** (비용 최적) |
| `gemini-3.1-flash-image-preview` (Nano Banana 2) | $0.045~$0.151 | 최대 4K | Preview → GA 후 |
| `gemini-3-pro-image-preview` (Nano Banana Pro) | $0.134~$0.240 | 최대 4K, 14 refs | 프리미엄 티어 |
| `imagen-4.0-upscale-preview` | 별도 | 2x/4x | 업스케일 전용 |
| Vertex `imagen-3.0-capability-001` BGSWAP | $0.02 | — | **금지** (2026-06-24 종료) |

---

## 9. 예상 비용

**1,000 사용자 × 월 3건 편집 = 3,000 API 호출/월**:

| 시나리오 | Gemini | Imagen 2x 업스케일 | 월 비용 |
|---------|--------|-------------------|--------|
| MVP (업스케일 없음) | $117 | — | ~$117 |
| 명함만 업스케일 (30% 가정) | $117 | ~$30 | ~$147 |
| 전체 업스케일 | $117 | ~$100 | ~$217 |

**수익 모델 대비** (건당 ₩2,900 = ~$2.10):
- 유료 전환 10% 가정 → 300건/월 × $2.10 = $630 수입
- API 비용 $117~217로 **70~80% 마진 확보** 가능

---

## 10. 알려진 리스크 & 완화

| 리스크 | 영향 | 완화책 |
|-------|------|--------|
| 얼굴 드리프트 | 중 | 프롬프트 가드레일 + `retouch_level: light` 기본 |
| SynthID 워터마크 | 낮 (컨슈머용) | UI에 "AI 편집됨" 고지, 여권 제출 금지 명시 |
| Gemini 지연 스파이크 | 중 | 타임아웃 30초 + 재시도 1회 + 진행률 UX |
| API 비용 폭주 | 중 | 서버 Redis 쿼터 + 무료 3회/월 + Firebase App Check(클라이언트 직접호출 시) |
| iOS 온디바이스 대안 부재 | 낮 | Firebase AI Logic으로 앱 직접 호출 옵션 (v2) |
| Nano Banana Preview GA 불안정 | 중 | `gemini-2.5-flash-image`는 이미 GA. 3.x는 GA 후에 도입 |

---

## 11. 구현 수정 체크리스트 (현재 코드 대비)

### 서버 (`/server`)

- [ ] `POST /api/v1/remove-background` → **`POST /api/v1/retouch-portrait`** 엔드포인트명 변경
- [ ] 응답 포맷: JSON `{image: base64}` → **`image/png` 바이너리**
- [ ] Gemini 호출 타임아웃 **실제로 강제** (`setTimeout` race 또는 `AbortSignal.timeout`)
- [ ] `bg_color`, `preset`, `retouch_level` 필드 **실제 프롬프트에 반영**
- [ ] HEIC 입력 지원 (또는 명시적으로 거부)
- [ ] 쿼터 키를 **클라이언트 device_id 단독**에서 **서버측 IP+deviceId+JWT**로 강화
- [ ] deviceId 로깅은 **SHA-256 해시만** (현재 원문 로그)
- [ ] **Imagen 4 upscale 호출 통합** (2단계 파이프라인) — v2 또는 명함 프리셋만
- [ ] 새 API에 대한 **계약 테스트** 추가

### 클라이언트 (`/app`)

- [ ] `PhotoPreset` 7종 → **3종** 재정의: `id_sm(30×40, 8매)`, `id_md(35×45, 8매)`, `id_lg(50×70, 3매)`
- [ ] 갤러리에서 바로 편집 진입 전 **카메라 경로처럼 리사이즈/EXIF bake 통일** (비대칭 해결)
- [ ] `PhotoIDApiClient` 응답 파싱을 **PNG 바이너리 수신**으로 수정
- [ ] 편집 완료 후 **시트 배치 함수** 구현 (`image.compositeImage` n번)
- [ ] 재단선 옵션 (설정 토글)
- [ ] 갤러리 저장 (`gallery_saver` 또는 `photo_manager.saveImage`)
- [ ] PDF 생성 (`pdf_layout_service` 실제 동작)

### 문서

- [ ] `docs/API.md` 재작성 (retouch-portrait)
- [ ] `PRD.md` 7종 → 3종, 파이프라인 4-layer로 업데이트
- [x] `PRINT_LAYOUT.md` 작성 완료
- [x] `NANO_BANANA_REPORT.md` (본 문서)

---

## 12. 의사결정 로그

| 날짜 | 결정 | 이유 |
|------|-----|------|
| 2026-04-17 | **관공서 제출 스코프 제외** | Nano Banana 드리프트 + 한국 외교부 AI 편집 금지 |
| 2026-04-17 | 컨슈머 인화소 시트 생성기로 재정의 | snaps.com 벤치마크, 품질 바 완화 → Nano Banana 실용화 |
| 2026-04-17 | 규격 7종 → **3종 (snaps 모델)** | 사용자 피드백, 일본/한국 규격 중복 정리 |
| 2026-04-17 | 업스케일 v1에서 **선택 구현**, v2 Imagen 필수 | MVP 비용 절감, 피드백 후 추가 |
| 2026-04-17 | `remove-background` → `retouch-portrait` 리네임 | 의미 확장 (보정이 포함됨), API 계약 통일 기회 |

---

## 13. 참고 문서 & 링크

### 내부
- [`PRD.md`](./PRD.md) — 제품 요구사항
- [`PRINT_LAYOUT.md`](./PRINT_LAYOUT.md) — 픽셀·시트 배치 상세
- [`STATUS.md`](./STATUS.md) — iOS USB 배포 준비 상태
- [`docs/API.md`](./docs/API.md) — (현재 과거 스펙, 재작성 필요)

### 외부 (주요)
- [Gemini 2.5 Flash Image 공식](https://ai.google.dev/gemini-api/docs/image-generation)
- [Nano Banana 2 (3.1 Flash Image)](https://deepmind.google/models/gemini-image/flash/)
- [Nano Banana Pro (3 Pro Image)](https://deepmind.google/models/gemini-image/pro/)
- [Vertex AI Imagen Upscale](https://cloud.google.com/vertex-ai/generative-ai/docs/image/upscale-image)
- [Firebase AI Logic](https://firebase.google.com/docs/ai-logic)
- [Vertex Imagen 3 capability-001 (deprecated)](https://cloud.google.com/vertex-ai/generative-ai/docs/image/replace-image-background)
- [Snaps 증명사진 (벤치마크)](https://snaps.com/store/print/intro/id-photo)
- [ICAO ISO/IEC 39794 2026](https://visapics.org/news/passport-photo-requirements-update-november-2025-us-uk-and-icao-implement-stricter-biometric-standar-20251126)

---

## 14. 한 줄 결론

> **PhotoID는 Nano Banana 앱이 아니다. 증명사진 파이프라인 앱이고, Nano Banana는 그중 보정 레이어 하나를 담당한다.**
