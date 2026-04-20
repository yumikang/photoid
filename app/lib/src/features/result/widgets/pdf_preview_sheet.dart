import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../app/tokens.dart';
import '../../editor/models/photo_preset.dart';
import 'result_actions.dart';
import 'result_info_card.dart';

/// Pencil "12. PDF Preview" 에서 영감을 받은 **모달 시트**.
///
/// - 별도 라우트를 추가하지 않고 `showModalBottomSheet` 으로 띄운다 (router 수정 금지).
/// - PDF 생성이 완료된 `sheetJpgBytes` 를 인화지 프리뷰 박스로 표시한다.
/// - 하단 CTA: "PDF 저장하기" (이미 저장 완료된 경우 공유/열기 안내), "바로 인쇄" (v2 스텁).
class PdfPreviewSheet extends StatelessWidget {
  const PdfPreviewSheet({
    super.key,
    required this.sheetJpgBytes,
    required this.preset,
    required this.savedPdfPath,
  });

  final Uint8List? sheetJpgBytes;
  final PhotoPreset? preset;
  final String? savedPdfPath;

  static Future<void> show(
    BuildContext context, {
    required Uint8List? sheetJpgBytes,
    required PhotoPreset? preset,
    required String? savedPdfPath,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfacePrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      builder: (ctx) => PdfPreviewSheet(
        sheetJpgBytes: sheetJpgBytes,
        preset: preset,
        savedPdfPath: savedPdfPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: media.viewInsets.bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: media.size.height * 0.9,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const Text(
                  'PDF 인쇄',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.foregroundPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '4×6 인화지 레이아웃',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.foregroundSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                _PaperPreview(bytes: sheetJpgBytes),
                const SizedBox(height: AppSpacing.xl),
                ResultInfoCard(
                  preset: preset,
                  paperLabel: '4×6인치 (102×152mm)',
                ),
                const SizedBox(height: AppSpacing.lg),
                if (savedPdfPath != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Text(
                      '저장 위치: $savedPdfPath',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppColors.foregroundMuted,
                      ),
                    ),
                  ),
                // TODO(v2): Printing.layoutPdf() 연동.
                const SecondaryActionButton(
                  icon: Icons.print_outlined,
                  label: '바로 인쇄',
                  onPressed: null,
                  disabledHint: 'v2 에서 지원 예정',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PaperPreview extends StatelessWidget {
  const _PaperPreview({required this.bytes});
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 280,
        height: 380,
        decoration: BoxDecoration(
          color: AppColors.surfacePrimary,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: const Color(0xFFE5E5E5)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: bytes == null
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: Text(
                    '프리뷰를 준비 중이에요',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: AppColors.foregroundMuted,
                    ),
                  ),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Image.memory(bytes!, fit: BoxFit.contain),
              ),
      ),
    );
  }
}

/// 파일 존재 여부 확인용 헬퍼 (프리뷰 `bytes` 생성 전에 호출자가 사용).
Future<Uint8List?> readFileBytesSafe(String? path) async {
  if (path == null) return null;
  final file = File(path);
  if (!file.existsSync()) return null;
  return file.readAsBytes();
}
