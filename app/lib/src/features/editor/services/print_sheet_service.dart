import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models/photo_preset.dart';

class PrintSheetService {
  const PrintSheetService();

  Future<Uint8List> buildJpgLayout({
    required Uint8List imageBytes,
    required PhotoPreset preset,
    bool showCropMarks = true,
  }) async {
    final source = img.decodeImage(imageBytes);
    if (source == null) {
      throw StateError('출력용 이미지 디코드에 실패했습니다.');
    }

    final spec = _sheetSpecForPreset(preset);
    final canvas = img.Image(
      width: spec.canvasWidth,
      height: spec.canvasHeight,
    );
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));

    final photo = _coverResize(
      source,
      targetWidth: preset.pixelWidth,
      targetHeight: preset.pixelHeight,
    );

    final totalWidth =
        (spec.columns * preset.pixelWidth) + ((spec.columns - 1) * spec.gapPx);
    final totalHeight =
        (spec.rows * preset.pixelHeight) + ((spec.rows - 1) * spec.gapPx);
    final startX = ((spec.canvasWidth - totalWidth) / 2).round();
    final startY = ((spec.canvasHeight - totalHeight) / 2).round();

    for (var index = 0; index < spec.copyCount; index++) {
      final col = index % spec.columns;
      final row = index ~/ spec.columns;
      final x = startX + col * (preset.pixelWidth + spec.gapPx);
      final y = startY + row * (preset.pixelHeight + spec.gapPx);
      img.compositeImage(canvas, photo, dstX: x, dstY: y);
      if (showCropMarks) {
        _drawCropMarks(
          canvas,
          x: x,
          y: y,
          width: preset.pixelWidth,
          height: preset.pixelHeight,
        );
      }
    }

    return Uint8List.fromList(img.encodeJpg(canvas, quality: 92));
  }

  img.Image _coverResize(
    img.Image source, {
    required int targetWidth,
    required int targetHeight,
  }) {
    final srcRatio = source.width / source.height;
    final dstRatio = targetWidth / targetHeight;

    late img.Image cropped;
    if (srcRatio > dstRatio) {
      final cropWidth = (source.height * dstRatio).round();
      final offsetX = ((source.width - cropWidth) / 2).round();
      cropped = img.copyCrop(
        source,
        x: offsetX,
        y: 0,
        width: cropWidth,
        height: source.height,
      );
    } else {
      final cropHeight = (source.width / dstRatio).round();
      final offsetY = ((source.height - cropHeight) / 2).round();
      cropped = img.copyCrop(
        source,
        x: 0,
        y: offsetY,
        width: source.width,
        height: cropHeight,
      );
    }

    return img.copyResize(
      cropped,
      width: targetWidth,
      height: targetHeight,
      interpolation: img.Interpolation.cubic,
    );
  }

  void _drawCropMarks(
    img.Image canvas, {
    required int x,
    required int y,
    required int width,
    required int height,
  }) {
    const markLength = 24;
    final color = img.ColorRgb8(102, 102, 102);
    for (var thickness = 0; thickness < 2; thickness++) {
      img.drawLine(
        canvas,
        x1: x - markLength,
        y1: y + thickness,
        x2: x - 4,
        y2: y + thickness,
        color: color,
      );
      img.drawLine(
        canvas,
        x1: x + thickness,
        y1: y - markLength,
        x2: x + thickness,
        y2: y - 4,
        color: color,
      );

      img.drawLine(
        canvas,
        x1: x + width + 4,
        y1: y + thickness,
        x2: x + width + markLength,
        y2: y + thickness,
        color: color,
      );
      img.drawLine(
        canvas,
        x1: x + width - thickness,
        y1: y - markLength,
        x2: x + width - thickness,
        y2: y - 4,
        color: color,
      );

      img.drawLine(
        canvas,
        x1: x - markLength,
        y1: y + height - thickness,
        x2: x - 4,
        y2: y + height - thickness,
        color: color,
      );
      img.drawLine(
        canvas,
        x1: x + thickness,
        y1: y + height + 4,
        x2: x + thickness,
        y2: y + height + markLength,
        color: color,
      );

      img.drawLine(
        canvas,
        x1: x + width + 4,
        y1: y + height - thickness,
        x2: x + width + markLength,
        y2: y + height - thickness,
        color: color,
      );
      img.drawLine(
        canvas,
        x1: x + width - thickness,
        y1: y + height + 4,
        x2: x + width - thickness,
        y2: y + height + markLength,
        color: color,
      );
    }
  }

  _PrintSheetSpec _sheetSpecForPreset(PhotoPreset preset) {
    if (preset.mmW == 30 && preset.mmH == 40) {
      return const _PrintSheetSpec(
        canvasWidth: 1800,
        canvasHeight: 1200,
        columns: 4,
        rows: 2,
        gapPx: 20,
        copyCount: 8,
      );
    }
    if (preset.mmW == 35 && preset.mmH == 45) {
      return const _PrintSheetSpec(
        canvasWidth: 1800,
        canvasHeight: 1200,
        columns: 4,
        rows: 2,
        gapPx: 20,
        copyCount: 8,
      );
    }
    if (preset.mmW == 50 && preset.mmH == 70) {
      return const _PrintSheetSpec(
        canvasWidth: 2100,
        canvasHeight: 1500,
        columns: 3,
        rows: 1,
        gapPx: 30,
        copyCount: 3,
      );
    }
    if (preset.mmW == 45 && preset.mmH == 45) {
      // 45×45mm 정사각형 (일본 비자). 4×6 landscape 캔버스 1800×1200.
      // 3열 × 2행 = 6매. 컷 531×531 px @ 300DPI.
      //   가로: 3×531 + 2×20 = 1633 → 양옆 여백 (1800-1633)/2 = 83 px
      //   세로: 2×531 + 1×20 = 1082 → 상하 여백 (1200-1082)/2 = 59 px
      return const _PrintSheetSpec(
        canvasWidth: 1800,
        canvasHeight: 1200,
        columns: 3,
        rows: 2,
        gapPx: 20,
        copyCount: 6,
      );
    }
    throw UnsupportedError('지원하지 않는 인화 시트 규격: ${preset.mmW}x${preset.mmH}');
  }
}

class _PrintSheetSpec {
  final int canvasWidth;
  final int canvasHeight;
  final int columns;
  final int rows;
  final int gapPx;
  final int copyCount;

  const _PrintSheetSpec({
    required this.canvasWidth,
    required this.canvasHeight,
    required this.columns,
    required this.rows,
    required this.gapPx,
    required this.copyCount,
  });
}
