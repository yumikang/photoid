import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Y-plane 평균 밝기 (0–255). NV21/YUV420 모두 첫 plane이 Luma.
double luminanceFromYPlane(Uint8List yPlane) {
  if (yPlane.isEmpty) return 0;
  // 샘플링으로 20MP OOM 회피. 매 16번째 픽셀만.
  var sum = 0;
  var count = 0;
  for (var i = 0; i < yPlane.length; i += 16) {
    sum += yPlane[i];
    count++;
  }
  return count == 0 ? 0 : sum / count;
}

/// Laplacian variance — 블러 지표. 값이 높을수록 선명.
///
/// 3x3 Laplacian 커널: [0,1,0, 1,-4,1, 0,1,0]. 그레이스케일에서 계산.
double laplacianVariance(img.Image image) {
  final gray = img.grayscale(image);
  final w = gray.width;
  final h = gray.height;
  if (w < 3 || h < 3) return 0;

  final values = <double>[];
  var mean = 0.0;

  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final c = gray.getPixel(x, y).luminance;
      final t = gray.getPixel(x, y - 1).luminance;
      final b = gray.getPixel(x, y + 1).luminance;
      final l = gray.getPixel(x - 1, y).luminance;
      final r = gray.getPixel(x + 1, y).luminance;
      final lap = (t + b + l + r - 4 * c).toDouble();
      values.add(lap);
      mean += lap;
    }
  }

  if (values.isEmpty) return 0;
  mean /= values.length;

  var variance = 0.0;
  for (final v in values) {
    final d = v - mean;
    variance += d * d;
  }
  return variance / values.length;
}
