import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:photoid/src/features/editor/models/photo_preset.dart';
import 'package:photoid/src/features/editor/services/print_sheet_service.dart';

Uint8List _makeSquareSourceJpg({int side = 600}) {
  final image = img.Image(width: side, height: side);
  img.fill(image, color: img.ColorRgb8(240, 240, 240));
  img.fillCircle(
    image,
    x: side ~/ 2,
    y: side ~/ 2,
    radius: side ~/ 3,
    color: img.ColorRgb8(180, 120, 90),
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: 90));
}

const _jpVisa = PhotoPreset(
  key: 'jp_visa',
  country: 'JP',
  type: 'visa',
  label: '일본 비자 (45×45)',
  mmW: 45,
  mmH: 45,
);

const _krPassport = PhotoPreset(
  key: 'kr_passport',
  country: 'KR',
  type: 'passport',
  label: '한국 여권 (35×45)',
  mmW: 35,
  mmH: 45,
);

void main() {
  const service = PrintSheetService();

  group('PrintSheetService 45x45 layout', () {
    test('jp_visa 프리셋이 UnsupportedError 없이 시트를 생성한다', () async {
      final source = _makeSquareSourceJpg();

      final bytes = await service.buildJpgLayout(
        imageBytes: source,
        preset: _jpVisa,
        showCropMarks: false,
      );

      expect(bytes, isNotEmpty);
      final decoded = img.decodeImage(bytes);
      expect(decoded, isNotNull);
      // 4x6 인치 landscape @ 300DPI = 1800 × 1200 px
      expect(decoded!.width, 1800);
      expect(decoded.height, 1200);
    });

    test('jp_visa 시트는 crop mark 옵션에 상관없이 성공한다', () async {
      final source = _makeSquareSourceJpg();

      final withMarks = await service.buildJpgLayout(
        imageBytes: source,
        preset: _jpVisa,
        showCropMarks: true,
      );
      expect(withMarks, isNotEmpty);
    });

    test('기존 35x45 프리셋의 동작이 깨지지 않는다 (회귀 방지)', () async {
      final source = _makeSquareSourceJpg();

      final bytes = await service.buildJpgLayout(
        imageBytes: source,
        preset: _krPassport,
        showCropMarks: false,
      );

      final decoded = img.decodeImage(bytes);
      expect(decoded, isNotNull);
      expect(decoded!.width, 1800);
      expect(decoded.height, 1200);
    });
  });
}
