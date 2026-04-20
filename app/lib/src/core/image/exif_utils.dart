import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// EXIF orientation 정보를 픽셀에 굽는다 (bake).
///
/// Gemini 업로드 전 필수 — 많은 서버가 EXIF orientation을 무시하기 때문.
/// [image] 패키지 4.x의 [img.bakeOrientation]은 EXIF를 제거하고
/// 회전된 픽셀 이미지를 반환한다.
img.Image? bakeOrientationFromBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  return img.bakeOrientation(decoded);
}

/// 전면 카메라로 촬영된 사진이 일부 기기(삼성/샤오미)에서
/// 저장 시 거울반사되어 있는 경우를 위한 수평 뒤집기.
img.Image flipHorizontal(img.Image image) => img.flipHorizontal(image);
