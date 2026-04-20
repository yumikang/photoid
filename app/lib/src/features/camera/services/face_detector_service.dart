import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';

import '../models/face_validation.dart';

/// ML Kit Face Detector 래퍼 + 실시간 스트림 throttle.
///
/// - performanceMode.accurate: Euler 각도 정밀도 확보 (PRD §5.3 ±8°).
/// - enableLandmarks/Classification: 향후 눈/입 위치 확장용 (편집 크롭 보조).
/// - 300ms throttle + isProcessing 플래그로 프레임 드롭 (UI 지연 방지).
class FaceDetectorService {
  FaceDetectorService()
      : _detector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.accurate,
            enableLandmarks: true,
            enableClassification: true,
            minFaceSize: 0.2,
          ),
        );

  final FaceDetector _detector;

  bool _busy = false;
  DateTime _lastRun = DateTime.fromMillisecondsSinceEpoch(0);
  static const _throttle = Duration(milliseconds: 350);

  /// 이 함수가 `null`을 반환하면 "이 프레임은 스킵" 의미. 반환되는 최신
  /// 값만 UI에 반영해야 한다.
  Future<FaceValidation?> analyze({
    required CameraImage image,
    required CameraDescription description,
    required DeviceOrientation deviceOrientation,
    required Size previewSize,
  }) async {
    if (_busy) return null;
    final now = DateTime.now();
    if (now.difference(_lastRun) < _throttle) return null;
    _busy = true;
    _lastRun = now;

    try {
      final input = _toInputImage(image, description, deviceOrientation);
      if (input == null) return const FaceValidation.empty();

      final faces = await _detector.processImage(input);
      if (faces.isEmpty) return const FaceValidation.empty();

      // 가장 큰 얼굴을 주 대상으로 (혹시 2명 이상이어도 count로 경고).
      faces.sort(
        (a, b) => (b.boundingBox.width * b.boundingBox.height)
            .compareTo(a.boundingBox.width * a.boundingBox.height),
      );
      final primary = faces.first;

      final eulerY = primary.headEulerAngleY ?? 0;
      final eulerX = primary.headEulerAngleX ?? 0;
      final frontal = eulerY.abs() < 8 && eulerX.abs() < 8;

      // 이미지 좌표계에서 타원 중심(50%,45%) ±5% 허용.
      // 회전 보정까지 고려하지 않고 간이 판정 (정면 촬영 전제).
      final imgW = image.width.toDouble();
      final imgH = image.height.toDouble();
      final cx = primary.boundingBox.center.dx / imgW;
      final cy = primary.boundingBox.center.dy / imgH;
      final centered = (cx - 0.5).abs() < 0.05 && (cy - 0.45).abs() < 0.08;

      return FaceValidation(
        faceCount: faces.length,
        isFrontal: frontal,
        isCentered: centered,
        eulerX: eulerX,
        eulerY: eulerY,
      );
    } finally {
      _busy = false;
    }
  }

  /// 정적 이미지 PNG/JPEG 바이트에서 가장 큰 얼굴 1개를 감지.
  ///
  /// face_framing_service에서 cutout PNG 재분석에 사용. ML Kit은 주 isolate
  /// 의 플랫폼 채널이 필요하므로 `compute()` 내부에서 호출 불가.
  /// 임시 파일로 떨어뜨려 `InputImage.fromFilePath`로 처리한다 (가장 안정).
  Future<Face?> detectInBytes(Uint8List imageBytes) async {
    final tmpDir = await getTemporaryDirectory();
    final path =
        '${tmpDir.path}/_framing_${DateTime.now().microsecondsSinceEpoch}.png';
    final file = File(path);
    try {
      await file.writeAsBytes(imageBytes, flush: true);
      final input = InputImage.fromFilePath(path);
      final faces = await _detector.processImage(input);
      if (faces.isEmpty) return null;
      faces.sort(
        (a, b) => (b.boundingBox.width * b.boundingBox.height)
            .compareTo(a.boundingBox.width * a.boundingBox.height),
      );
      return faces.first;
    } catch (_) {
      // 디코드 실패/플랫폼 오류 → 호출측이 폴백 처리.
      return null;
    } finally {
      // 비동기 정리. 실패해도 무시 (OS 임시 폴더는 자동 청소됨).
      unawaited(
        file.delete().then<void>((_) {}).catchError((Object _) {}),
      );
    }
  }

  Future<void> dispose() => _detector.close();

  // --- InputImage 변환 (flutter-ml/google_ml_kit_flutter 공식 예제 기반). ---

  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  InputImage? _toInputImage(
    CameraImage image,
    CameraDescription desc,
    DeviceOrientation deviceOrientation,
  ) {
    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(desc.sensorOrientation);
    } else {
      final comp = _orientations[deviceOrientation];
      if (comp == null) return null;
      final raw = desc.lensDirection == CameraLensDirection.front
          ? (desc.sensorOrientation + comp) % 360
          : (desc.sensorOrientation - comp + 360) % 360;
      rotation = InputImageRotationValue.fromRawValue(raw);
    }
    if (rotation == null) return null;

    final rawFormat = image.format.raw;
    if (rawFormat is! int) return null;
    final format = InputImageFormatValue.fromRawValue(rawFormat);
    // Android는 nv21(camera에 ImageFormatGroup.nv21 지정 시 단일 plane),
    // iOS는 bgra8888 (단일 plane)만 ML Kit 지원.
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (image.planes.length != 1) return null;
    final plane = image.planes.first;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }
}
