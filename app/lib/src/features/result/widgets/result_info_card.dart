import 'package:flutter/material.dart';

import '../../../app/tokens.dart';
import '../../editor/models/photo_preset.dart';

/// 규격/해상도/매수 정보 카드 (Pencil `Info Card`).
///
/// - surface-secondary 배경, radius 12
/// - label(muted, 13) ↔ value(primary, 13, 600) 우측 정렬
class ResultInfoCard extends StatelessWidget {
  const ResultInfoCard({
    super.key,
    required this.preset,
    this.sheetCount,
    this.paperLabel,
  });

  final PhotoPreset? preset;

  /// 인화 시트에 찍히는 사진 매수 (PDF 프리뷰 Info 영역에서 사용).
  final int? sheetCount;

  /// 용지 규격 라벨 (예: "4×6인치 (102×152mm)").
  final String? paperLabel;

  @override
  Widget build(BuildContext context) {
    final rows = <_InfoRowData>[
      if (preset != null)
        _InfoRowData('규격', '${preset!.label} (${preset!.mmW}×${preset!.mmH}mm)'),
      if (preset != null)
        _InfoRowData(
          '해상도',
          '${preset!.pixelWidth} × ${preset!.pixelHeight}px (${preset!.dpi}DPI)',
        ),
      if (paperLabel != null) _InfoRowData('용지 크기', paperLabel!),
      if (sheetCount != null) _InfoRowData('사진 수', '$sheetCount장'),
    ];

    if (rows.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceSecondary,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            _InfoRow(data: rows[i]),
          ],
        ],
      ),
    );
  }
}

class _InfoRowData {
  const _InfoRowData(this.label, this.value);
  final String label;
  final String value;
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.data});
  final _InfoRowData data;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          data.label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            color: AppColors.foregroundMuted,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(
            data.value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.foregroundPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
