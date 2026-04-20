# ADR-001: 백엔드 스택 선정

## 상태
Accepted (2026-04-17)

> **2026-04-17 업데이트: 증명사진 파이프라인으로 스코프 전환.**
> 백엔드 스택(Fastify 5 + TS + `@google/genai`)과 인프라 선택은 유지된다. 달라진 점은 서버의 **역할 정의**뿐이다 — 이제 단순 "배경 제거 프록시"가 아니라 `docs/PIPELINE.md`의 **L2(생성형 AI 보정)** 레이어 전담이며, L1은 온디바이스, L3(업스케일)와 L4(시트 출력)는 별도 레이어가 담당한다. 엔드포인트는 하위호환을 위해 `/api/v1/remove-background`를 유지한다.

## 컨텍스트
PhotoID는 Flutter 클라이언트가 업로드한 이미지를 받아 Google Gemini 2.5 Flash Image(Nano Banana) API로 프록시한 뒤 결과 PNG를 반환하는 얇은 백엔드를 필요로 한다. 주요 요구사항:

- Gemini API 키 보호 (클라이언트 노출 금지)
- 이미지(최대 10MB) 스트리밍 처리 — 메모리 효율
- Rate Limit, 디바이스 쿼터 관리
- 낮은 콜드스타트, 예측 가능한 레이턴시 (P95 < 5s)
- CodeB Blue-Green 배포 환경 (Docker 기반)
- 팀 내 숙련도: Node/TypeScript 높음, Python 중간, Go 낮음

## 결정
**Node.js 20+ LTS + Fastify 5 + TypeScript 5 + `@google/genai` 공식 SDK**.

- 런타임: Node.js 20/22 LTS (네이티브 `fetch`, Undici 기반). Dockerfile은 Node 22 Alpine.
- 프레임워크: Fastify 5.8 (Express 대비 2~3배 처리량, 스키마 기반 검증 내장)
- 언어: TypeScript 5 (strict)
- AI SDK: `@google/genai` (Google 공식)
- 검증: `zod` + `fastify-type-provider-zod`
- 멀티파트: `@fastify/multipart` (스트리밍)
- Rate Limit: `@fastify/rate-limit` + Redis 스토어
- 로깅: pino (JSON 구조화)
- 컨테이너: Distroless Node 이미지 (< 150MB)

## 근거
1. **생태계**: Gemini SDK, Sharp(이미지 처리), Fastify 모두 Node 우선 지원.
2. **스트리밍**: Fastify multipart 스트림 → Sharp 파이프라인 → Gemini 요청을 메모리 과점유 없이 처리.
3. **팀 DX**: 기존 CodeB 인프라(TypeScript) 코드 재사용.
4. **배포 호환**: CodeB Blue-Green MCP는 Node Dockerfile 템플릿 제공.
5. **TypeScript 타입 안전**: API 계약을 Zod 스키마로 단일화, 클라이언트 Dart 타입 코드생성도 가능.

## 대안
| 대안 | 장점 | 단점 | 기각 사유 |
|------|------|------|----------|
| Python FastAPI | `google-genai` Python SDK 풍부, ML 생태계 | 비동기 파일 처리 설정 번거로움, Docker 이미지 큼 | 팀 숙련도 낮고 이미지 처리 라이브러리(Sharp 대비 Pillow)가 느림 |
| Go + Fiber | 최고 성능, 단일 바이너리 | Gemini Go SDK 성숙도 낮음, 팀 학습 비용 | 초기 개발 속도 우선 |
| Deno 2 | Node 호환 + 보안 기본, TS 네이티브 | 생태계 일부 패키지 호환성 이슈 | 프로덕션 레퍼런스 부족 |
| Cloudflare Workers | Edge, 콜드스타트 0 | CPU/메모리 제한(128MB), 대용량 이미지 부적합 | 10MB 이미지 처리 불가 |

## 결과
**긍정**
- 초기 MVP 구현 속도 최적 (M2: 1주 달성 가능)
- 공통 CodeB CI/CD(Blue-Green) 템플릿 활용
- Zod 스키마로 API 문서(OpenAPI) 자동 생성

**부정 / 트레이드오프**
- Node 싱글스레드 → CPU 바운드 이미지 처리는 `worker_threads` 또는 Sharp 내부 스레드풀에 의존
- Python 대비 ML 파이프라인 확장(온디바이스 대체 모델) 시 재작성 가능성

**수정 조건 (재평가 트리거)**
- P95 레이턴시 > 5s 지속
- 월 Gemini 호출 > 100만건 (비용 최적화 위해 자체 모델 검토)
- 팀에 Go/Python 시니어 합류

## 참고
- [Fastify Benchmarks](https://fastify.dev/benchmarks/)
- [Google Gemini Node SDK](https://github.com/googleapis/js-genai)
- [Sharp](https://sharp.pixelplumbing.com/)

## 재검토 필요
- 동시접속 1000+ 상황에서 Node 단일 프로세스 vs PM2 클러스터 vs 수평확장 선택
