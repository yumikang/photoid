import 'package:flutter/material.dart';

import '../../../app/tokens.dart';
import '../models/edit_state.dart';

/// AI 피부보정 강도 3-세그먼트 선택기.
///
/// 서버 `retouch_level` (light|medium|korean)에 매핑.
/// 기본 선택은 [RetouchLevel.korean] — 증명/여권사진 시장 특성상
/// 스튜디오 보정이 관례이기 때문.
///
/// 이목구비(눈·코·입 위치/형태)는 서버 프롬프트가 항상 보존하므로
/// UI에서 명시적으로 안내한다.
class RetouchLevelSelector extends StatelessWidget {
  const RetouchLevelSelector({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final RetouchLevel current;

  /// null이면 비활성 (업로드 전/처리 중).
  final ValueChanged<RetouchLevel>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    // Material 3 SegmentedButton — ToggleButtons의 후속. 2~5개 옵션에 적합.
    // 단일 선택이 기본이므로 multiSelectionEnabled는 설정하지 않는다.
    return Semantics(
      label: 'AI 보정 강도',
      child: SegmentedButton<RetouchLevel>(
        segments: RetouchLevel.values
            .map(
              (lv) => ButtonSegment<RetouchLevel>(
                value: lv,
                label: Text(
                  lv.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            )
            .toList(),
        selected: <RetouchLevel>{current},
        showSelectedIcon: false,
        onSelectionChanged: enabled
            ? (set) {
                if (set.isEmpty) return;
                onChanged!(set.first);
              }
            : null,
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.accentPrimary;
            }
            return AppColors.surfaceSecondary;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.foregroundInverse;
            }
            return AppColors.foregroundPrimary;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const BorderSide(
                color: AppColors.accentPrimary,
                width: 1.5,
              );
            }
            return const BorderSide(color: Color(0xFFE0E0E0), width: 1);
          }),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
          ),
        ),
      ),
    );
  }
}
