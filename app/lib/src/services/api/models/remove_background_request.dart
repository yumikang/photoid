import 'dart:io';

/// 인물 보정 요청 모델.
///
/// 백엔드 연동은 현재도 `POST /api/v1/remove-background`를 사용한다.
class PortraitRetouchRequest {
  /// 업로드할 이미지 파일 (JPEG/PNG/HEIC).
  final File imageFile;

  /// 배경색 HEX (`#FFFFFF`). null = transparent.
  final String? backgroundColor;

  /// 서버 로깅용 프리셋 키 (예: `kr_passport`).
  final String? preset;

  /// AI 피부보정 강도. 서버는 `light | medium | korean` 3단계 지원.
  /// null = 서버 기본값 (`light`) 사용.
  final String? retouchLevel;

  const PortraitRetouchRequest({
    required this.imageFile,
    this.backgroundColor,
    this.preset,
    this.retouchLevel,
  });

  @Deprecated('Use backgroundColor instead.')
  String? get bgColor => backgroundColor;
}

@Deprecated('Use PortraitRetouchRequest instead.')
class RemoveBackgroundRequest extends PortraitRetouchRequest {
  const RemoveBackgroundRequest({
    required super.imageFile,
    String? bgColor,
    super.preset,
    super.retouchLevel,
  }) : super(backgroundColor: bgColor);
}
