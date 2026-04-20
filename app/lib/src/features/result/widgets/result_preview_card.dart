import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/tokens.dart';

/// 260×260 미리보기 카드 (Pencil `Preview Card`).
///
/// - 사진 파일을 8pt 라운드로 표시
/// - 하단 `specLabel` (예: "여권 · 35×45mm · 300DPI")
/// - 사진이 없거나 파일을 찾지 못하면 placeholder 표시
class ResultPreviewCard extends StatelessWidget {
  const ResultPreviewCard({super.key, required this.path, this.specLabel});

  final String? path;
  final String? specLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      height: 260,
      decoration: BoxDecoration(
        color: AppColors.surfaceSecondary,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: _buildPhoto(),
                ),
              ),
            ),
          ),
          if (specLabel != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              specLabel!,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.foregroundMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhoto() {
    if (path == null) {
      return _placeholder('미리보기할 사진이 없어요');
    }
    final file = File(path!);
    if (!file.existsSync()) {
      return _placeholder('파일을 찾을 수 없어요');
    }
    return Image.file(file, fit: BoxFit.contain);
  }

  Widget _placeholder(String message) {
    return Container(
      color: AppColors.bgSkyblue,
      alignment: Alignment.center,
      child: Text(
        message,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppColors.foregroundSecondary,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
