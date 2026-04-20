import 'package:flutter/foundation.dart';

/// 캡처 직후 품질 점수 (조명 + 블러).
///
/// PRD §5.3:
///  - 조명: Y-plane 평균 밝기 80–200
///  - 블러: Laplacian variance > 100
@immutable
class CaptureQuality {
  const CaptureQuality({
    required this.luminance,
    required this.sharpness,
  });

  final double luminance;
  final double sharpness;

  bool get lightingOk => luminance >= 80 && luminance <= 200;
  bool get sharpnessOk => sharpness > 100;
  bool get isAcceptable => lightingOk && sharpnessOk;

  String? get warningKey {
    if (!lightingOk) {
      return luminance < 80 ? 'lighting_dark' : 'lighting_bright';
    }
    if (!sharpnessOk) return 'blur_detected';
    return null;
  }
}

/// 편집 화면으로 전달될 캡처 결과. Wave 3 라우터 연결 시 extra로 사용.
@immutable
class CapturedPhoto {
  const CapturedPhoto({
    required this.path,
    required this.width,
    required this.height,
    required this.quality,
    required this.isFrontCamera,
  });

  final String path;
  final int width;
  final int height;
  final CaptureQuality quality;
  final bool isFrontCamera;
}
