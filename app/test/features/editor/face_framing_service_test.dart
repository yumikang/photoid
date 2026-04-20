import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:photoid/src/features/editor/models/photo_preset.dart';
import 'package:photoid/src/features/editor/services/face_framing_service.dart';

/// 800×1000 cutout 더미 PNG. 중앙에 얼굴 위치를 흉내내는 사각형/원.
/// face geometry 주입 테스트용이라 시각적 정확도보다 픽셀 좌표가 중요.
Uint8List _makeCutout({int w = 800, int h = 1000}) {
  final image = img.Image(width: w, height: h, numChannels: 4);
  // 배경: 투명. (서버 cutout 시뮬레이션)
  img.fill(image, color: img.ColorRgba8(0, 0, 0, 0));
  // 인물 영역 - 단색 사각형으로 채움
  img.fillRect(
    image,
    x1: 200,
    y1: 100,
    x2: 600,
    y2: 900,
    color: img.ColorRgba8(220, 180, 150, 255),
  );
  // 얼굴 위치 표식 (실제 framing 알고리즘은 기하학 직접 받으므로 시각용).
  img.fillCircle(
    image,
    x: 400,
    y: 400,
    radius: 120,
    color: img.ColorRgba8(255, 220, 180, 255),
  );
  return Uint8List.fromList(img.encodePng(image));
}

const _krPassport = PhotoPreset(
  key: 'kr_passport',
  country: 'KR',
  type: 'passport',
  label: '한국 여권 (35×45)',
  mmW: 35,
  mmH: 45,
);
const _krHalf = PhotoPreset(
  key: 'kr_half',
  country: 'KR',
  type: 'half',
  label: '한국 반명함 (30×40)',
  mmW: 30,
  mmH: 40,
);
const _jpVisa = PhotoPreset(
  key: 'jp_visa',
  country: 'JP',
  type: 'visa',
  label: '일본 비자 (45×45)',
  mmW: 45,
  mmH: 45,
);
const _krBusinessCard = PhotoPreset(
  key: 'kr_businesscard',
  country: 'KR',
  type: 'businesscard',
  label: '한국 명함 (50×70)',
  mmW: 50,
  mmH: 70,
);

void main() {
  group('FaceFramingService — 출력 캔버스 픽셀 (PRINT_LAYOUT §2)', () {
    test('kr_passport(35×45) → 480×620', () {
      final png = _makeCutout();
      const geom = FaceGeometry(
        bboxLeft: 280,
        bboxTop: 280,
        bboxRight: 520,
        bboxBottom: 580,
        eyeY: 360,
        chinY: 580,
      );
      final out = frameWithInjectedGeometryForTest(
        cutoutPng: png,
        preset: _krPassport,
        geom: geom,
      );
      final decoded = img.decodePng(out);
      expect(decoded, isNotNull);
      expect(decoded!.width, 480);
      expect(decoded.height, 620);
    });

    test('kr_half(30×40) → 420×560', () {
      final png = _makeCutout();
      const geom = FaceGeometry(
        bboxLeft: 280,
        bboxTop: 280,
        bboxRight: 520,
        bboxBottom: 580,
        eyeY: 360,
        chinY: 580,
      );
      final out = frameWithInjectedGeometryForTest(
        cutoutPng: png,
        preset: _krHalf,
        geom: geom,
      );
      final decoded = img.decodePng(out)!;
      expect(decoded.width, 420);
      expect(decoded.height, 560);
    });

    test('jp_visa(45×45) → 540×540 정사각형', () {
      final png = _makeCutout();
      const geom = FaceGeometry(
        bboxLeft: 280,
        bboxTop: 280,
        bboxRight: 520,
        bboxBottom: 580,
        eyeY: 360,
        chinY: 580,
      );
      final out = frameWithInjectedGeometryForTest(
        cutoutPng: png,
        preset: _jpVisa,
        geom: geom,
      );
      final decoded = img.decodePng(out)!;
      expect(decoded.width, 540);
      expect(decoded.height, 540);
    });

    test('kr_businesscard(50×70) → 640×900', () {
      final png = _makeCutout();
      const geom = FaceGeometry(
        bboxLeft: 280,
        bboxTop: 280,
        bboxRight: 520,
        bboxBottom: 580,
        eyeY: 360,
        chinY: 580,
      );
      final out = frameWithInjectedGeometryForTest(
        cutoutPng: png,
        preset: _krBusinessCard,
        geom: geom,
      );
      final decoded = img.decodePng(out)!;
      expect(decoded.width, 640);
      expect(decoded.height, 900);
    });
  });

  group('FaceFramingService — 얼굴 미감지 폴백', () {
    test('geom=null이면 중앙 cover 크롭 + 규격 출력', () {
      final png = _makeCutout(w: 800, h: 1200);
      final out = frameWithInjectedGeometryForTest(
        cutoutPng: png,
        preset: _krPassport,
        geom: null,
      );
      final decoded = img.decodePng(out)!;
      // 폴백이어도 출력 캔버스 크기는 보장.
      expect(decoded.width, 480);
      expect(decoded.height, 620);
    });

    test('가로형 src도 세로 preset에 맞춰 폴백 cover 동작', () {
      final png = _makeCutout(w: 1600, h: 800);
      final out = frameWithInjectedGeometryForTest(
        cutoutPng: png,
        preset: _krPassport,
        geom: null,
      );
      final decoded = img.decodePng(out)!;
      expect(decoded.width, 480);
      expect(decoded.height, 620);
    });
  });

  group('FaceFramingService — preset 룰 노출 검증', () {
    test('passport류는 머리 75%/눈 35%', () {
      final r = rulesFor(_krPassport);
      expect(r.headRatio, 0.75);
      expect(r.eyeYRatio, 0.35);
    });
    test('halfname은 머리 60%/눈 40%', () {
      final r = rulesFor(_krHalf);
      expect(r.headRatio, 0.60);
      expect(r.eyeYRatio, 0.40);
    });
    test('businesscard는 머리 55%/눈 40%', () {
      final r = rulesFor(_krBusinessCard);
      expect(r.headRatio, 0.55);
      expect(r.eyeYRatio, 0.40);
    });
    test('jp_visa는 머리 70%/눈 35%', () {
      final r = rulesFor(_jpVisa);
      expect(r.headRatio, 0.70);
      expect(r.eyeYRatio, 0.35);
    });
  });

  group('FaceFramingService — 극단 좌표 안전장치', () {
    test('얼굴이 src 경계 가까이 있어도 crop이 src 안에 클램프됨', () {
      // 얼굴이 거의 src의 왼쪽 위 코너에 위치 → crop top/left가 음수가 될 수 있음.
      final png = _makeCutout(w: 800, h: 1000);
      const geom = FaceGeometry(
        bboxLeft: 0,
        bboxTop: 0,
        bboxRight: 200,
        bboxBottom: 200,
        eyeY: 60,
        chinY: 200,
      );
      final out = frameWithInjectedGeometryForTest(
        cutoutPng: png,
        preset: _krPassport,
        geom: geom,
      );
      final decoded = img.decodePng(out)!;
      // 클램프돼도 출력 캔버스는 항상 규격 픽셀.
      expect(decoded.width, 480);
      expect(decoded.height, 620);
    });
  });
}
