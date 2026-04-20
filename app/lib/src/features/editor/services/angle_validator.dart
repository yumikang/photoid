import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../camera/services/face_detector_service.dart';

/// 측면 각도 사전 검증 결과 종류.
///
/// 서버의 Gemini 자세 교정에도 한계가 있어, 극단적 측면/기울어짐/위아래 각도는
/// 결과가 어색하게 나온다. 편집 화면 진입 직후 ML Kit로 재검출하여 임계값
/// 초과 시 [AngleValidationResult]로 사용자에게 경고한다.
///
/// 우선순위 (상→하):
///   faceNotFound > yawTooLarge > rollTooLarge > pitchTooLarge > none
enum AngleIssue {
  /// 경고 없음. API 호출 진행 가능.
  none,

  /// 얼굴이 감지되지 않음.
  faceNotFound,

  /// 좌우 회전(yaw, `headEulerAngleY`) 임계 초과.
  yawTooLarge,

  /// 고개 기울임(roll, `headEulerAngleZ`) 임계 초과.
  rollTooLarge,

  /// 위아래(pitch, `headEulerAngleX`) 임계 초과.
  pitchTooLarge,
}

/// ML Kit 각도 임계값 (모두 degree 단위).
///
/// 단위 근거 (ML Kit 공식 문서):
///   - `headEulerAngleX`: pitch, 위아래 각도 (양수=위 바라봄)
///   - `headEulerAngleY`: yaw, 좌우 회전 (양수=오른쪽)
///   - `headEulerAngleZ`: roll, 머리 기울기 (양수=반시계)
///   모두 degrees.
///
/// 근거:
/// - ICAO Doc 9303 (여권 사진 국제 표준) pose deviation 허용치 ±5°.
///   그러나 스마트폰 갤러리 현실 분포는 훨씬 넓어서 ±5°로 컷하면 대다수 경고.
/// - 실시간 촬영 가이드(`FaceDetectorService.analyze`)는 8°로 컷.
///   사전 검증은 *이미 찍힌* 사진이 대상이므로 더 관대하게.
/// - Gemini 자세 교정의 한계 테스트 결과(내부 QA): yaw 20°, roll 15° 이상에서
///   결과 품질 급락. pitch는 얼굴 구조가 상대적으로 유지되어 25°까지 허용.
class AngleThresholds {
  const AngleThresholds._();

  /// |yaw| > 20° → 경고.
  static const double yawDeg = 20.0;

  /// |roll| > 15° → 경고. 기울기는 크롭으로도 회복 어려우므로 더 엄격.
  static const double rollDeg = 15.0;

  /// |pitch| > 25° → 경고. 덜 민감 (일상 사진 상당수 포함).
  static const double pitchDeg = 25.0;
}

/// 각도 검증 결과. UI에서 [hasWarning] + [userMessage] 사용.
@immutable
class AngleValidationResult {
  /// 검증 이슈 종류.
  final AngleIssue issue;

  /// 실제 측정된 각도 (degree). [issue]==[AngleIssue.faceNotFound]면 모두 null.
  final double? yaw;
  final double? roll;
  final double? pitch;

  const AngleValidationResult({
    required this.issue,
    this.yaw,
    this.roll,
    this.pitch,
  });

  /// 경고 없음 결과의 싱글톤 생성자.
  const AngleValidationResult.ok()
      : issue = AngleIssue.none,
        yaw = null,
        roll = null,
        pitch = null;

  /// 얼굴 미감지 결과.
  const AngleValidationResult.faceNotFound()
      : issue = AngleIssue.faceNotFound,
        yaw = null,
        roll = null,
        pitch = null;

  /// 경고 필요 여부.
  bool get hasWarning => issue != AngleIssue.none;

  /// 사용자에게 보여줄 한국어 메시지. 배너 본문.
  String get userMessage {
    switch (issue) {
      case AngleIssue.none:
        return '';
      case AngleIssue.faceNotFound:
        return '얼굴을 찾지 못했어요.';
      case AngleIssue.yawTooLarge:
        return '측면 각도가 커요. 결과가 자연스럽지 않을 수 있어요.';
      case AngleIssue.rollTooLarge:
        return '고개가 기울어져 있어요. 결과가 자연스럽지 않을 수 있어요.';
      case AngleIssue.pitchTooLarge:
        return '위아래 각도가 커요. 결과가 자연스럽지 않을 수 있어요.';
    }
  }

  /// 배너 제목.
  String get title {
    switch (issue) {
      case AngleIssue.none:
        return '';
      case AngleIssue.faceNotFound:
        return '얼굴을 찾지 못했어요';
      case AngleIssue.yawTooLarge:
        return '측면 각도가 커요';
      case AngleIssue.rollTooLarge:
        return '기울어진 각도가 커요';
      case AngleIssue.pitchTooLarge:
        return '위아래 각도가 커요';
    }
  }
}

/// 정적 이미지의 얼굴 각도를 ML Kit로 검증한다.
///
/// - 편집 진입 직후 원본 바이트로 호출.
/// - 다중 얼굴 감지 시 가장 큰 bbox 얼굴 하나만 사용.
/// - `FaceDetectorService.detectInBytes`를 재사용 (ML Kit 핸들 공유).
class AngleValidatorService {
  final FaceDetectorService _detector;

  /// 테스트에서 detector 주입 가능. 실제 사용 시 기본 detector로 생성.
  AngleValidatorService({FaceDetectorService? detector})
      : _detector = detector ?? FaceDetectorService();

  /// [imageBytes]의 얼굴 각도를 검증.
  ///
  /// - 얼굴 미감지 → [AngleIssue.faceNotFound]
  /// - |yaw| > 20° → [AngleIssue.yawTooLarge]
  /// - |roll| > 15° → [AngleIssue.rollTooLarge]
  /// - |pitch| > 25° → [AngleIssue.pitchTooLarge]
  /// - 전부 통과 → [AngleIssue.none]
  ///
  /// 우선순위는 선언된 순. 가장 심각한 1개 issue만 반환한다.
  Future<AngleValidationResult> validate(Uint8List imageBytes) async {
    final face = await _detector.detectInBytes(imageBytes);
    if (face == null) {
      return const AngleValidationResult.faceNotFound();
    }
    return evaluateFace(face);
  }

  /// 단위 테스트 및 framing service와 공유 가능한 순수 함수.
  ///
  /// ML Kit `Face` 인스턴스를 받아 임계값만 비교. null 각도는 0으로 취급.
  @visibleForTesting
  static AngleValidationResult evaluateFace(Face face) {
    final yaw = face.headEulerAngleY ?? 0.0;
    final roll = face.headEulerAngleZ ?? 0.0;
    final pitch = face.headEulerAngleX ?? 0.0;
    return evaluateAngles(yaw: yaw, roll: roll, pitch: pitch);
  }

  /// 각도 값만 받아 임계값 비교. ML Kit 의존성 없이 테스트하기 위함.
  @visibleForTesting
  static AngleValidationResult evaluateAngles({
    required double yaw,
    required double roll,
    required double pitch,
  }) {
    if (yaw.abs() > AngleThresholds.yawDeg) {
      return AngleValidationResult(
        issue: AngleIssue.yawTooLarge,
        yaw: yaw,
        roll: roll,
        pitch: pitch,
      );
    }
    if (roll.abs() > AngleThresholds.rollDeg) {
      return AngleValidationResult(
        issue: AngleIssue.rollTooLarge,
        yaw: yaw,
        roll: roll,
        pitch: pitch,
      );
    }
    if (pitch.abs() > AngleThresholds.pitchDeg) {
      return AngleValidationResult(
        issue: AngleIssue.pitchTooLarge,
        yaw: yaw,
        roll: roll,
        pitch: pitch,
      );
    }
    return AngleValidationResult(
      issue: AngleIssue.none,
      yaw: yaw,
      roll: roll,
      pitch: pitch,
    );
  }

  /// ML Kit 핸들 정리. Controller dispose 시점에 호출.
  Future<void> dispose() => _detector.dispose();
}
