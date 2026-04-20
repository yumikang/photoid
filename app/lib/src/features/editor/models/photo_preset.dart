import 'package:flutter/foundation.dart';

/// 증명사진 규격 정의. PRD §2.2 참조.
@immutable
class PhotoPreset {
  /// 서버/로깅에 쓰는 안정 키. 예: `kr_passport`.
  final String key;

  /// ISO 국가 코드 (예: `KR`, `JP`).
  final String country;

  /// 용도 분류 (예: `passport`, `visa`, `resume`).
  final String type;

  /// 화면에 표시할 라벨 (한글 기준). 다국어는 추후 l10n 도입 시 연결.
  final String label;

  /// 가로 mm.
  final int mmW;

  /// 세로 mm.
  final int mmH;

  /// DPI (기본 300).
  final int dpi;

  const PhotoPreset({
    required this.key,
    required this.country,
    required this.type,
    required this.label,
    required this.mmW,
    required this.mmH,
    this.dpi = 300,
  });

  /// 픽셀 폭 = mm * dpi / 25.4.
  int get pixelWidth => (mmW * dpi / 25.4).round();
  int get pixelHeight => (mmH * dpi / 25.4).round();

  /// `a/b` 형태의 비율 (UI 미리보기 박스 용도).
  double get aspectRatio => mmW / mmH;

  @override
  bool operator ==(Object other) =>
      other is PhotoPreset && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// 지원 규격 7종 (PRD §2.2).
const List<PhotoPreset> kSupportedPresets = [
  PhotoPreset(
    key: 'kr_passport',
    country: 'KR',
    type: 'passport',
    label: '한국 여권 (35×45)',
    mmW: 35,
    mmH: 45,
  ),
  PhotoPreset(
    key: 'kr_id',
    country: 'KR',
    type: 'id',
    label: '한국 주민등록 (35×45)',
    mmW: 35,
    mmH: 45,
  ),
  PhotoPreset(
    key: 'kr_half',
    country: 'KR',
    type: 'half',
    label: '한국 반명함 (30×40)',
    mmW: 30,
    mmH: 40,
  ),
  PhotoPreset(
    key: 'kr_businesscard',
    country: 'KR',
    type: 'businesscard',
    label: '한국 명함 (50×70)',
    mmW: 50,
    mmH: 70,
  ),
  PhotoPreset(
    key: 'jp_passport',
    country: 'JP',
    type: 'passport',
    label: '일본 여권 (35×45)',
    mmW: 35,
    mmH: 45,
  ),
  PhotoPreset(
    key: 'jp_visa',
    country: 'JP',
    type: 'visa',
    label: '일본 비자 (45×45)',
    mmW: 45,
    mmH: 45,
  ),
  PhotoPreset(
    key: 'jp_mynumber',
    country: 'JP',
    type: 'mynumber',
    label: '일본 마이넘버 (30×40)',
    mmW: 30,
    mmH: 40,
  ),
  PhotoPreset(
    key: 'jp_resume',
    country: 'JP',
    type: 'resume',
    label: '일본 이력서 (30×40)',
    mmW: 30,
    mmH: 40,
  ),
  PhotoPreset(
    key: 'jp_businesscard',
    country: 'JP',
    type: 'businesscard',
    label: '일본 명함 (50×70)',
    mmW: 50,
    mmH: 70,
  ),
];
