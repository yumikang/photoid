# Drift Migration Policy

현재 `schemaVersion = 1`. 아래 규칙은 추후 스키마 변경 시 반드시 준수한다.

## 기본 원칙

1. **Additive-only 우선**: 컬럼 추가, 신규 테이블 추가는 기본 전략. 기존 컬럼 삭제/타입 변경은 백필(backfill) 마이그레이션을 반드시 동반한다.
2. **schemaVersion bump**: 스키마 변경 시 `AppDatabase.schemaVersion`을 1 증가시킨다. 건너뛰기 금지.
3. **onUpgrade 분기**: `MigrationStrategy.onUpgrade(m, from, to)`에서 `from` 값 별로 분기하고, 누적 스텝을 모두 실행한다 (예: v1→v3 케이스는 v1→v2, v2→v3 둘 다 수행).
4. **테스트 필수**: 각 마이그레이션은 `test/data/migrations/` 에 before/after 스키마 픽스처 테스트를 추가한다.
5. **드리프트 스키마 스냅샷**: 릴리스 전 `dart run drift_dev schema dump` 로 `drift_schemas/` 스냅샷 갱신 (차후 도입).

## 파괴적 변경 절차

- 데이터 손실 가능 변경은 feature flag 뒤에 숨기고 최소 1개 마이너 릴리스의 grace period를 둔다.
- 대규모 리포맷은 `createMigrator()` 수동 트랜잭션으로 처리하고, 실패 시 `rollback` 경로를 문서화한다.

## 암호화 전환 (예정)

PRD §5.6 에 따라 `encrypted_drift` 도입 시 전체 DB 파일 재암호화 마이그레이션이 필요하다. 전환 전용 onOpen 스텝을 추가하고, 실패 시 플레인 DB 백업을 `photoid.sqlite.bak`으로 보존한다.
