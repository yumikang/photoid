import 'package:flutter/material.dart';

import '../models/face_validation.dart';

/// 상단 얼굴 가이드 힌트 (한 줄). 판정 결과에 따라 메시지 변경.
class TopHints extends StatelessWidget {
  const TopHints({super.key, required this.validation});

  final FaceValidation validation;

  static const _messages = <String, String>{
    'face_not_detected': '얼굴이 감지되지 않아요',
    'multiple_faces': '혼자 촬영해 주세요',
    'face_frontal': '정면을 바라봐 주세요',
    'face_center': '얼굴을 타원 중앙에 맞춰 주세요',
    'ready': '좋아요! 촬영 버튼을 눌러 주세요',
  };

  @override
  Widget build(BuildContext context) {
    final text = _messages[validation.hintKey] ?? '';
    final good = validation.isValid;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: (good ? const Color(0xFF22C55E) : Colors.black)
            .withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
