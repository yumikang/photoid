import 'package:flutter/material.dart';

import '../../home/widgets/home_tab_bar.dart' show HomeDesignTokens;

/// 한국/일본 2-segmented control. Pencil `p3ibY` 대응.
///
/// Material 의 SegmentedButton 을 쓰지 않는 이유: 디자인이 pill + inner pill 로
/// 완전히 커스텀 스타일이며, SegmentedButton 의 M3 outline / checkmark UI 와
/// 충돌한다. 가벼운 Row 로 수동 구현한다.
class CountrySegmentedControl extends StatelessWidget {
  const CountrySegmentedControl({
    super.key,
    required this.value,
    required this.onChanged,
  });

  /// 'KR' 또는 'JP'.
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: HomeDesignTokens.surfaceSecondary,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: '🇰🇷 한국',
              selected: value == 'KR',
              onTap: () => onChanged('KR'),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              label: '🇯🇵 일본',
              selected: value == 'JP',
              onTap: () => onChanged('JP'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected
            ? HomeDesignTokens.foregroundPrimary
            : HomeDesignTokens.foregroundMuted,
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? HomeDesignTokens.surfacePrimary : Colors.transparent,
        borderRadius: BorderRadius.circular(9999),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(9999),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9999),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x0A000000),
                        offset: Offset(0, 1),
                        blurRadius: 2,
                      ),
                    ]
                  : null,
            ),
            child: Center(child: text),
          ),
        ),
      ),
    );
  }
}
