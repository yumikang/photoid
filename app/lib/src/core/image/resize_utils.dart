import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 긴 변을 [maxEdge]로 맞춰 리사이즈 (비율 유지).
/// 원본이 이미 작으면 그대로 반환.
img.Image resizeLongestEdge(img.Image src, {int maxEdge = 1024}) {
  final long = src.width > src.height ? src.width : src.height;
  if (long <= maxEdge) return src;
  if (src.width >= src.height) {
    return img.copyResize(src, width: maxEdge, interpolation: img.Interpolation.linear);
  }
  return img.copyResize(src, height: maxEdge, interpolation: img.Interpolation.linear);
}

/// JPEG q85 인코딩. Gemini 업로드 기본값(≈200KB 평균).
Uint8List encodeJpegQ85(img.Image image) {
  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}
