import 'package:flutter/material.dart';

/// 반투명 마스크 + 얼굴 타원 가이드.
///
/// 성공(검증 통과) 시 녹색, 실패 시 적색 테두리. 마스크는 타원 외곽만 어둡게
/// 깔아서 사용자가 구도를 맞추기 쉽게 한다.
class GuideOverlay extends StatelessWidget {
  const GuideOverlay({super.key, required this.isValid});

  final bool isValid;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _GuidePainter(
          borderColor: isValid ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _GuidePainter extends CustomPainter {
  _GuidePainter({required this.borderColor});

  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    // 타원 크기: 폭 70%, 높이 비율 1.3 (세로로 길쭉한 얼굴형).
    final w = size.width * 0.70;
    final h = w * 1.30;
    final cx = size.width / 2;
    final cy = size.height * 0.45; // 상단 45% 지점 (눈 위치와 일치)
    final oval = Rect.fromCenter(center: Offset(cx, cy), width: w, height: h);

    // 1) 반투명 마스크 (타원 외곽만).
    final outer = Path()..addRect(Offset.zero & size);
    final inner = Path()..addOval(oval);
    final mask = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(
      mask,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    // 2) 타원 테두리.
    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = borderColor,
    );

    // 3) 가로/세로 중앙 십자선 (얼굴 정렬 가이드).
    final hint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(cx - 16, cy), Offset(cx + 16, cy), hint);
    canvas.drawLine(Offset(cx, cy - 16), Offset(cx, cy + 16), hint);
  }

  @override
  bool shouldRepaint(covariant _GuidePainter old) =>
      old.borderColor != borderColor;
}
