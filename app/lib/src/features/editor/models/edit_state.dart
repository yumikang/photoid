import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../services/api/models/api_error.dart';
import '../services/angle_validator.dart';
import 'photo_preset.dart';

/// 편집 상태 머신: initial → uploading → processing → ready → saving → saved.
enum EditStatus { initial, uploading, processing, ready, saving, saved, error }

/// 5개 배경색 프리셋 (PRD §2.3).
enum BackgroundColor {
  white('#FFFFFF', '흰색'),
  sky('#B3D9FF', '하늘색'),
  blue('#4A90E2', '파란색'),
  gray('#D3D3D3', '회색'),
  beige('#F5F0E1', '베이지');

  final String hex;
  final String label;
  const BackgroundColor(this.hex, this.label);
}

/// AI 피부보정 강도. 서버 `retouch_level` 필드에 그대로 매핑된다.
/// - [light]: 피부톤만 정리, 원본 질감 최대 유지 ("자연스럽게")
/// - [medium]: 잡티/그늘 제거 등 일반 보정 ("보통")
/// - [korean]: 한국식 스튜디오 뽀샵 ("스튜디오") — **기본값**
///
/// 이목구비 위치/형태는 서버 프롬프트가 항상 보존한다.
enum RetouchLevel {
  light('자연스럽게'),
  medium('보통'),
  korean('스튜디오');

  final String label;
  const RetouchLevel(this.label);
}

@immutable
class EditState {
  final EditStatus status;

  /// 사용자가 선택한 원본 이미지 (EXIF 베이크 전 원본).
  final File? sourceFile;

  /// 인물 보정 직후 서버가 돌려준 투명 PNG.
  final Uint8List? cutoutPng;

  /// 선택한 배경색과 합성이 끝난 인쇄용 PNG.
  final Uint8List? composedPng;

  /// 최종 저장된 파일 경로 (saved 상태에서만 non-null).
  final String? savedPath;

  final PhotoPreset preset;
  final BackgroundColor bgColor;

  /// AI 피부보정 강도. 기본값 [RetouchLevel.korean] — 한국 시장 타겟이며
  /// 스튜디오 보정이 사실상 관례(증명/여권사진). 유저가 원하면 `light` 또는
  /// `medium`으로 낮출 수 있다.
  final RetouchLevel retouchLevel;

  /// 수동 조정 값 (-1.0 ~ 1.0 범위). 0.0 = 자동 크롭.
  final double offsetX;
  final double offsetY;

  /// 확대 배율 (0.5 ~ 2.0).
  final double scale;

  final ApiError? error;

  /// 편집 진입 시 원본 이미지에 대한 측면 각도 검증 결과.
  /// `hasWarning == true` 이면 AI 보정 호출을 **보류**한다.
  /// 사용자가 "그래도 진행"을 눌러 [proceedDespiteWarning]=true 가 되면
  /// 정상 파이프라인(API 호출 → framing → 합성)으로 진행.
  final AngleValidationResult? angleWarning;

  /// 사용자가 측면 각도 경고를 수락(무시)하고 진행 결정했는지.
  /// false 상태에서 [angleWarning]가 존재하면 편집 화면은 배너만 노출하고
  /// API 호출은 하지 않는다.
  final bool proceedDespiteWarning;

  const EditState({
    this.status = EditStatus.initial,
    this.sourceFile,
    this.cutoutPng,
    this.composedPng,
    this.savedPath,
    this.preset = _defaultPreset,
    this.bgColor = BackgroundColor.white,
    this.retouchLevel = RetouchLevel.korean,
    this.offsetX = 0,
    this.offsetY = 0,
    this.scale = 1.0,
    this.error,
    this.angleWarning,
    this.proceedDespiteWarning = false,
  });

  EditState copyWith({
    EditStatus? status,
    File? sourceFile,
    Uint8List? cutoutPng,
    Uint8List? composedPng,
    String? savedPath,
    PhotoPreset? preset,
    BackgroundColor? bgColor,
    RetouchLevel? retouchLevel,
    double? offsetX,
    double? offsetY,
    double? scale,
    ApiError? error,
    bool clearError = false,
    AngleValidationResult? angleWarning,
    bool clearAngleWarning = false,
    bool? proceedDespiteWarning,
  }) {
    return EditState(
      status: status ?? this.status,
      sourceFile: sourceFile ?? this.sourceFile,
      cutoutPng: cutoutPng ?? this.cutoutPng,
      composedPng: composedPng ?? this.composedPng,
      savedPath: savedPath ?? this.savedPath,
      preset: preset ?? this.preset,
      bgColor: bgColor ?? this.bgColor,
      retouchLevel: retouchLevel ?? this.retouchLevel,
      offsetX: offsetX ?? this.offsetX,
      offsetY: offsetY ?? this.offsetY,
      scale: scale ?? this.scale,
      error: clearError ? null : (error ?? this.error),
      angleWarning:
          clearAngleWarning ? null : (angleWarning ?? this.angleWarning),
      proceedDespiteWarning:
          proceedDespiteWarning ?? this.proceedDespiteWarning,
    );
  }

  bool get isBusy =>
      status == EditStatus.uploading ||
      status == EditStatus.processing ||
      status == EditStatus.saving;
}

/// `kSupportedPresets[0]`와 동일한 const 인스턴스 (기본값에만 사용).
const PhotoPreset _defaultPreset = PhotoPreset(
  key: 'kr_passport',
  country: 'KR',
  type: 'passport',
  label: '한국 여권 (35×45)',
  mmW: 35,
  mmH: 45,
);
