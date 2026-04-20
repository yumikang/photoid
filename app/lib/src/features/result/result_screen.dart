import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/tokens.dart';
import '../editor/models/photo_preset.dart';
import '../editor/services/pdf_layout_service.dart';
import '../editor/services/print_sheet_service.dart';
import 'widgets/pdf_preview_sheet.dart';
import 'widgets/result_actions.dart';
import 'widgets/result_info_card.dart';
import 'widgets/result_preview_card.dart';

/// 편집 완료 사진 미리보기 + 인화 시트/PDF 저장. (Pencil `6. Result`)
///
/// 라우트 `extra` 로 다음 중 하나를 받는다:
///   1. `{ 'savedPath': String, 'preset': PhotoPreset }`  — 편집기에서 전달
///   2. String — 하위 호환 (경로만 전달된 레거시 진입점)
class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    this.savedPath,
    this.preset,
    PrintSheetService? printSheetService,
    this.pdfLayoutService,
    ResultFileWriter? fileWriter,
    this.clock,
  })  : printSheetService = printSheetService ?? const PrintSheetService(),
        fileWriter = fileWriter ?? const ResultFileWriter();

  final String? savedPath;
  final PhotoPreset? preset;

  /// 테스트에서 교체 가능한 의존성 (프로덕션에서는 기본값 사용).
  final PrintSheetService printSheetService;
  final PdfLayoutService? pdfLayoutService;
  final ResultFileWriter fileWriter;
  final DateTime Function()? clock;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _savingPdf = false;
  bool _savingJpg = false;
  String? _errorMessage;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  Widget build(BuildContext context) {
    final state = GoRouterState.of(context);
    final extra = state.extra;

    // ── state.extra 파싱 (기존 로직 그대로 유지) ───────────────────────────
    String? path = widget.savedPath;
    PhotoPreset? preset = widget.preset;

    if (extra is Map) {
      final maybePath = extra['savedPath'];
      if (maybePath is String) path ??= maybePath;
      final maybePreset = extra['preset'];
      if (maybePreset is PhotoPreset) preset ??= maybePreset;
    } else if (extra is String) {
      path ??= extra;
    }

    final specLabel = preset == null
        ? null
        : '${preset.label} · ${preset.mmW}×${preset.mmH}mm · ${preset.dpi}DPI';

    final canSave = path != null && preset != null;
    final anySaving = _savingJpg || _savingPdf;

    return Scaffold(
      backgroundColor: AppColors.surfacePrimary,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header (chevron-left + "완성") ──────────────────────────
            SizedBox(
              height: 52,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: Row(
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        size: 28,
                        color: AppColors.foregroundPrimary,
                      ),
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go('/'),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Text(
                      '완성',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.foregroundPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Content ─────────────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.xl,
                ),
                child: Column(
                  children: [
                    const ResultSuccessBadge(),
                    const SizedBox(height: AppSpacing.lg),
                    ResultPreviewCard(path: path, specLabel: specLabel),
                    const SizedBox(height: AppSpacing.lg),
                    ResultInfoCard(preset: preset),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      ResultErrorBanner(
                        message: _errorMessage!,
                        onDismiss: () =>
                            setState(() => _errorMessage = null),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),

                    // ── Primary CTA: JPG 시트 저장 ────────────────────
                    //
                    // 인화소 업로드용 JPG 가 핵심 산출물이므로 최상위 CTA.
                    // (PDF 는 보조 공유용, "바로 인쇄" 는 v2 스텁)
                    PrimaryActionButton(
                      icon: Icons.image_outlined,
                      label: 'JPG 시트 저장',
                      busy: _savingJpg,
                      onPressed: (!canSave || anySaving)
                          ? null
                          : () => _saveJpg(
                                path: path!,
                                preset: preset!,
                              ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── Secondary: PDF 저장 ─────────────────────────
                    SecondaryActionButton(
                      icon: Icons.picture_as_pdf_outlined,
                      label: 'PDF 저장하기',
                      onPressed: (!canSave || anySaving)
                          ? null
                          : () => _savePdf(
                                path: path!,
                                preset: preset!,
                              ),
                      busy: _savingPdf,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── Secondary: 바로 인쇄 (v2 스텁) ────────────────
                    const SecondaryActionButton(
                      icon: Icons.print_outlined,
                      label: '바로 인쇄',
                      onPressed: null,
                      disabledHint: 'v2 에서 지원 예정',
                      // TODO(v2): Printing.layoutPdf(onLayout: ...) 연동.
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── Tertiary: 새 사진 만들기 ─────────────────────
                    _NewPhotoLink(
                      onPressed: () => context.go('/'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── JPG 저장 (신규, 핵심 산출물) ────────────────────────────────────────
  //
  // 1. PrintSheetService.buildJpgLayout → 인화 시트 JPG
  // 2. Documents 경로에 `photoid_sheet_{presetKey}_{ts}.jpg` 로 저장
  // 3. 성공 → SnackBar 에 저장 경로 표시
  // 4. 실패 → inline ResultErrorBanner + SnackBar (PDF 경로와 동일 패턴)
  Future<void> _saveJpg({
    required String path,
    required PhotoPreset preset,
  }) async {
    setState(() {
      _savingJpg = true;
      _errorMessage = null;
    });
    try {
      final source = await widget.fileWriter.readBytes(path);
      final sheet = await widget.printSheetService.buildJpgLayout(
        imageBytes: source,
        preset: preset,
      );
      final dir = await widget.fileWriter.documentsDirectory();
      final ts = _now().millisecondsSinceEpoch;
      final filename = 'photoid_sheet_${preset.key}_$ts.jpg';
      final savedPath = '${dir.path}/$filename';
      await widget.fileWriter.writeBytes(savedPath, sheet);
      if (!mounted) return;
      _showMessage('JPG 시트를 저장했어요: $savedPath');
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'JPG 저장 실패: $e');
      _showMessage('JPG 저장 실패: $e');
    } finally {
      if (mounted) setState(() => _savingJpg = false);
    }
  }

  // ── PDF 저장 (기존 동작 유지) ───────────────────────────────────────────
  //
  // 1. PrintSheetService.buildJpgLayout → sheet JPG (내부 프리뷰용)
  // 2. PdfLayoutService.buildPrintSheetPdf → PDF 바이트
  // 3. Documents 경로에 저장
  // 4. 성공 시 SnackBar + PDF Preview 모달 표시
  // 5. 실패 시 inline ResultErrorBanner + SnackBar
  Future<void> _savePdf({
    required String path,
    required PhotoPreset preset,
  }) async {
    setState(() {
      _savingPdf = true;
      _errorMessage = null;
    });
    try {
      final source = await widget.fileWriter.readBytes(path);
      final sheet = await widget.printSheetService.buildJpgLayout(
        imageBytes: source,
        preset: preset,
      );
      final pdfLayoutService = widget.pdfLayoutService ?? PdfLayoutService();
      final pdf = await pdfLayoutService.buildPrintSheetPdf(
        sheetImage: sheet,
        preset: preset,
      );
      final dir = await widget.fileWriter.documentsDirectory();
      final filename =
          'photoid_sheet_${preset.key}_${_now().millisecondsSinceEpoch}.pdf';
      final savedPath = '${dir.path}/$filename';
      await widget.fileWriter.writeBytes(savedPath, pdf);
      if (!mounted) return;
      _showMessage('PDF를 저장했어요: $savedPath');
      await _showPdfPreview(
        sheetBytes: sheet,
        preset: preset,
        pdfPath: savedPath,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'PDF 저장 실패: $e');
      _showMessage('PDF 저장 실패: $e');
    } finally {
      if (mounted) setState(() => _savingPdf = false);
    }
  }

  Future<void> _showPdfPreview({
    required Uint8List sheetBytes,
    required PhotoPreset preset,
    required String pdfPath,
  }) async {
    await PdfPreviewSheet.show(
      context,
      sheetJpgBytes: sheetBytes,
      preset: preset,
      savedPdfPath: pdfPath,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

/// 파일 I/O + 경로 획득을 한 곳에 모은 얇은 래퍼.
///
/// 프로덕션에서는 `dart:io` / `path_provider` 를 그대로 호출한다.
/// Widget 테스트에서는 하위 클래스를 주입해 디스크 접근 없이 검증할 수 있다.
/// (mocktail 도입을 피하기 위한 의도적으로 좁은 인터페이스.)
class ResultFileWriter {
  const ResultFileWriter();

  Future<Uint8List> readBytes(String path) => File(path).readAsBytes();

  Future<void> writeBytes(String path, Uint8List bytes) async {
    await File(path).writeAsBytes(bytes, flush: true);
  }

  Future<Directory> documentsDirectory() => getApplicationDocumentsDirectory();
}

/// Pencil `New Photo Link` — 카메라 아이콘 + "새 사진 만들기" (accent).
class _NewPhotoLink extends StatelessWidget {
  const _NewPhotoLink({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      width: double.infinity,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(
          Icons.photo_camera_outlined,
          size: 16,
          color: AppColors.accentPrimary,
        ),
        label: const Text(
          '새 사진 만들기',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.accentPrimary,
          ),
        ),
      ),
    );
  }
}
