import 'dart:typed_data';

/// 인물 보정 응답. 항상 PNG 바이트를 보유한다.
class PortraitRetouchResponse {
  final Uint8List pngBytes;
  final int? processingTimeMs;
  final int? rateLimitRemaining;

  const PortraitRetouchResponse({
    required this.pngBytes,
    this.processingTimeMs,
    this.rateLimitRemaining,
  });
}

@Deprecated('Use PortraitRetouchResponse instead.')
class RemoveBackgroundResponse extends PortraitRetouchResponse {
  const RemoveBackgroundResponse({
    required super.pngBytes,
    super.processingTimeMs,
    super.rateLimitRemaining,
  });

  factory RemoveBackgroundResponse.fromPortraitRetouch(
    PortraitRetouchResponse response,
  ) {
    return RemoveBackgroundResponse(
      pngBytes: response.pngBytes,
      processingTimeMs: response.processingTimeMs,
      rateLimitRemaining: response.rateLimitRemaining,
    );
  }
}
