# PhotoID Pipeline

> 최종 리뷰: 2026-04-17 — `NANO_BANANA_REPORT.md §2 (4-Layer 스택)`와 동기화.

## Goal

PhotoID는 **배경 제거 도구가 아니라** 증명사진 인화 시트 생성기다. 단일 모델 호출이 아니라 **4개 레이어의 조합**으로 결과물이 만들어지며, 각 레이어는 의도적으로 서로 다른 기술이 맡는다.

제품 흐름:

1. 촬영 또는 갤러리 임포트
2. 얼굴/정면성 검증
3. AI 인물 보정 (단색 배경 또는 투명)
4. 인화 시트 구성 (반명함/주민여권/명함)
5. 4×6 / 5×7 컷 시트 내보내기 (JPG + PDF)

---

## 4-Layer 아키텍처

```
┌──────────────────────────────────────────────────────────┐
│ L1. 온디바이스 비전 (Flutter + camera + ML Kit)           │ ← 결정적
│     카메라, 얼굴 박스, Euler 각도, 눈높이/흐림 검사         │
├──────────────────────────────────────────────────────────┤
│ L2. 생성형 AI 보정 (Gemini 2.5 Flash Image "Nano Banana") │ ← 생성
│     피부톤 정리 / 배경 단색 교체 / 머리 경계 정돈 / 조명    │
├──────────────────────────────────────────────────────────┤
│ L3. 업스케일 (Vertex AI Imagen 4 upscale-preview)         │ ← 생성
│     1024px → 2048px (v1에서는 미연결, 아래 §Known Gaps)    │
├──────────────────────────────────────────────────────────┤
│ L4. 결정적 시트 출력 (Dart `image` + `pdf`)               │ ← 결정적
│     mm/DPI 크롭, 8매/3매 배치, 재단선, EXIF 주입           │
└──────────────────────────────────────────────────────────┘
```

**원칙**: 결정적 작업(크롭·배치·픽셀 계산)은 코드가 담당하고, 생성 작업(보정·업스케일)만 AI가 담당한다. 거꾸로 뒤집으면 시트 재단선이 흔들리거나 얼굴이 드리프트한다.

### Layer별 책임 매트릭스

| 레이어 | 위치 | 주요 책임 | 현재 상태 |
|-------|------|----------|-----------|
| **L1 Vision** | 온디바이스 (Flutter) | 카메라 캡처, 얼굴 박스, Euler 각도, 눈높이 비율, 흐림/노출 체크 | 구현됨 (`features/camera`) |
| **L2 Retouch** | 서버 (Fastify) | Gemini 프록시, 프롬프트 가드레일(IDENTITY LOCK), 투명 PNG 또는 단색 배경 | 구현됨 (`server/src/services/gemini.ts`), **`bg_color`/`preset`/`retouch_level` 배선 미완** — 아래 §Known Gaps |
| **L3 Upscale** | 서버 | Imagen 4 2x 업스케일 (명함 50×70mm 프리셋용) | **미연결** — v1은 1024px 출력, L4에서 필요 시 bilinear 확대 |
| **L4 Sheet** | 온디바이스 (Flutter) | mm/DPI 기반 정확한 크롭, 8매/3매 레이아웃, 재단선 드로잉, JPG/PNG/PDF 출력 | 부분 구현 (`features/result` + `pdf_layout_service`) |

L3를 **의도적으로 비워 두었다**. MVP에서는 Gemini 출력 1024px이 반명함(354×472 @300dpi) 및 주민여권(413×531 @300dpi)에는 충분하며, 명함(591×827 @300dpi)만 약간 부족하다. 업스케일 도입은 실사용 피드백 후 결정한다(`NANO_BANANA_REPORT.md §7`).

---

## End-to-end Flow

```
[사용자 단말]                                         [PhotoID API 서버]
───────────────                                       ─────────────────

/spec-select (프리셋 3종: id_sm / id_md / id_lg)
    │
    ▼
/camera 또는 /gallery
    │
    ▼
L1 ─ google_mlkit_face_detection
    │   - 얼굴 1개?
    │   - Euler |x|,|y|,|z| < threshold?
    │   - 눈높이 비율 허용 범위?
    │   실패 → UI 가이드, 재촬영
    ▼
EditorController.preparePortraitForPrint()
    │   - image.bakeOrientation() (EXIF 소거)
    │   - 1024px 긴 변 리샘플, JPEG q85
    │   - X-Device-Id 헤더 부착
    │
    ├───── POST /api/v1/remove-background ──────▶ L2 ─ buildRetouchPrompt()
    │      multipart: image [+ bg_color, preset]         │  + IDENTITY LOCK
    │      Accept: image/png                             │  Gemini 2.5 Flash Image
    │                                                    │  (timeout 30s, race)
    │                                                    ▼
    │◀───── image/png (투명 또는 단색 배경) ──────  응답 헤더:
    │                                              X-Request-Id
    │                                              X-Processing-Time-Ms
    │                                              X-Photo-Operation=remove_background
    │                                              X-RateLimit-*
    │
    ▼
(선택) L3 업스케일 — v1 미연결
    │
    ▼
L4 ─ 배경 합성 + 시트 배치
    │   - 단색 배경 컴포지트 (앱 측)
    │   - x/y/scale 미세조정 UI
    │   - 프리셋별 8매 또는 3매 레이아웃
    │   - 재단선 (crop marks) 드로잉
    │   - PDF/JPG 출력 (300 DPI 기준)
    ▼
/result (갤러리 저장 · 공유 · PDF)
```

### 전송 포맷 정리

| 구간 | 포맷 | 근거 |
|-----|------|------|
| 앱 → 서버 업로드 | JPEG q85, 1024px 긴 변 | ADR-004 §4 — 품질/레이턴시 최적점 |
| 서버 ↔ Gemini | base64 `inlineData` | `@google/genai` v1.x SDK 시그니처 |
| 서버 → 앱 응답 | `image/png` 바이너리 (`Accept: image/png`) 또는 JSON base64 | `docs/API.md §2.1.3` |
| 앱 → 디스크 (편집 중간물) | PNG | 투명 배경 유지 |
| 앱 → 디스크 (최종 시트) | JPEG (300 DPI) + PDF | 인화소 업로드 호환 |

---

## Print Sheet Logic (L4 세부)

시트 레이아웃은 결정적이며 AI가 관여하지 않는다. 레이아웃 상수는 `PRINT_LAYOUT.md`에 고정되어 있다.

| 프리셋 키 | 컷 규격 | 용지 | 배치 | 장수 |
|----------|---------|------|------|------|
| `id_sm` | 30×40mm (반명함) | 4×6 landscape | 4×2 | 8 |
| `id_md` | 35×45mm (주민/여권) | 4×6 landscape | 4×2 | 8 |
| `id_lg` | 50×70mm (명함) | 5×7 landscape | 3×1 | 3 |

재단선(crop marks)은 코드가 그린다 — AI 출력이 조금 변해도 재단선은 안정적이다.

---

## AI 경계선 (Key Design Rule)

AI(L2, 향후 L3)가 **허용되는 작업**:
- 단색 배경 교체 또는 투명 PNG
- 경미한 피부 보정 (잡티·여드름)
- 머리 경계·윤곽 정돈
- 조명 평탄화 (부드러운 그림자 감쇠)

AI가 **금지되는 작업** (프롬프트와 코드 양쪽으로 차단):
- 얼굴 각도/정면성 판정 → L1 담당
- mm/DPI 크롭 및 시트 배치 → L4 담당 (AI는 픽셀 정확성 보장 안 됨)
- 업스케일 → L3 담당 (Gemini 출력은 1024px 고정)
- 과도한 미용(이목구비 변형, 피부 플라스틱화, 메이크업, 치아 미백)

프롬프트의 `IDENTITY LOCK` 블록은 `server/src/services/gemini.ts#buildRetouchPrompt()` 참고.

---

## Known Gaps (2026-04-17)

- **L2 옵션 배선 미완**: 앱은 `bg_color`, `preset`를 multipart에 싣지만 라우트(`removeBackground.ts`)가 이를 수신/전달하지 않아 Gemini가 항상 "transparent PNG" 기본값으로 동작한다. `buildRetouchPrompt()`는 이미 옵션을 지원하므로 라우트 수정만 필요하다.
- **L3 업스케일 미연결**: Imagen 4 호출이 통합되지 않음. 명함 프리셋에서 픽셀 부족이 체감되면 L3을 도입하거나 클라이언트 bilinear로 임시 대응.
- **엔드포인트 네이밍**: 제품 의미는 "portrait retouch"지만 URL은 `/api/v1/remove-background`를 유지 중(하위호환). 리네임 시 90일 dual-run 규칙(`docs/API.md §4`) 적용.
- **갤러리 저장**: 현재 앱 documents 디렉터리 한정. `gallery_saver` / `photo_manager.saveImage` 도입 예정.
- **50×70mm 프리셋 노출**: preset picker UI에 완전히 드러나지 않음(PRD 백로그).
- **얼굴 검증 서버 측 fallback(`/api/v1/face-detect`)**: 현재 501 NOT_IMPLEMENTED. v1은 L1 온디바이스 ML Kit 단독 신뢰.

---

## 참고

- `NANO_BANANA_REPORT.md` — 4-Layer 결정 근거 및 비용 분석
- `PRINT_LAYOUT.md` — mm/DPI/픽셀 상수 SSOT
- `PRD.md` — 제품 요구사항 전반
- `docs/API.md` — L2 엔드포인트 계약
- `docs/ADR-004-image-handling.md` — 리사이즈/EXIF/저장 금지 원칙
