import 'package:flutter/material.dart';

/// 하단 중앙 셔터 버튼. 활성 시 흰색, 비활성 시 회색 + 햅틱 없음.
class CaptureButton extends StatelessWidget {
  const CaptureButton({
    super.key,
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: '사진 촬영',
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: enabled ? 60 : 52,
              height: enabled ? 60 : 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: enabled
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
