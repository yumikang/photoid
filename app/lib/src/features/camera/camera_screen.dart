import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/tokens.dart';
import '../../core/image/exif_utils.dart';
import '../../core/image/quality_utils.dart';
import '../../core/image/resize_utils.dart';
import '../editor/models/editor_source.dart';
import '../editor/models/photo_preset.dart';
import 'controllers/camera_controller.dart';
import 'models/capture_quality.dart';
import 'widgets/capture_button.dart';
import 'widgets/guide_overlay.dart';
import 'widgets/top_hints.dart';

/// 촬영 화면. Pencil "3. Camera" 디자인 반영.
///
/// - surface-inverse(#1A1A1A) 배경
/// - 상단 navHeader: 뒤로가기 + "촬영" 타이틀
/// - 중앙 viewfinder: 카메라 프리뷰 + face oval + spec badge
/// - 하단 bottomBar: 갤러리 · 셔터 · 전/후면 전환
///
/// 로직(`_onCapturePressed`, `_processCapture` 등)은 변경하지 않고
/// 레이아웃만 Pencil 스펙에 맞추었다.
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key, required this.preset});

  /// spec_select 에서 선택된 규격. editor 로 그대로 전달.
  final PhotoPreset preset;

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with WidgetsBindingObserver {
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 첫 프레임 후 초기화 — build cycle 밖으로 이동시켜 provider mutation 금지 규칙 준수.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(cameraNotifierProvider.notifier).initialize();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(cameraNotifierProvider.notifier);
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      notifier.onPause();
    } else if (state == AppLifecycleState.resumed) {
      notifier.onResume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cameraNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.surfaceInverse,
      extendBodyBehindAppBar: true,
      body: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            _NavHeader(
              preset: widget.preset,
              flashMode: state.flashMode,
              onBack: () => Navigator.of(context).maybePop(),
              onFlashTap: state.isReady
                  ? () =>
                        ref.read(cameraNotifierProvider.notifier).cycleFlash()
                  : null,
            ),
            Expanded(child: _buildViewfinder(context, state)),
            _BottomBar(
              capturing: _capturing,
              captureEnabled: state.isReady && !_capturing,
              onCapture: _onCapturePressed,
              onGallery: _capturing ? null : _openGallery,
              onSwitch: _capturing
                  ? null
                  : () =>
                        ref.read(cameraNotifierProvider.notifier).toggleLens(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewfinder(BuildContext context, CameraState state) {
    if (state.status == CameraStatus.permissionDenied) {
      return const _CenteredMessage(
        icon: LucideIcons.cameraOff,
        message: '카메라 권한이 필요합니다.\n설정에서 권한을 허용해 주세요.',
      );
    }
    if (state.status == CameraStatus.error) {
      return _CenteredMessage(
        icon: LucideIcons.circleAlert,
        message: '카메라를 열 수 없어요\n${state.errorMessage ?? ''}',
      );
    }
    final controller = state.controller;
    if (!state.isReady || controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.foregroundInverse),
      );
    }

    // iOS stretch 버그 회피: AspectRatio에 1/aspectRatio 를 넣는다.
    // (camera 0.11+ 에서 aspectRatio = width/height 로 의미가 바뀜.)
    final preview = AspectRatio(
      aspectRatio: 1 / controller.value.aspectRatio,
      child: CameraPreview(controller),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: const Color(0xFF2A2A2A)),
        // 프리뷰를 viewfinder에 가득 채우되 비율은 유지 (센터 크롭 허용).
        Center(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: controller.value.previewSize?.height ?? 1,
              height: controller.value.previewSize?.width ?? 1,
              child: preview,
            ),
          ),
        ),
        GuideOverlay(isValid: state.validation.isValid),
        Positioned(
          top: 12,
          left: 0,
          right: 0,
          child: TopHints(validation: state.validation),
        ),
        // Spec badge — 디자인상 viewfinder 하단 중앙 근처.
        Positioned(
          left: 0,
          right: 0,
          bottom: 24,
          child: Center(child: _SpecBadge(preset: widget.preset)),
        ),
        if (_capturing)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x66000000),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.foregroundInverse,
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _openGallery() {
    if (!mounted) return;
    // context.push는 Future<T?>를 반환하지만 결과를 대기하지 않는다 (뒤로 돌아올 때
    // 자동으로 현재 라우트가 복원됨).
    unawaited(context.push('/gallery', extra: widget.preset));
  }

  Future<void> _onCapturePressed() async {
    if (_capturing) return;
    setState(() => _capturing = true);
    final notifier = ref.read(cameraNotifierProvider.notifier);
    final state = ref.read(cameraNotifierProvider);
    final file = await notifier.capture();
    if (file == null || !mounted) {
      if (mounted) setState(() => _capturing = false);
      return;
    }

    // 20MP 이미지 UI isolate 디코딩은 OOM 위험 → compute로 분리.
    final processed = await compute<_CaptureInput, _CaptureOutput?>(
      _processCapture,
      _CaptureInput(
        path: file.path,
        mirror: state.isFrontCamera && Platform.isAndroid,
      ),
    );

    if (!mounted) return;
    setState(() => _capturing = false);

    if (processed == null) {
      _snack('사진 처리에 실패했어요. 다시 촬영해 주세요.');
      return;
    }

    final captured = CapturedPhoto(
      path: processed.outputPath,
      width: processed.width,
      height: processed.height,
      quality: processed.quality,
      isFrontCamera: state.isFrontCamera,
    );

    if (!captured.quality.isAcceptable) {
      _snack(_qualityMessage(captured.quality));
      // 재촬영을 유도. 라우팅은 하지 않는다.
      return;
    }

    if (!mounted) return;
    context.go(
      '/editor',
      extra: EditorSource.fromCapture(captured, widget.preset),
    );
  }

  String _qualityMessage(CaptureQuality q) {
    switch (q.warningKey) {
      case 'lighting_dark':
        return '조명이 어두워요. 밝은 곳에서 다시 촬영해 주세요.';
      case 'lighting_bright':
        return '조명이 너무 밝아요. 역광을 피해 주세요.';
      case 'blur_detected':
        return '흔들렸어요. 다시 촬영해 주세요.';
      default:
        return '다시 촬영해 주세요.';
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}

// ───────────────────────────── Sub-widgets ─────────────────────────────

class _NavHeader extends StatelessWidget {
  const _NavHeader({
    required this.preset,
    required this.flashMode,
    required this.onBack,
    required this.onFlashTap,
  });

  final PhotoPreset preset;
  final FlashMode flashMode;
  final VoidCallback onBack;
  final VoidCallback? onFlashTap;

  IconData _flashIcon(FlashMode mode) {
    switch (mode) {
      case FlashMode.off:
        return LucideIcons.zapOff;
      case FlashMode.auto:
        return LucideIcons.zap;
      case FlashMode.always:
        return LucideIcons.zap;
      case FlashMode.torch:
        return LucideIcons.flashlight;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          IconButton(
            tooltip: '뒤로',
            icon: const Icon(
              LucideIcons.chevronLeft,
              color: AppColors.foregroundInverse,
            ),
            onPressed: onBack,
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Text(
              '촬영',
              style: TextStyle(
                color: AppColors.foregroundInverse,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: '플래시',
            icon: Icon(
              _flashIcon(flashMode),
              color: AppColors.foregroundInverse,
            ),
            onPressed: onFlashTap,
          ),
        ],
      ),
    );
  }
}

class _SpecBadge extends StatelessWidget {
  const _SpecBadge({required this.preset});
  final PhotoPreset preset;

  @override
  Widget build(BuildContext context) {
    // Pencil spec: pill, #00000066, 6px/16px 패딩, 13pt 500.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        '${preset.label.split(' (').first} ${preset.mmW}×${preset.mmH}mm',
        style: const TextStyle(
          // 반투명 foreground-inverse — 토큰 직접 대응 없어 유지.
          color: Color(0xDDFFFFFF),
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.capturing,
    required this.captureEnabled,
    required this.onCapture,
    required this.onGallery,
    required this.onSwitch,
  });

  final bool capturing;
  final bool captureEnabled;
  final VoidCallback onCapture;
  final VoidCallback? onGallery;
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return Container(
      height: 120 + bottomPadding,
      padding: EdgeInsets.fromLTRB(40, 0, 40, 20 + bottomPadding),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _SquareIconButton(
            icon: LucideIcons.image,
            semanticsLabel: '갤러리에서 사진 선택',
            onTap: onGallery,
          ),
          CaptureButton(enabled: captureEnabled, onPressed: onCapture),
          _RoundIconButton(
            icon: LucideIcons.switchCamera,
            semanticsLabel: '전면/후면 전환',
            onTap: onSwitch,
          ),
        ],
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.icon,
    required this.semanticsLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticsLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticsLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF333333),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: const Color(0xCCFFFFFF), size: 22),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.semanticsLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticsLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semanticsLabel,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: Color(0xFF333333),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xCCFFFFFF), size: 22),
        ),
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white70, size: 56),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

// --- compute()에 넘기는 페이로드 (반드시 top-level, SendPort safe). ---

class _CaptureInput {
  const _CaptureInput({required this.path, required this.mirror});
  final String path;
  final bool mirror;
}

class _CaptureOutput {
  const _CaptureOutput({
    required this.outputPath,
    required this.width,
    required this.height,
    required this.quality,
  });
  final String outputPath;
  final int width;
  final int height;
  final CaptureQuality quality;
}

Future<_CaptureOutput?> _processCapture(_CaptureInput input) async {
  final raw = await File(input.path).readAsBytes();

  // 1) EXIF orientation을 픽셀에 bake — Gemini 업로드 전 필수.
  var decoded = bakeOrientationFromBytes(raw);
  if (decoded == null) return null;

  // 2) 전면 카메라 일부 Android 기기 거울반사 보정.
  if (input.mirror) decoded = flipHorizontal(decoded);

  // 3) 품질 점수 (리사이즈 전 원본 해상도에서 계산해야 의미 있음).
  //    단, 20MP 전체 Laplacian은 너무 느림 → 1/4 축소 후 측정.
  final metricImg = img.copyResize(
    decoded,
    width: decoded.width ~/ 4,
    interpolation: img.Interpolation.linear,
  );
  final sharpness = laplacianVariance(metricImg);

  // 4) 1024px 리사이즈 + JPEG q85 인코딩.
  final resized = resizeLongestEdge(decoded, maxEdge: 1024);
  final jpeg = encodeJpegQ85(resized);

  // 5) Y-plane 대용으로 JPEG 디코드 후 grayscale 평균.
  final decodedResized = img.grayscale(resized);
  var sum = 0;
  var count = 0;
  for (var y = 0; y < decodedResized.height; y += 4) {
    for (var x = 0; x < decodedResized.width; x += 4) {
      sum += decodedResized.getPixel(x, y).luminance.toInt();
      count++;
    }
  }
  final luminance = count == 0 ? 0.0 : sum / count;

  // 6) 결과 파일 (임시 경로). 실제 앱 문서 디렉토리 저장은 Wave 3 결정.
  final outPath = '${input.path}.processed.jpg';
  await File(outPath).writeAsBytes(jpeg, flush: true);

  return _CaptureOutput(
    outputPath: outPath,
    width: resized.width,
    height: resized.height,
    quality: CaptureQuality(luminance: luminance.toDouble(), sharpness: sharpness),
  );
}
