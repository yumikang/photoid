import 'package:flutter_test/flutter_test.dart';

import 'package:photoid/src/features/editor/services/angle_validator.dart';

/// `AngleValidatorService.evaluateAngles` 순수 함수 테스트.
///
/// 실제 ML Kit 호출은 네이티브 플랫폼 채널이 필요해 unit test 환경에서 불가.
/// 각도 값만 받아 임계값 비교하는 순수 로직을 집중 검증한다.
void main() {
  group('AngleValidatorService.evaluateAngles — 임계값 판정', () {
    test('정면(0/0/0)은 경고 없음', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 0,
        roll: 0,
        pitch: 0,
      );
      expect(r.issue, AngleIssue.none);
      expect(r.hasWarning, isFalse);
      expect(r.userMessage, isEmpty);
    });

    test('yaw 경계값(20°) 정확히는 통과 (strict >)', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 20,
        roll: 0,
        pitch: 0,
      );
      expect(r.issue, AngleIssue.none);
    });

    test('yaw 30° → yawTooLarge 경고', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 30,
        roll: 0,
        pitch: 0,
      );
      expect(r.issue, AngleIssue.yawTooLarge);
      expect(r.hasWarning, isTrue);
      expect(r.yaw, 30);
      expect(r.userMessage, contains('측면'));
      expect(r.title, '측면 각도가 커요');
    });

    test('yaw -30° (음수 측면)도 yawTooLarge', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: -30,
        roll: 0,
        pitch: 0,
      );
      expect(r.issue, AngleIssue.yawTooLarge);
      expect(r.yaw, -30);
    });

    test('roll 20° → rollTooLarge (15° 초과)', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 0,
        roll: 20,
        pitch: 0,
      );
      expect(r.issue, AngleIssue.rollTooLarge);
      expect(r.title, contains('기울'));
    });

    test('roll 15° 경계는 통과', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 0,
        roll: 15,
        pitch: 0,
      );
      expect(r.issue, AngleIssue.none);
    });

    test('pitch 30° → pitchTooLarge (25° 초과)', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 0,
        roll: 0,
        pitch: 30,
      );
      expect(r.issue, AngleIssue.pitchTooLarge);
      expect(r.title, contains('위아래'));
    });

    test('pitch 25° 경계는 통과 — 덜 민감', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 0,
        roll: 0,
        pitch: 25,
      );
      expect(r.issue, AngleIssue.none);
    });
  });

  group('AngleValidatorService.evaluateAngles — 우선순위', () {
    test('yaw > roll > pitch 순으로 경고 (복합 위반 시 yaw 우선)', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 30,
        roll: 20,
        pitch: 30,
      );
      expect(r.issue, AngleIssue.yawTooLarge);
    });

    test('yaw 통과 + roll/pitch 위반 시 roll 우선', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 10,
        roll: 20,
        pitch: 30,
      );
      expect(r.issue, AngleIssue.rollTooLarge);
    });

    test('yaw/roll 통과 + pitch만 위반 → pitchTooLarge', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 10,
        roll: 10,
        pitch: 30,
      );
      expect(r.issue, AngleIssue.pitchTooLarge);
    });
  });

  group('AngleValidationResult — 얼굴 미감지 생성자', () {
    test('faceNotFound 는 모든 각도 null', () {
      const r = AngleValidationResult.faceNotFound();
      expect(r.issue, AngleIssue.faceNotFound);
      expect(r.hasWarning, isTrue);
      expect(r.yaw, isNull);
      expect(r.roll, isNull);
      expect(r.pitch, isNull);
      expect(r.userMessage, contains('얼굴'));
      expect(r.title, '얼굴을 찾지 못했어요');
    });

    test('ok 생성자는 경고 없음', () {
      const r = AngleValidationResult.ok();
      expect(r.issue, AngleIssue.none);
      expect(r.hasWarning, isFalse);
    });
  });

  group('AngleThresholds — 상수 노출', () {
    test('yaw=20, roll=15, pitch=25', () {
      expect(AngleThresholds.yawDeg, 20.0);
      expect(AngleThresholds.rollDeg, 15.0);
      expect(AngleThresholds.pitchDeg, 25.0);
    });
  });

  group('각도 측정값 보존', () {
    test('경고 시 원본 각도 값 유지 (디버그/로깅 용)', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 25.5,
        roll: 16.2,
        pitch: 10.0,
      );
      expect(r.issue, AngleIssue.yawTooLarge);
      expect(r.yaw, 25.5);
      expect(r.roll, 16.2);
      expect(r.pitch, 10.0);
    });

    test('none 결과도 각도 값을 기록 (향후 텔레메트리 용)', () {
      final r = AngleValidatorService.evaluateAngles(
        yaw: 5,
        roll: 3,
        pitch: 10,
      );
      expect(r.issue, AngleIssue.none);
      expect(r.yaw, 5);
      expect(r.roll, 3);
      expect(r.pitch, 10);
    });
  });
}
