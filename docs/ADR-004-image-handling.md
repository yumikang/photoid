# ADR-004: 이미지 처리 원칙

## 상태
Accepted (2026-04-17)

> **2026-04-17 업데이트: 증명사진 파이프라인으로 스코프 전환.**
> 본 ADR의 모든 원칙(서버 이미지 영구저장 금지, DB BLOB 금지, EXIF bake, 1024px 리사이즈, 썸네일 분리)은 그대로 유효하다. 파이프라인이 4-Layer로 확장되면서(`docs/PIPELINE.md`) L4(시트 출력)에서 300 DPI 픽셀 계산이 추가되었으며, 서버 경유 업스케일(L3)이 도입될 경우에도 **중간 산출물 영구저장 금지 원칙은 유지**한다(메모리 처리 후 즉시 폐기).

## 컨텍스트
PhotoID는 얼굴이 포함된 민감 이미지(여권·증명사진)를 처리하고, 모바일/서버 양쪽에서 성능 및 프라이버시 제약이 있다.

- **개인정보**: 얼굴 사진은 한국 PIPA "민감정보", 일본 APPI "개인식별부호"에 해당
- **모바일 성능**: 20MP 원본을 UI isolate에서 다루면 OOM, SQLite BLOB 저장 시 DB 팽창 및 백업 실패
- **AI 품질**: Gemini API는 과도한 해상도 업로드가 레이턴시만 증가시키고 품질 이득 없음
- **카메라 버그**: EXIF orientation을 자동 적용하지 않는 플랫폼 다수, 전면 카메라 mirror 이슈

## 결정

### 1) 서버: 이미지 영구 저장 금지
- 요청 수신 → 메모리 스트림 → Gemini 호출 → 응답 전송 → 즉시 폐기 (명시적 `null` 할당, `tmpfile` 생성 금지)
- 디스크 쓰기 금지(필요 시 `tmpfs`만 허용, 컨테이너 종료 시 소멸)
- 로그는 `request_id`, 디바이스 ID 해시, 처리시간, 에러코드만 — 이미지 바이트/메타 기록 금지
- 스토리지(S3/GCS) 연결 금지

### 2) 클라이언트 DB: BLOB 저장 금지
- Drift 테이블에는 **파일 경로(상대)** 와 메타데이터만 저장
- 실제 이미지 파일은 `getApplicationDocumentsDirectory()/photos/{uuid}.jpg`에 저장
- 이유: SQLite BLOB > 수십 MB 시 VACUUM 필요, iCloud/ADB 백업 실패, 마이그레이션 리스크

### 3) EXIF orientation bake 필수
- 카메라/갤러리에서 받은 이미지는 **업로드·저장·편집 전** 반드시 `image.bakeOrientation()` 또는 `flutter_exif_rotation`으로 정방향 픽셀로 변환
- EXIF Orientation 태그는 제거 (Gemini 및 일부 뷰어가 무시)
- 전면 카메라 mirror 저장 기기(삼성·샤오미 일부)는 후처리 `flip(horizontal)`

### 4) 업로드 전 리사이즈
- 긴 변 **1024px**로 리샘플, **JPEG q85** 인코딩 (평균 200KB)
- ICAO 여권 최소 413×531 이상 보장
- 고해상도 원본은 로컬에 별도 보관(편집 재적용·PDF 인쇄용)

### 5) 로컬 썸네일
- 리스트 뷰용 256px 썸네일을 별도 생성(`{uuid}_thumb.jpg`)
- 원본/결과 파일 경로와 나란히 DB에 저장

## 근거
1. **법적 리스크 최소화**: 서버가 이미지 저장하지 않으면 PIPA/APPI/GDPR 유출 사고 자체가 불가 → 컴플라이언스 및 보험 비용 절감
2. **DB 건강**: BLOB 저장 시 100MB+ DB 흔함, 암호화 DB에서는 VACUUM 비용이 배가
3. **AI 품질/비용 균형**: Gemini 품질은 1024px 이상에서 포화, 그 이상은 비용/레이턴시만 증가
4. **크로스플랫폼 일관성**: EXIF bake를 강제하지 않으면 iOS/Android/서버 간 orientation 불일치로 UI 회전 이슈 만연

## 대안
| 대안 | 기각 사유 |
|------|---------|
| 서버 S3 임시 업로드 | presigned URL 만료 관리 복잡, 저장=유출 리스크 |
| DB BLOB 저장 | 백업·마이그레이션·성능 모두 악화 |
| 원본 그대로 업로드 | 10MB+ 전송, 모바일 데이터 소비, AI 비용 증가 |
| EXIF 태그 유지 | 플랫폼별 렌더링 차이 발생 |

## 결과
**긍정**
- 서버 유출 리스크 제거, 개인정보 처리방침 단순화
- 클라이언트 DB 용량 수 MB 수준 유지
- 네트워크 사용량 최소화

**부정 / 트레이드오프**
- 서버 측 실패 디버깅 시 이미지 재현 불가 → 클라이언트 로그·재시도 매커니즘에 의존
- EXIF bake가 디코드/인코드 1회 추가 → 저사양 기기에서 200~500ms 부하

**구현 강제 수단**
- 코드리뷰 체크리스트에 "서버 디스크 I/O 금지", "Drift BLOB 컬럼 금지" 명시
- CI에서 Drift 스키마 grep(`blob\(\)`) 금지 규칙
- 서버 Dockerfile에 `readOnlyRootFilesystem: true` 및 `tmpfs` 만 허용

## 참고
- [한국 개인정보보호법(PIPA) 민감정보](https://www.law.go.kr/LSW/lsInfoP.do?lsiSeq=236239)
- [일본 APPI 개인식별부호](https://www.ppc.go.jp/en/legal/)
- [SQLite BLOB 권장사항](https://www.sqlite.org/intern-v-extern-blob.html) (≤ 100KB만 권장)
- [EXIF Orientation 해설](https://jdhao.github.io/2019/07/31/image_rotation_exif_info/)

## 재검토 필요
- 결제 후 결과물 클라우드 동기화 기능 추가 시 E2E 암호화 설계 필요
- 서버 사이드 디버깅을 위한 "동의 기반 1회성 샘플 수집" 옵션(옵트인) 도입 여부
