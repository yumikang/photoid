import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

import '../../camera/services/face_detector_service.dart';
import '../models/photo_preset.dart';

/// preset별 프레이밍 규칙 (head ratio = 머리 정수리→턱이 캔버스 높이에서 차지하는 비율,
/// eye ratio = 캔버스 상단에서 눈 위치까지 비율).
///
/// - pass/id: ICAO Doc 9303 70~80% (중간값 0.75), 눈은 위에서 35%
/// - halfname: 상반신 노출, 머리 60%, 눈 40%
/// - businesscard: 여유 있는 상반신 55%, 눈 40%
/// - jp_visa: 정사각형 70%, 눈 35%
@immutable
class FramingRule {
  final double headRatio;
  final double eyeYRatio;
  const FramingRule({required this.headRatio, required this.eyeYRatio});
}

/// preset 키 → 룰 매핑.
const Map<String, FramingRule> _kPresetRules = {
  'kr_passport': FramingRule(headRatio: 0.75, eyeYRatio: 0.35),
  'kr_id': FramingRule(headRatio: 0.75, eyeYRatio: 0.35),
  'jp_passport': FramingRule(headRatio: 0.75, eyeYRatio: 0.35),
  'jp_mynumber': FramingRule(headRatio: 0.75, eyeYRatio: 0.35),
  'kr_half': FramingRule(headRatio: 0.60, eyeYRatio: 0.40),
  'jp_resume': FramingRule(headRatio: 0.60, eyeYRatio: 0.40),
  'kr_businesscard': FramingRule(headRatio: 0.55, eyeYRatio: 0.40),
  'jp_businesscard': FramingRule(headRatio: 0.55, eyeYRatio: 0.40),
  'jp_visa': FramingRule(headRatio: 0.70, eyeYRatio: 0.35),
};

/// 기본값 (정의되지 않은 preset 안전 폴백 = passport 동급).
const FramingRule _kDefaultRule =
    FramingRule(headRatio: 0.75, eyeYRatio: 0.35);

FramingRule rulesFor(PhotoPreset preset) =>
    _kPresetRules[preset.key] ?? _kDefaultRule;

/// `PRINT_LAYOUT.md §2` 권장 제작 픽셀 (인화업체 마진 대응 여유분 포함).
///
/// 30×40 → 420×560 / 35×45 → 480×620 / 45×45 → 540×540 / 50×70 → 640×900.
class _TargetPx {
  final int w;
  final int h;
  const _TargetPx(this.w, this.h);
}

_TargetPx _targetPxFor(PhotoPreset preset) {
  if (preset.mmW == 30 && preset.mmH == 40) return const _TargetPx(420, 560);
  if (preset.mmW == 35 && preset.mmH == 45) return const _TargetPx(480, 620);
  if (preset.mmW == 45 && preset.mmH == 45) return const _TargetPx(540, 540);
  if (preset.mmW == 50 && preset.mmH == 70) return const _TargetPx(640, 900);
  // 알 수 없는 규격 → mm 비율로 480px 폭 기준 환산.
  const w = 480;
  final h = (480 * preset.mmH / preset.mmW).round();
  return _TargetPx(w, h);
}

/// 얼굴 기하학적 정보 (compute isolate로 넘기기 위한 직렬화 가능 구조).
@immutable
class FaceGeometry {
  /// bbox.left, top, right, bottom (원본 cutout 픽셀 좌표).
  final double bboxLeft;
  final double bboxTop;
  final double bboxRight;
  final double bboxBottom;

  /// 눈 평균 y좌표 (원본 픽셀). null이면 bbox.top + bbox.height*0.4 가정.
  final double? eyeY;

  /// 턱 y좌표 (랜드마크 lowerLip 또는 bbox.bottom).
  final double? chinY;

  const FaceGeometry({
    required this.bboxLeft,
    required this.bboxTop,
    required this.bboxRight,
    required this.bboxBottom,
    this.eyeY,
    this.chinY,
  });

  double get bboxWidth => bboxRight - bboxLeft;
  double get bboxHeight => bboxBottom - bboxTop;
  double get bboxCenterX => (bboxLeft + bboxRight) / 2;

  factory FaceGeometry.fromMlkitFace(Face face) {
    final box = face.boundingBox;
    final left = face.landmarks[FaceLandmarkType.leftEye]?.position;
    final right = face.landmarks[FaceLandmarkType.rightEye]?.position;
    double? eyeY;
    if (left != null && right != null) {
      eyeY = (left.y + right.y) / 2.0;
    } else if (left != null) {
      eyeY = left.y.toDouble();
    } else if (right != null) {
      eyeY = right.y.toDouble();
    }
    // chin = bottom mouth landmark (lowerLip 없으므로 bottomMouth 또는
    // bbox.bottom + 약간 보정으로 대체). MLKit FaceLandmarkType에는
    // bottomMouth만 정식 존재.
    final mouth = face.landmarks[FaceLandmarkType.bottomMouth]?.position;
    final chinY = mouth != null
        // bottomMouth는 턱 위쪽이라 bbox.bottom 쪽으로 약간 더 내림.
        ? (mouth.y + (box.bottom - mouth.y) * 0.5)
        : box.bottom.toDouble();
    return FaceGeometry(
      bboxLeft: box.left,
      bboxTop: box.top,
      bboxRight: box.right,
      bboxBottom: box.bottom,
      eyeY: eyeY,
      chinY: chinY.toDouble(),
    );
  }
}

/// cutout PNG를 받아 preset 규격에 맞춰 자동 프레이밍 PNG를 만든다.
///
/// 전제: 입력은 *이미 배경 분리된 인물 PNG* (서버 보정 결과). 프레이밍은
/// 결정적이며 ML Kit가 얼굴을 못 잡을 때만 중앙 크롭 폴백.
class FaceFramingService {
  final FaceDetectorService _detector;

  FaceFramingService({FaceDetectorService? detector})
      : _detector = detector ?? FaceDetectorService();

  /// cutout PNG를 받아 preset 규격에 맞춰 자동 프레이밍한 PNG 반환.
  /// 얼굴 미감지 시 중앙 크롭 폴백.
  Future<Uint8List> frameForPreset(
    Uint8List cutoutPng,
    PhotoPreset preset,
  ) async {
    // ML Kit는 메인 isolate 플랫폼 채널이 필요하므로 여기서 호출 후
    // 결과만 compute로 넘긴다.
    final face = await _detector.detectInBytes(cutoutPng);
    final geom = face != null ? FaceGeometry.fromMlkitFace(face) : null;
    final target = _targetPxFor(preset);
    final rule = rulesFor(preset);
    return compute(
      _frameIsolate,
      _FrameArgs(
        png: cutoutPng,
        geom: geom,
        targetW: target.w,
        targetH: target.h,
        headRatio: rule.headRatio,
        eyeYRatio: rule.eyeYRatio,
      ),
    );
  }

  Future<void> dispose() => _detector.dispose();
}

/// compute() 인자. isolate 경계를 넘으므로 모든 필드 직렬화 가능해야 함.
@immutable
class _FrameArgs {
  final Uint8List png;
  final FaceGeometry? geom;
  final int targetW;
  final int targetH;
  final double headRatio;
  final double eyeYRatio;

  const _FrameArgs({
    required this.png,
    required this.geom,
    required this.targetW,
    required this.targetH,
    required this.headRatio,
    required this.eyeYRatio,
  });
}

/// isolate에서 실행되는 결정적 crop+resize.
///
/// 알고리즘:
///   1) 얼굴 bbox에서 머리 top 추정: bbox.top - bbox.height*0.30 (정수리 보정)
///   2) chin = landmarks(bottomMouth+오프셋) 또는 bbox.bottom
///   3) 추정 머리 픽셀 = chin - headTop
///   4) 목표 머리 픽셀 = targetH * headRatio
///   5) scale = 목표/추정 → crop 박스의 src 크기 = target / scale
///   6) crop 박스 중심: x=bbox 중심, y=눈 위치를 target eyeYRatio에 정렬
///   7) crop → copyResize(target) → encodePng
///   8) geom==null → 중앙 cover-crop 폴백
Uint8List _frameIsolate(_FrameArgs args) {
  final decoded = img.decodePng(args.png);
  if (decoded == null) {
    // 디코드 실패 시 원본 그대로 반환.
    return args.png;
  }
  final srcW = decoded.width;
  final srcH = decoded.height;

  final cropRect =
      _computeCropRect(args.geom, srcW, srcH, args);

  // 경계 내부로 클램프. crop은 음수/초과 좌표를 허용하지 않음.
  final cx = cropRect.left.round().clamp(0, srcW - 1);
  final cy = cropRect.top.round().clamp(0, srcH - 1);
  final cw = cropRect.width.round().clamp(1, srcW - cx);
  final ch = cropRect.height.round().clamp(1, srcH - cy);

  final cropped = img.copyCrop(
    decoded,
    x: cx,
    y: cy,
    width: cw,
    height: ch,
  );

  final resized = img.copyResize(
    cropped,
    width: args.targetW,
    height: args.targetH,
    interpolation: img.Interpolation.cubic,
  );

  return Uint8List.fromList(img.encodePng(resized));
}

/// crop box (src 좌표계) 계산. geom 없으면 중앙 cover crop.
Rect _computeCropRect(
  FaceGeometry? geom,
  int srcW,
  int srcH,
  _FrameArgs args,
) {
  final dstAspect = args.targetW / args.targetH;
  if (geom == null) {
    return _centerCoverRect(srcW, srcH, dstAspect);
  }

  // 1) 머리 정수리 추정. ML Kit bbox는 보통 이마 윗부분에서 시작 →
  // 머리카락/정수리까지는 bbox.height의 약 30%를 추가로 위로.
  final headTop = geom.bboxTop - geom.bboxHeight * 0.30;
  final chin = geom.chinY ?? geom.bboxBottom;
  final headPx = (chin - headTop).clamp(1.0, srcH.toDouble());

  // 2) 목표 캔버스에서 머리가 차지해야 할 픽셀.
  final targetHeadPx = args.targetH * args.headRatio;

  // 3) src→dst 스케일. dst의 1px당 src에서 (1/scale)px.
  final scale = targetHeadPx / headPx;

  // 4) crop box의 src 크기 = target / scale.
  final srcCropW = args.targetW / scale;
  final srcCropH = args.targetH / scale;

  // 5) 정렬 기준점: x = bbox 중심, y = 눈 위치를 target에서 eyeYRatio에 위치.
  final eyeY = geom.eyeY ?? (geom.bboxTop + geom.bboxHeight * 0.40);
  // crop 시작 좌표:
  //   src의 eyeY가 dst에서 (targetH*eyeYRatio)에 와야 하므로
  //   crop top = eyeY - (targetH*eyeYRatio)/scale
  final cropTop = eyeY - (args.targetH * args.eyeYRatio) / scale;
  final cropLeft = geom.bboxCenterX - srcCropW / 2.0;

  return Rect.fromLTWH(cropLeft, cropTop, srcCropW, srcCropH);
}

/// 얼굴 미감지 폴백. 중앙 기준으로 dstAspect와 일치하는 최대 사각형 크롭.
Rect _centerCoverRect(int srcW, int srcH, double dstAspect) {
  final srcAspect = srcW / srcH;
  if (srcAspect > dstAspect) {
    // src가 더 가로로 김 → 좌우를 잘라 세로를 가득.
    final cw = srcH * dstAspect;
    final cx = (srcW - cw) / 2.0;
    return Rect.fromLTWH(cx, 0, cw, srcH.toDouble());
  } else {
    // src가 더 세로로 김 → 위아래를 잘라 가로를 가득.
    final ch = srcW / dstAspect;
    final cy = (srcH - ch) / 2.0;
    return Rect.fromLTWH(0, cy, srcW.toDouble(), ch);
  }
}

// ─── 테스트 전용 노출 (private 함수를 black-box로 검증하기 위한 좁은 API) ───

/// 테스트에서 ML Kit 호출 없이 framing 파이프라인을 검증하기 위해
/// 미리 계산된 geometry를 주입. 운영 코드에서는 사용 금지.
@visibleForTesting
Uint8List frameWithInjectedGeometryForTest({
  required Uint8List cutoutPng,
  required PhotoPreset preset,
  required FaceGeometry? geom,
}) {
  final target = _targetPxFor(preset);
  final rule = rulesFor(preset);
  return _frameIsolate(_FrameArgs(
    png: cutoutPng,
    geom: geom,
    targetW: target.w,
    targetH: target.h,
    headRatio: rule.headRatio,
    eyeYRatio: rule.eyeYRatio,
  ));
}
