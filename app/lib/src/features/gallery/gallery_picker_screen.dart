import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../editor/models/editor_source.dart';
import '../editor/models/photo_preset.dart';
import 'controllers/gallery_controller.dart';

/// 갤러리 선택 엔트리 화면. 초기 진입 시 즉시 picker를 띄운다.
/// picker가 닫히면 결과 유무에 따라 `/editor`로 이동하거나 뒤로간다.
class GalleryPickerScreen extends ConsumerStatefulWidget {
  const GalleryPickerScreen({super.key, required this.preset});

  /// spec_select 에서 선택된 규격. editor 로 그대로 전달.
  final PhotoPreset preset;

  @override
  ConsumerState<GalleryPickerScreen> createState() =>
      _GalleryPickerScreenState();
}

class _GalleryPickerScreenState extends ConsumerState<GalleryPickerScreen> {
  bool _launched = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_launched) {
      _launched = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openPicker());
    }
  }

  Future<void> _openPicker() async {
    final controller = ref.read(galleryControllerProvider);
    final result = await controller.pickSingleImage(context);

    if (!mounted) return;

    if (result == null) {
      // 사용자가 취소했거나 권한 거부. 이전 화면으로.
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
      return;
    }

    // 편집 화면으로 sealed EditorSource 형태로 넘긴다.
    context.go(
      '/editor',
      extra: EditorSource.fromFile(result.file, widget.preset),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
