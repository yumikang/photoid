# PhotoID (Flutter)

여권/증명사진 편집앱. PRD: `../PRD.md`

## Requirements

- Flutter 3.29+ (현재 로컬/CI: 3.41.x stable)
- Dart 3.7+
- iOS 14+ / Android 8.0+ (API 26+)

## Environment variables

런타임 키(카카오/LINE/API base 등)는 컴파일 타임 `String.fromEnvironment` 로
주입한다. 가장 권장되는 방법은 **JSON 파일**을 통한 주입이다.

1. 템플릿 복사 후 실제 키로 편집:
   ```bash
   cp env.json.example env.json
   # env.json 편집 — KAKAO_NATIVE_APP_KEY, LINE_CHANNEL_ID 등 실제 키 입력
   ```
   `env.json` 은 `.gitignore` 에 포함되어 있어 커밋되지 않는다.

2. 실행 / 빌드 시 파일을 주입:
   ```bash
   flutter run          --dart-define-from-file=env.json
   flutter build apk    --dart-define-from-file=env.json
   flutter build ios    --dart-define-from-file=env.json
   flutter test         --dart-define-from-file=env.json
   ```

개별 키만 주입하고 싶다면:
```bash
flutter run \
  --dart-define=KAKAO_NATIVE_APP_KEY=xxx \
  --dart-define=LINE_CHANNEL_ID=yyy \
  --dart-define=PHOTOID_API_BASE=https://api.photoid.codeb.kr
```

## Run

```bash
cd app
flutter pub get
flutter gen-l10n                              # .arb -> Dart 생성
dart run build_runner build --delete-conflicting-outputs  # drift 등 코드 생성
flutter run --dart-define-from-file=env.json
```

## Structure

```
lib/
├── main.dart                        # 앱 진입점, ProviderScope
└── src/
    ├── app/
    │   ├── router.dart              # go_router 라우트
    │   ├── theme.dart               # Material 3 테마
    │   └── l10n/                    # ko/ja/en ARB
    └── features/
        ├── auth/                    # 카카오/LINE/Apple/Google 로그인
        ├── camera/                  # 촬영 + ML Kit 가이드
        ├── editor/                  # 배경 제거 결과 편집
        ├── home/                    # 진입
        ├── result/                  # 저장/PDF/공유
        └── spec_select/             # 규격 선택
```

## Notes

- `kakao_flutter_sdk_user 2.0.0` 은 Flutter 3.22+ / Dart 3.4+ 요구 (현재 3.41/3.11 사용).
- `intl` 은 `flutter_localizations` 에 의해 `^0.20.x` 로 pin 된다.
- `sqlite3_flutter_libs 0.5.42` 유지 (0.6.0+eol 은 사용 금지).

## Navigation flow (Wave 4 기준, 2026-04-17 업데이트)

```
/  Home
│
├─> /auth               (로그인)
└─> /spec-select        (규격 선택 — 인화 시트 프리셋 3종: id_sm / id_md / id_lg)
        │
        ├─ extra: PhotoPreset ─> /camera   ─> /editor (EditorSource.fromCapture)
        └─ extra: PhotoPreset ─> /gallery  ─> /editor (EditorSource.fromFile)
                                                │
                                                │ save 성공
                                                ▼
                                   /result  (extra: { savedPath, preset })
```

- 각 라우트는 `extra` 누락 시 `/spec-select` 로 redirect 되어 깊은 링크 진입 시 안전.
- 2026-04-17 스코프 전환: 기존 "KR/JP × 7종" 구성은 `id_sm`(30×40mm, 8매) / `id_md`(35×45mm, 8매) / `id_lg`(50×70mm, 3매) 3종으로 통합됨 (`NANO_BANANA_REPORT.md §2`, `PRINT_LAYOUT.md`). preset picker UI 노출은 진행 중.
- 서버 호출은 `POST /api/v1/remove-background` 유지 — 의미상 "portrait retouch"지만 엔드포인트명은 하위호환을 위해 유지 (`docs/API.md §0`).
