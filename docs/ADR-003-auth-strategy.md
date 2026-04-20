# ADR-003: 로케일 분기 인증 전략

## 상태
Accepted (2026-04-17)

## 컨텍스트
PhotoID는 한국(ko)·일본(ja) 양 시장을 1차 타겟으로 한다. 시장별 지배적 소셜 로그인이 다르고, iOS App Store 심사 가이드라인 4.8은 "서드파티 소셜 로그인을 제공하는 앱은 동등한 수준의 Apple 로그인을 제공해야 함"을 요구한다.

- 한국: 카카오 로그인 시장 점유율 압도적, LINE 거의 미사용
- 일본: LINE 점유율 압도적, 카카오 인지도 낮음
- 양 시장 공통: Google 로그인 널리 사용
- iOS 심사: 카카오/LINE/Google만 제공 시 반려 위험

## 결정
**로케일 기반 조건부 UI 노출 + Apple 로그인 무조건 포함 + 이메일 기반 account linking**.

**UI 노출 규칙**
- `Platform.localeName`이 `ko*` → 버튼 순서: `[카카오] [Apple] [Google]`
- `Platform.localeName`이 `ja*` → 버튼 순서: `[LINE] [Apple] [Google]`
- 그 외(en, 기타) → `[Apple] [Google]`
- 카카오는 일본에서 숨김, LINE은 한국에서 숨김
- iOS에서는 Apple 로그인이 항상 노출됨 (가이드라인 4.8 대응)

**백엔드 account linking**
- 서버는 `(provider, provider_user_id)` 조합을 1차 키로, **이메일 해시**(SHA-256)를 2차 키로 관리
- 동일 이메일 해시로 기존 `user_id`가 있으면 신규 소셜 ID를 기존 계정에 링크
- `users` 1 : N `social_identities` 관계

```
users (user_id PK, email_hash, created_at, deleted_at)
  └── social_identities (id PK, user_id FK, provider, provider_user_id, linked_at)
```

**탈퇴 처리**
- 사용자 탈퇴 시 소셜 연결 전부 순회하여 각 SDK의 `unlink()` 호출 의무
  - 카카오: `UserApi.instance.unlink()`
  - LINE: `LineSDK.instance.logout()` + 서버측 revoke
  - Apple: `revokeToken` 필수 (2023년 이후 정책)
  - Google: `GoogleSignIn.disconnect()`
- 서버는 30일 후 `users.deleted_at` 파기 (GDPR/PIPA/APPI 준수)

**토큰 저장**
- 액세스·리프레시 토큰은 `flutter_secure_storage` (iOS Keychain / Android Keystore) 전용
- Drift DB에는 `user_id`, `provider`, 공개 프로필만 저장 — 토큰 저장 금지

## 근거
1. **시장 최적화**: 각 시장 지배 로그인을 최상단 노출하면 가입 전환율 상승
2. **심사 리스크 제거**: Apple 로그인 동등 노출로 4.8 반려 방지
3. **마이그레이션 유연성**: 이메일 기반 linking으로 사용자가 다른 디바이스/시장에서 다른 방식으로 로그인해도 동일 계정 유지
4. **규제 준수**: unlink + 30일 파기는 한국 PIPA, 일본 APPI, EU GDPR 공통 요구 충족

## 대안
| 대안 | 기각 사유 |
|------|---------|
| 단일 Firebase Auth | 카카오·LINE 직접 지원 없음, 커스텀 토큰 구현 복잡 |
| 로컬 계정(이메일/비밀번호) | 비밀번호 관리 부담, 전환율 저하 |
| 로케일 무관 모든 버튼 노출 | UI 혼잡, 시장별 인지도 불일치로 오히려 이탈 |
| Apple 로그인 생략 | iOS 4.8 반려 확정 |

## 결과
**긍정**
- 한·일 시장 맞춤 UX + 심사 안전
- 탈퇴 시 완전 unlink로 컴플라이언스 리스크 최소화

**부정 / 트레이드오프**
- 이메일 비공개(Apple `hide my email`, 카카오 비즈앱 미전환 시 email 미동의 가능)인 경우 account linking 불가 → 별도 계정 생성됨, 수동 병합 UI 필요
- 4개 SDK 유지보수 부담 (버전 업, 심사 정책 변경 추적)

**수정 조건**
- iOS 가이드라인 4.8 완화
- 미국/유럽 진출 시(Facebook, WeChat 등 추가)

## 참고
- [App Store Review Guidelines 4.8](https://developer.apple.com/app-store/review/guidelines/#sign-in-with-apple)
- [Kakao SDK iOS unlink](https://developers.kakao.com/docs/latest/ko/kakaologin/ios)
- [LINE Login v2.1 API](https://developers.line.biz/en/docs/line-login/)
- [Sign in with Apple token revoke](https://developer.apple.com/documentation/sign_in_with_apple/revoke_tokens)

## 재검토 필요
- Apple `hide my email` 릴레이 주소 처리(linking 불가) 시 UX 정책
- 카카오 비즈앱 전환 전후 email scope 동의율 측정
