import 'package:flutter/foundation.dart';

/// 실시간 얼굴 감지 결과 (타원 가이드 판정용).
///
/// PRD 기준: |euler.y| < 8°, |euler.x| < 8°, bbox 중심이 타원 중심 ±5%.
@immutable
class FaceValidation {
  const FaceValidation({
    required this.faceCount,
    required this.isFrontal,
    required this.isCentered,
    required this.eulerX,
    required this.eulerY,
  });

  const FaceValidation.empty()
      : faceCount = 0,
        isFrontal = false,
        isCentered = false,
        eulerX = 0,
        eulerY = 0;

  final int faceCount;
  final bool isFrontal;
  final bool isCentered;
  final double eulerX;
  final double eulerY;

  /// 모든 조건 충족 시 가이드 타원을 녹색으로 렌더.
  bool get isValid => faceCount == 1 && isFrontal && isCentered;

  /// 한 줄짜리 상단 힌트 메시지 키. 우선순위는 위에서 아래로.
  String get hintKey {
    if (faceCount == 0) return 'face_not_detected';
    if (faceCount > 1) return 'multiple_faces';
    if (!isFrontal) return 'face_frontal';
    if (!isCentered) return 'face_center';
    return 'ready';
  }
}
