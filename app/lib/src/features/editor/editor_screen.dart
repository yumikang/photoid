import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/tokens.dart';
import '../../services/api/models/api_error.dart';
import 'controllers/editor_controller.dart';
import 'models/edit_state.dart';
import 'models/editor_source.dart';
import 'widgets/angle_warning_banner.dart';
import 'widgets/crop_adjuster.dart';
import 'widgets/preset_selector.dart';
import 'widgets/processing_indicator.dart';
import 'widgets/retouch_level_selector.dart';

/// 편집 화면. Pencil "4. Editing" 디자인 반영.
///
/// 레이아웃(상→하):
///   1. navBar — 뒤로가기 + "편집" 타이틀
///   2. previewArea — AI 합성 결과 미리보기 (rounded 16)
///   3. colorSection — "배경 색상" 라벨 + 5개 원형 스와치
///   4. adjustRow — 줌 아웃 / 힌트 / 줌 인
///   5. btnSection — 저장하기(primary) / PDF 인쇄 레이아웃(secondary)
///
/// 상태/비즈니스 로직은 그대로 유지 (Riverpod `editorControllerProvider`).
class EditorScreen extends ConsumerStatefulWidget {
  final EditorSource source;
  const EditorScreen({super.key, required this.source});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  bool _kickedOff = false;
  bool _navigatedToResult = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_kickedOff) {
      _kickedOff = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // spec_select 에서 전달된 preset 으로 초기화.
        ref
            .read(editorControllerProvider.notifier)
            .preparePortraitForPrint(
              widget.source.file,
              preset: widget.source.preset,
            );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorControllerProvider);
    final controller = ref.read(editorControllerProvider.notifier);

    // 저장 성공 → /result 이동. 한 번만 실행.
    if (state.status == EditStatus.saved &&
        state.savedPath != null &&
        !_navigatedToResult) {
      _navigatedToResult = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.go(
          '/result',
          extra: {'savedPath': state.savedPath, 'preset': widget.source.preset},
        );
      });
    }

    // Pencil의 4번 화면은 dark surface를 사용하지만 기존 Flutter 앱은
    // Material 3 light scheme이므로 기본 Scaffold 배경 유지.
    // Pencil 구조(navBar + contentWrap)만 반영.
    return Scaffold(
      backgroundColor: AppColors.surfacePrimary,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _EditNavBar(
                  title: state.preset.label,
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/'),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 측면 각도 경고 배너 — 프리뷰 상단에 고정.
                        // !proceedDespiteWarning && angleWarning 있을 때만 노출.
                        if (state.angleWarning != null &&
                            !state.proceedDespiteWarning)
                          AngleWarningBanner(
                            result: state.angleWarning!,
                            onProceed: controller.proceedAnyway,
                            onReselect: () => _handleReselect(context),
                            onRetake: widget.source.isFromCamera
                                ? () => _handleRetake(context)
                                : null,
                          ),
                        _PreviewCard(state: state),
                        const SizedBox(height: 24),
                        _ColorSection(
                          current: state.bgColor,
                          onChanged: state.composedPng == null
                              ? null
                              : controller.changeBackground,
                        ),
                        const SizedBox(height: 24),
                        _RetouchSection(
                          current: state.retouchLevel,
                          // 처리 중에는 비활성 — 중복 요청 방지.
                          onChanged: state.isBusy
                              ? null
                              : controller.changeRetouchLevel,
                        ),
                        const SizedBox(height: 24),
                        _AdjustRow(
                          onZoomOut: state.composedPng == null
                              ? null
                              : () => _applyZoom(state, controller, -0.1),
                          onZoomIn: state.composedPng == null
                              ? null
                              : () => _applyZoom(state, controller, 0.1),
                          onTapHint: state.composedPng == null
                              ? null
                              : () => _showAdjustSheet(context, controller),
                        ),
                        const SizedBox(height: 16),
                        _PresetRow(
                          presetLabel: state.preset.label,
                          onTap: () => _showPresetSheet(context, controller),
                        ),
                        const SizedBox(height: 24),
                        _ErrorBanner(
                          error: state.error,
                          onRetry: controller.retry,
                        ),
                      ],
                    ),
                  ),
                ),
                _BottomActions(
                  saveEnabled: state.composedPng != null,
                  onSave: controller.save,
                  onPrintLayout: state.composedPng == null
                      ? null
                      : () => _showAdjustSheet(context, controller),
                ),
              ],
            ),
            if (state.isBusy)
              ProcessingIndicator(
                message: switch (state.status) {
                  EditStatus.uploading => '업로드 중...',
                  EditStatus.processing => 'AI 보정 중...',
                  EditStatus.saving => '저장 중...',
                  _ => '처리 중...',
                },
              ),
          ],
        ),
      ),
    );
  }

  void _applyZoom(EditState s, EditorController c, double delta) {
    final next = (s.scale + delta).clamp(0.5, 2.0);
    c.updateAdjustment(offsetX: s.offsetX, offsetY: s.offsetY, scale: next);
  }

  /// 각도 경고에서 "다시 선택" 탭 처리.
  /// - 이전 화면(spec_select 또는 gallery)로 back. pop 불가능한 엣지는
  ///   spec-select로 대체 이동. 컨트롤러 상태도 리셋해 잔여 경고 제거.
  void _handleReselect(BuildContext context) {
    ref.read(editorControllerProvider.notifier).clearAngleWarning();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/spec-select');
    }
  }

  /// 각도 경고에서 "다시 촬영" 탭 처리 (카메라 진입 시에만 노출).
  void _handleRetake(BuildContext context) {
    ref.read(editorControllerProvider.notifier).clearAngleWarning();
    context.go('/camera', extra: widget.source.preset);
  }

  void _showPresetSheet(BuildContext context, EditorController c) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => PresetSelector(
        current: ref.read(editorControllerProvider).preset,
        onSelected: (p) {
          c.changePreset(p);
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _showAdjustSheet(BuildContext context, EditorController c) {
    final s = ref.read(editorControllerProvider);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => CropAdjuster(
        offsetX: s.offsetX,
        offsetY: s.offsetY,
        scale: s.scale,
        onChanged: c.updateAdjustment,
      ),
    );
  }
}

// ───────────────────────────── Sub-widgets ─────────────────────────────

class _EditNavBar extends StatelessWidget {
  const _EditNavBar({required this.title, required this.onBack});
  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: '뒤로',
            icon: const Icon(
              LucideIcons.chevronLeft,
              color: AppColors.foregroundPrimary,
            ),
            onPressed: onBack,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.foregroundPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.state});
  final EditState state;

  @override
  Widget build(BuildContext context) {
    final bytes = state.composedPng;
    final preset = state.preset;

    // Pencil: height 340, cornerRadius 16, 샘플 배경 `#B3D9FF`.
    return AspectRatio(
      aspectRatio: preset.aspectRatio,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceSecondary,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: Colors.black12),
        ),
        clipBehavior: Clip.antiAlias,
        child: bytes != null
            ? Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true)
            : state.sourceFile != null
                ? Opacity(
                    opacity: 0.4,
                    child: Image.file(state.sourceFile!, fit: BoxFit.cover),
                  )
                : const Center(
                    child: Text(
                      '이미지를 선택해주세요',
                      style: TextStyle(
                        color: AppColors.foregroundSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ),
      ),
    );
  }
}

class _ColorSection extends StatelessWidget {
  const _ColorSection({required this.current, required this.onChanged});
  final BackgroundColor current;
  final ValueChanged<BackgroundColor>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '배경 색상',
          style: TextStyle(
            color: AppColors.foregroundSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: BackgroundColor.values
              .map(
                (bg) => _ColorSwatch(
                  bg: bg,
                  selected: bg == current,
                  onTap: onChanged == null ? null : () => onChanged!(bg),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _RetouchSection extends StatelessWidget {
  const _RetouchSection({required this.current, required this.onChanged});
  final RetouchLevel current;
  final ValueChanged<RetouchLevel>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Text(
              'AI 보정',
              style: TextStyle(
                color: AppColors.foregroundSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(width: 8),
            // 이목구비는 서버 프롬프트가 항상 보존한다는 점을 명시.
            Text(
              '이목구비는 유지돼요',
              style: TextStyle(
                color: AppColors.foregroundMuted,
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: RetouchLevelSelector(
            current: current,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.bg,
    required this.selected,
    required this.onTap,
  });

  final BackgroundColor bg;
  final bool selected;
  final VoidCallback? onTap;

  Color _parse(String hex) {
    final h = hex.replaceFirst('#', '');
    return Color(int.parse('FF$h', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    // Pencil: ellipse 36x36, selected 시 2px accent-primary outside stroke + 체크.
    return Semantics(
      label: '배경색 ${bg.label}',
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? AppColors.accentPrimary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _parse(bg.hex),
              shape: BoxShape.circle,
              border: bg == BackgroundColor.white
                  // 흰색 스와치 경계용 라이트 그레이 — 토큰 대응 없어 유지.
                  ? Border.all(color: const Color(0xFFCCCCCC))
                  : null,
            ),
            child: selected
                ? const Icon(
                    LucideIcons.check,
                    color: AppColors.accentPrimary,
                    size: 18,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _AdjustRow extends StatelessWidget {
  const _AdjustRow({
    required this.onZoomOut,
    required this.onZoomIn,
    required this.onTapHint,
  });

  final VoidCallback? onZoomOut;
  final VoidCallback? onZoomIn;
  final VoidCallback? onTapHint;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _ZoomButton(icon: LucideIcons.minus, onTap: onZoomOut, label: '축소'),
        const SizedBox(width: 20),
        InkWell(
          onTap: onTapHint,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              '드래그하여 위치 조정',
              style: TextStyle(
                color: AppColors.foregroundSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ),
        const SizedBox(width: 20),
        _ZoomButton(icon: LucideIcons.plus, onTap: onZoomIn, label: '확대'),
      ],
    );
  }
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.icon,
    required this.onTap,
    required this.label,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: onTap == null
                // 비활성 회색 — 토큰 대응 없어 유지.
                ? const Color(0xFFE0E0E0)
                : AppColors.surfaceInverse,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: AppColors.foregroundInverse, size: 20),
        ),
      ),
    );
  }
}

class _PresetRow extends StatelessWidget {
  const _PresetRow({required this.presetLabel, required this.onTap});
  final String presetLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceSecondary,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            const Icon(
              LucideIcons.proportions,
              color: AppColors.foregroundSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                presetLabel,
                style: const TextStyle(
                  color: AppColors.foregroundPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              color: AppColors.foregroundSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomActions extends StatelessWidget {
  const _BottomActions({
    required this.saveEnabled,
    required this.onSave,
    required this.onPrintLayout,
  });

  final bool saveEnabled;
  final VoidCallback onSave;
  final VoidCallback? onPrintLayout;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfacePrimary,
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 52,
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accentPrimary,
                // 비활성 배경 라이트 그레이 — 토큰 대응 없어 유지.
                disabledBackgroundColor: const Color(0xFFCCCCCC),
                foregroundColor: AppColors.foregroundInverse,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: saveEnabled ? onSave : null,
              child: const Text('저장하기'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 52,
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                // 아웃라인 컬러 라이트 그레이 — 토큰 대응 없어 유지.
                side: const BorderSide(color: Color(0xFFCCCCCC), width: 1.5),
                foregroundColor: AppColors.foregroundSecondary,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onPressed: onPrintLayout,
              child: const Text('PDF 인쇄 레이아웃'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final ApiError? error;
  final VoidCallback onRetry;
  const _ErrorBanner({required this.error, required this.onRetry});

  String _msg(ApiError e) => switch (e.code) {
    ApiErrorCode.faceNotFound => '얼굴이 보이지 않아요. 다른 사진을 선택해주세요.',
    ApiErrorCode.multipleFaces => '혼자 나온 사진을 선택해주세요.',
    ApiErrorCode.quotaExceeded => '오늘 할당량을 초과했어요. 잠시 후 다시 시도해주세요.',
    ApiErrorCode.network => '네트워크 연결을 확인해주세요.',
    ApiErrorCode.timeout => '처리 시간이 초과되었어요. 다시 시도해주세요.',
    ApiErrorCode.payloadTooLarge => '이미지 용량이 너무 큽니다.',
    ApiErrorCode.invalidImage => '지원하지 않는 이미지 형식입니다.',
    _ => e.message,
  };

  @override
  Widget build(BuildContext context) {
    final e = error;
    if (e == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline),
          const SizedBox(width: 8),
          Expanded(child: Text(_msg(e))),
          TextButton(onPressed: onRetry, child: const Text('재시도')),
        ],
      ),
    );
  }
}
