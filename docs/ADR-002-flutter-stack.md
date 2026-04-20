# ADR-002: Flutter 클라이언트 스택 선정

## 상태
Accepted (2026-04-17)

## 컨텍스트
PhotoID는 iOS 14+/Android 8.0+ 동시 지원, 한국·일본 양 시장 배포를 전제한다. 주요 기술 결정 포인트:

- 상태관리: 중규모 앱, 비동기 이미지 파이프라인, 라우팅 가드와 결합
- 로컬 DB: 편집 이력, 결제 캐시, 계정 링크 저장
- 카메라/갤러리/EXIF/ML Kit 통합
- 소셜 로그인(카카오·LINE·Apple·Google) 로케일 분기

## 결정
**Flutter 3.38+ (Dart 3.9+)** 기반 다음 조합:

| 영역 | 선택 | 비고 |
|------|------|------|
| 상태관리 | `flutter_riverpod ^2.x` | Provider 계층 + 비동기 파이프라인 관리 |
| 라우팅 | `go_router ^14.x` | 선언적, Riverpod 가드 통합 |
| HTTP | `dio ^5.x` | 인터셉터, 멀티파트 |
| 카메라 | `camera ^0.11.x` (+ `camera_android_camerax`) | CameraX 1.5.2 안정성 |
| 갤러리 | `wechat_assets_picker ^9.x` | iOS14+ Limited Access, HEIC→JPEG |
| 얼굴 감지 | `google_mlkit_face_detection` | Euler 각도 |
| EXIF | `flutter_exif_rotation` + `image.bakeOrientation()` | 업로드 전 필수 |
| 로컬 DB | `drift ^2.32` + `encrypted_drift` | 타입세이프, 암호화 |
| 보안 저장소 | `flutter_secure_storage` | Keychain/Keystore |
| 인증 | `kakao_flutter_sdk_user`, `flutter_line_sdk`, `sign_in_with_apple`, `google_sign_in` | 로케일 분기 노출 |
| PDF | `pdf` + `printing` | 4×6 레이아웃 |
| 결제 | `in_app_purchase` | IAP/Play Billing |

## 근거
1. **Riverpod 선택**: 컴파일 타임 안전 + Provider 간 의존성 추적이 Bloc 대비 보일러플레이트가 적다. Flutter 3.x `ProviderScope` 공식 권장.
2. **go_router**: Navigator 2.0 복잡도를 추상화, 딥링크(카카오 OAuth callback)·탭 셸 지원.
3. **Drift 선택**: 타입세이프 쿼리, 마이그레이션, StreamProvider 연동, SQLite3MultipleCiphers로 암호화 지원.
4. **camera + CameraX**: iOS ResolutionPreset stretch 버그 회피 + Android CameraX 1.5.2 안정성 (PRD 5.3).
5. **wechat_assets_picker**: `image_picker` 대비 다중선택, Limited Access UX, HEIC 자동변환 — 증명사진 한 번에 여러 시도 허용.

## 대안
| 영역 | 대안 | 기각 사유 |
|------|------|---------|
| 상태관리 | Bloc | 이벤트/상태 클래스 다수 생성 → 소규모 앱에 오버헤드. Riverpod 학습 곡선 유사하나 코드량 적음 |
| 상태관리 | Provider(구) | 비동기 합성 취약, 공식 `riverpod`이 후속 표준 |
| DB | `sqflite` | 수동 SQL, 타입 안정성 부족 |
| DB | `isar` | 2026년 유지보수 지연 이슈, 암호화 옵션 부실 |
| DB | `objectbox` | 라이선스(상업 유료) |
| 라우팅 | `auto_route` | 코드생성 부담, go_router가 공식 1순위 |
| 갤러리 | `image_picker` | 단일선택, Limited Access UX 부족 |

## 결과
**긍정**
- Riverpod + go_router + Drift 조합은 2025~2026년 Flutter 커뮤니티 표준 스택
- 모든 패키지 공식/유지보수 활발, 스토어 심사 리스크 낮음

**부정 / 트레이드오프**
- Riverpod `@riverpod` 코드생성(`build_runner`) 의존 → 빌드 시간 증가
- Drift 마이그레이션 스키마 변경 시 수동 검증 필요

**수정 조건**
- Flutter 4.x 출시로 상태관리 공식 권장 변경 시
- Drift 유지보수 중단 또는 동등 성능 대체재 등장 시

## 참고
- [Riverpod](https://riverpod.dev)
- [Drift](https://drift.simonbinder.eu)
- [go_router](https://pub.dev/packages/go_router)
- [camera plugin](https://pub.dev/packages/camera)

## 재검토 필요
- Drift vs Isar 5(향후 안정화 시) 벤치마크
- Flutter 3.38 vs stable channel 버전 고정 정책
