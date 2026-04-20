import 'package:flutter/material.dart';

import '../../home/widgets/home_tab_bar.dart' show HomeDesignTokens;

/// Spec Selection 그리드 카드 하나.
///
/// Pencil `jjYSf / 7wLfQ / Af53p` 에 대응.
/// - 선택 상태일 때 accentPrimary 2px outline + icon 틴트 변경.
/// - 아이콘은 상단 48x48 화이트 배경 + 그림자.
class SpecPresetCard extends StatelessWidget {
  const SpecPresetCard({
    super.key,
    required this.name,
    required this.dimensionText,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String dimensionText;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$name, $dimensionText',
      child: Material(
        color: HomeDesignTokens.surfaceSecondary,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? HomeDesignTokens.accentPrimary
                    : Colors.transparent,
                width: 2,
              ),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _IconBadge(
                  icon: icon,
                  iconColor: selected
                      ? HomeDesignTokens.accentPrimary
                      : HomeDesignTokens.foregroundSecondary,
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: HomeDesignTokens.foregroundPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dimensionText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Geist Mono',
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: HomeDesignTokens.foregroundMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.iconColor});

  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: HomeDesignTokens.surfacePrimary,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            offset: Offset(0, 1),
            blurRadius: 2,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 24, color: iconColor),
    );
  }
}
