import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../camera/models/capture_quality.dart';
import 'photo_preset.dart';

/// 편집 화면으로 진입할 때의 소스 입력.
///
/// - 카메라 경로: `EditorSource.fromCapture(CapturedPhoto, PhotoPreset)`
///   └─ width/height/quality/전면카메라 여부 메타까지 보존
/// - 갤러리 경로: `EditorSource.fromFile(File, PhotoPreset)`
///   └─ picker가 돌려준 원본 파일만. EXIF/치수는 editor에서 디코딩.
///
/// `preset` 은 spec_select 에서 선택한 규격. 편집 컨트롤러 초기화 시
/// 바로 사용된다.
///
/// go_router 14.x `extra` 로 전달된다. `extra`는 `Object?` 이므로
/// 라우터에서는 `state.extra as EditorSource?` 로 방어적으로 캐스팅.
@immutable
sealed class EditorSource {
  const EditorSource({required this.preset});

  final PhotoPreset preset;

  /// editor_controller 가 실제로 업로드할 원본 파일.
  File get file;

  /// 카메라 촬영 경로로 진입했는지 여부. 각도 경고 배너에서 "다시 촬영"
  /// 버튼 노출 여부를 결정한다.
  bool get isFromCamera;

  const factory EditorSource.fromFile(File file, PhotoPreset preset) =
      _FileSource;

  const factory EditorSource.fromCapture(
    CapturedPhoto captured,
    PhotoPreset preset,
  ) = _CaptureSource;
}

class _FileSource extends EditorSource {
  const _FileSource(this._file, PhotoPreset preset) : super(preset: preset);
  final File _file;

  @override
  File get file => _file;

  @override
  bool get isFromCamera => false;
}

class _CaptureSource extends EditorSource {
  const _CaptureSource(this.captured, PhotoPreset preset)
      : super(preset: preset);
  final CapturedPhoto captured;

  // 매 호출마다 새 File 인스턴스. path 는 동일.
  @override
  File get file => File(captured.path);

  @override
  bool get isFromCamera => true;
}
