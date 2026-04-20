# PhotoID API 스펙

> **버전**: v1 (초안)
> **최종 리뷰**: 2026-04-17 — 증명사진 파이프라인(4-Layer)으로 스코프 전환 반영.
> **베이스 URL**: `https://api.photoid.codeb.kr` (운영), `https://api-stg.photoid.codeb.kr` (스테이징)
> **프로토콜**: HTTPS only (TLS 1.2+)
> **형식**: JSON (UTF-8) / multipart / octet-stream
> **원칙**: 이 문서는 **실제 서버 코드(`server/src/routes/*.ts`)와 엄격하게 일치**해야 한다. 불일치가 발견되면 코드를 신뢰하고 이 문서를 갱신한다.

---

## 0. 2026-04-17 스코프 전환 노트

- 제품 방향이 "배경 제거"에서 **"증명사진 인쇄용 인물 보정(portrait retouch)"** 로 이동했다. 세부는 `NANO_BANANA_REPORT.md` 및 `docs/PIPELINE.md` 참조.
- 엔드포인트 이름은 하위호환을 위해 `POST /api/v1/remove-background`를 **유지**한다. (리네임 후보 `retouch-portrait`는 현 시점 미적용.)
- `bg_color` / `preset` / `retouch_level` 필드는 라우트에서 수신·검증되어 `buildRetouchPrompt`에 전달됨 (2026-04-17 배선 완료).

---

## 1. 공통 규약

### 1.1 인증 헤더

| 헤더 | 필수 | 설명 |
|------|------|------|
| `X-Device-Id` | Y (multipart) / N (JSON) | 클라이언트가 생성한 UUID v4. 설치 시 1회 생성 후 `flutter_secure_storage`에 보관. 디바이스별 쿼터 키. multipart 경로에서는 헤더가 필수, JSON 경로에서는 본문 `device_id`로 대체. |
| `X-Api-Key` | N | 예정. 현재 서버는 검증하지 않음. |
| `X-App-Version` | N | 예: `1.0.3+12`. 디버깅·A/B 분기용(서버에 의해 현재 미기록). |
| `Accept-Language` | N | `ko`, `ja`, `en`. (에러 메시지 로컬라이즈는 현재 서버에서 미구현.) |
| `Accept` | N | `image/png`를 명시하면 PNG 바이너리 응답, 그 외(기본 `application/json` 포함)는 JSON 응답. |

### 1.2 표준 응답 포맷 (JSON)

신규/갱신 엔드포인트는 아래 래핑 포맷을 사용한다. `POST /api/v1/remove-background`는 이 포맷을 따르며, 구버전 클라이언트 호환을 위해 `image`, `processing_time_ms` 최상위 alias를 일시적으로 함께 반환한다. `GET /api/v1/quota`, `GET /health`는 아직 레거시(평평한) 응답을 유지한다.

```json
{
  "success": true,
  "data": { ... },
  "error": null,
  "meta": { "request_id": "req_01H...", "processing_time_ms": 1843 }
}
```

실패 (2026-04-17 갱신): 실패 응답은 **`error` 최상위 래핑만** 반환한다(현재 `errorBody()` 구현). `success`, `data`, `meta`는 포함되지 않는다.

```json
{
  "error": { "code": "QUOTA_EXCEEDED", "message": "hourly quota of 20 reached; resets at 2026-04-17T01:00:00.000Z" }
}
```

### 1.3 에러 코드 (2026-04-17 실제 코드 기준)

아래 목록은 `server/src/types.ts#ErrorCode`와 각 라우트가 `errorBody()`로 반환하는 실제 값에서 유도되었다.

| code | HTTP | 발생 경로 |
|------|------|----------|
| `BAD_REQUEST` | 400 | 본문 파싱 실패(zod), base64 디코드 실패, multipart 파트 누락 |
| `MISSING_DEVICE_ID` | 400 | multipart 요청인데 `X-Device-Id` 헤더 누락 / `/api/v1/quota`에서 헤더 누락 |
| `PAYLOAD_TOO_LARGE` | 413 | 요청 본문이 `MAX_IMAGE_BYTES`(기본 10MB) 초과 |
| `UNSUPPORTED_MEDIA_TYPE` | 415 | PNG/JPEG/WebP magic byte 불일치 |
| `QUOTA_EXCEEDED` | 429 | Redis 시간당 쿼터 소진 (`Retry-After` 헤더 동반) |
| `RATE_LIMITED` | 429 | `@fastify/rate-limit` 기본 트리거(별도 경로) — *현재 쿼터 초과는 대부분 `QUOTA_EXCEEDED`로 반환됨* |
| `UPSTREAM_ERROR` | 502 | Gemini 호출 실패 (`GeminiUpstreamError`) |
| `NO_IMAGE_IN_RESPONSE` | 502 | Gemini 응답에 이미지 part가 없음 (`GeminiNoImageError`) |
| `UPSTREAM_TIMEOUT` | 504 | Gemini 호출이 `GEMINI_TIMEOUT_MS`(기본 30s)를 초과 |
| `INTERNAL_ERROR` | 500 | 예상치 못한 예외 |
| `NOT_IMPLEMENTED` | 501 | `/api/v1/face-detect` (v2 예정 스텁) |

> **2026-04-17 삭제된 코드**: 이전 문서의 `INVALID_IMAGE`, `FACE_NOT_FOUND`, `MULTIPLE_FACES`, `UNAUTHORIZED`는 **현재 서버가 반환하지 않는다.** 앱 측 `ApiErrorCode` enum은 향후 face-detect 도입을 염두에 두고 일부 문자열을 유지하지만, v1에서는 trigger되지 않는다.

### 1.4 Rate Limit 헤더

쿼터를 소비하거나 조회하는 응답에 포함(HTTP 헤더는 대소문자 구분 없음 — 서버는 소문자로 송신).

| 헤더 | 설명 |
|------|------|
| `X-RateLimit-Limit` | 시간당 허용 요청 수 (`FREE_HOURLY_QUOTA`) |
| `X-RateLimit-Remaining` | 현재 윈도우 잔여 요청 수 |
| `X-RateLimit-Reset` | 윈도우 리셋 시각 (ISO-8601 UTC) |

한도 초과 시 `429 QUOTA_EXCEEDED` + `Retry-After` 헤더(초 단위) 반환.

`POST /api/v1/remove-background` 성공/업스트림 오류 응답에는 추가로 다음 헤더를 포함한다.

| 헤더 | 설명 |
|------|------|
| `X-Request-Id` | Fastify가 생성한 요청 ID (`req.id`) |
| `X-Processing-Time-Ms` | 서버 총 처리 시간(ms) |
| `X-Photo-Operation` | 현재 처리 작업. 현재 고정값 `remove_background` |

---

## 2. 엔드포인트

### 2.1 `POST /api/v1/remove-background`

배경 제거 + 경량 인물 보정 결과를 반환한다. 입력은 **multipart** 또는 **JSON(base64)** 둘 다 지원한다. `Accept: image/png`를 보내면 PNG 바이너리를, 그렇지 않으면 JSON(base64)을 반환한다.

**제한사항**
- 최대 입력: 10MB (`MAX_IMAGE_BYTES`)
- 허용 MIME: `image/png`, `image/jpeg`, `image/webp` — 서버가 **magic byte로 직접 sniff**하며, 클라이언트가 선언한 `Content-Type`은 신뢰하지 않는다. HEIC는 거부된다(`UNSUPPORTED_MEDIA_TYPE`).
- 권장 입력: 1024px 긴 변, JPEG q85 (≈200KB) — 클라이언트 측 사전 리사이즈 (ADR-004 §4)
- EXIF orientation은 클라이언트에서 `bakeOrientation()` 적용 후 업로드

#### 2.1.1 multipart 요청 (권장)

```http
POST /api/v1/remove-background HTTP/1.1
Host: api.photoid.codeb.kr
X-Device-Id: 7f4a9c2e-1b3d-4e5f-8a6b-9c0d1e2f3a4b
Content-Type: multipart/form-data; boundary=----boundary
Accept: image/png

------boundary
Content-Disposition: form-data; name="image"; filename="photo.jpg"
Content-Type: image/jpeg

<binary>
------boundary--
```

| 필드 | 타입 | 필수 | 설명 |
|------|------|------|------|
| `image` | file | Y | PNG/JPEG/WebP. 서버는 magic byte로 MIME 검증. |
| `bg_color` | string | N | `#RRGGBB` hex. 유효한 값만 프롬프트에 반영(그 외 무시). 미지정 시 투명 배경. |
| `preset` | string | N | 화이트리스트: `kr_passport`, `kr_id`, `kr_halfname`, `kr_businesscard`, `jp_passport`, `jp_visa`, `jp_mynumber`, `jp_resume`, `jp_businesscard`. 프롬프트 framing 힌트로 사용. |
| `retouch_level` | `"light"` \| `"medium"` | N | 피부 스무딩 강도. 기본 `light`(보수적). |

> **2026-04-17 업데이트**: `bg_color` / `preset` / `retouch_level`은 라우트(`removeBackground.ts:33-35`)에서 zod로 검증되고 `services/gemini.ts#buildRetouchPrompt(options)`에 전달되어 **실제 프롬프트에 반영된다.** 잘못된 hex / 알 수 없는 preset은 조용히 드롭(프롬프트 오염 방지).

#### 2.1.2 JSON 요청 (대안)

```http
POST /api/v1/remove-background HTTP/1.1
Content-Type: application/json
Accept: application/json

{
  "device_id": "7f4a9c2e-1b3d-4e5f-8a6b-9c0d1e2f3a4b",
  "image": "iVBORw0KGgoAAAANSUhEUgAA..."
}
```

JSON 본문 스키마(`JsonBodySchema`, zod):

| 필드 | 타입 | 필수 | 설명 |
|------|------|------|------|
| `device_id` | string (1–128자) | Y | 쿼터 키 |
| `image` | string (base64) | Y | `data:image/*;base64,` 프리픽스는 허용(자동 제거) |
| `format` | `"png" \| "jpeg"` | N | 현재 응답 포맷에 영향 없음(응답은 `Accept` 헤더로 분기) |

#### 2.1.3 응답

**A. PNG 바이너리** (`Accept` 헤더가 `image/png`를 포함)

```http
HTTP/1.1 200 OK
Content-Type: image/png
X-Request-Id: req_01H...
X-Processing-Time-Ms: 1843
X-Photo-Operation: remove_background
X-RateLimit-Limit: 20
X-RateLimit-Remaining: 19
X-RateLimit-Reset: 2026-04-17T01:00:00.000Z

<PNG binary>
```

**B. JSON(base64)** (`Accept: application/json` 또는 미지정)

```json
{
  "success": true,
  "data": {
    "operation": "remove_background",
    "image_base64": "iVBORw0KGgo...",
    "mime_type": "image/png"
  },
  "error": null,
  "meta": { "request_id": "req_01H...", "processing_time_ms": 1843 },
  "image": "iVBORw0KGgo...",
  "processing_time_ms": 1843
}
```

- `image`, `processing_time_ms`는 구버전 클라이언트 호환용 최상위 alias이며 추후 제거될 수 있다.
- 오류 응답은 `{ "error": { "code", "message" } }` 포맷만 반환한다(§1.2).

#### 2.1.4 curl 예시 (현재 구현 기준)

```bash
# multipart + PNG 응답
curl -X POST https://api.photoid.codeb.kr/api/v1/remove-background \
  -H "X-Device-Id: 7f4a9c2e-1b3d-4e5f-8a6b-9c0d1e2f3a4b" \
  -H "Accept: image/png" \
  -F "image=@photo.jpg" \
  --output result.png

# multipart + JSON 응답
curl -X POST https://api.photoid.codeb.kr/api/v1/remove-background \
  -H "X-Device-Id: 7f4a9c2e-1b3d-4e5f-8a6b-9c0d1e2f3a4b" \
  -H "Accept: application/json" \
  -F "image=@photo.jpg" \
  | jq .

# JSON base64
curl -X POST https://api.photoid.codeb.kr/api/v1/remove-background \
  -H "Content-Type: application/json" \
  -d '{"device_id":"7f4a9c2e-1b3d-4e5f-8a6b-9c0d1e2f3a4b", "image":"<BASE64>"}'
```

---

### 2.2 `POST /api/v1/face-detect` *(v2 예정 — 현재 501)*

얼굴 위치·각도·규격 적합성 판정용으로 예약된 경로. v1에서는 **항상 `501 NOT_IMPLEMENTED`** 를 반환한다.

```http
HTTP/1.1 501 Not Implemented
Content-Type: application/json

{ "error": { "code": "NOT_IMPLEMENTED", "message": "face-detect is planned for v2; client-side google_mlkit_face_detection is canonical for v1" } }
```

v1의 얼굴 검증은 클라이언트 `google_mlkit_face_detection`이 담당한다(파이프라인 L1 — `docs/PIPELINE.md` 참조). v2 스펙(초안)은 아래와 같으며 시그니처는 고정되지 않았다.

```json
{
  "image_base64": "...",
  "preset": "kr_passport"
}
```

```json
{
  "success": true,
  "data": {
    "face_count": 1,
    "face_box": { "x": 210, "y": 180, "w": 420, "h": 560 },
    "euler": { "x": 2.1, "y": -1.3, "z": 0.8 },
    "eye_line_ratio": 0.34,
    "head_height_ratio": 0.74,
    "valid": true,
    "violations": []
  }
}
```

---

### 2.3 `GET /api/v1/quota`

현재 디바이스의 시간당 잔여 쿼터 조회. Redis 기반이며 **값을 증가시키지 않는다**(실제 증가는 `POST /api/v1/remove-background`에서 원자적으로 수행).

```bash
curl https://api.photoid.codeb.kr/api/v1/quota \
  -H "X-Device-Id: 7f4a9c2e-1b3d-4e5f-8a6b-9c0d1e2f3a4b"
```

**Response** (레거시 평평한 포맷 유지 — §1.2 래핑 비적용)

```json
{
  "device_id": "7f4a9c2e-1b3d-4e5f-8a6b-9c0d1e2f3a4b",
  "limit": 20,
  "remaining": 19,
  "resets_at": "2026-04-17T01:00:00.000Z"
}
```

`X-Device-Id` 헤더 누락 시 `400 MISSING_DEVICE_ID`.

> Redis 장애 시: `QUOTA_FAIL_MODE` 환경변수에 따라 fail-open(기본) 또는 fail-closed로 동작(`services/quota.ts`).

---

### 2.4 `GET /health`

Liveness 프로브. 인증 불필요. **Gemini/Redis 상태는 검사하지 않는다**(업스트림 플랩을 피하기 위해 의도적으로 제외 — `registerHealthRoute` 주석 참조).

```json
{
  "status": "ok",
  "service": "photoid-api",
  "version": "0.1.0",
  "env": "production",
  "model": "gemini-2.5-flash-image",
  "uptime_s": 123456
}
```

> 2026-04-17 수정: 이전 문서의 `dependencies.{gemini,redis}` 필드는 **실제 응답에 없다.** 의존성 체크가 필요하면 별도의 `/ready` 엔드포인트 도입이 필요(미구현).

---

## 3. 보안 & 개인정보

- 서버는 업로드된 이미지를 **영구 저장하지 않음** (메모리 처리 후 즉시 폐기, ADR-004 §1 참조)
- 로그에는 `request_id`, `device_id`(향후 해시 전환 예정 — NANO_BANANA_REPORT §11), 처리시간, 에러코드만 기록
- TLS 1.2+, HSTS 활성화
- CORS: 모바일 앱 전용 — 웹 오리진 허용 없음 (v2에서 화이트리스트)

## 4. 버저닝

- URL 경로 버저닝 (`/api/v1`, `/api/v2`)
- 하위호환 파괴 변경 시 최소 90일 중복 운영
- Deprecation 헤더: `Sunset: Wed, 01 Jan 2027 00:00:00 GMT`

## 5. 참고

- [RFC 6585 (429 상태코드)](https://datatracker.ietf.org/doc/html/rfc6585)
- [IETF Rate Limit Headers Draft](https://datatracker.ietf.org/doc/draft-ietf-httpapi-ratelimit-headers/)
- [OpenAPI Specification 3.1.0](https://spec.openapis.org/oas/v3.1.0) — 차기 `docs/openapi.yaml` 생성 시 근거
- [Google Gemini 2.5 Flash Image](https://ai.google.dev/gemini-api/docs/image-generation)

## 6. 재검토 필요 (문서 품질)

- ~~`bg_color` / `preset` / `retouch_level`의 실제 라우트 배선~~ (2026-04-17 완료)
- 유료 구독 티어의 정확한 Rate Limit 수치(현재 200/h 가안).
- HEIC 입력 시 클라이언트 사전 변환 정책을 PRD에 명시 및 이 문서에서 링크.
- OpenAPI 3.1 스펙(`docs/openapi.yaml`) 자동 생성 도입 — zod 스키마 → JSON Schema 파이프라인.
