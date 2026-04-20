import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_screen.dart';
import '../features/camera/camera_screen.dart';
import '../features/editor/editor_screen.dart';
import '../features/editor/models/editor_source.dart';
import '../features/editor/models/photo_preset.dart';
import '../features/gallery/gallery_picker_screen.dart';
import '../features/home/home_screen.dart';
import '../features/result/result_screen.dart';
import '../features/spec_select/spec_select_screen.dart';

/// 앱 라우트 테이블.
///
/// 주의:
/// - `/editor` 는 `state.extra` 로 `EditorSource` 를 받는다. `extra` 가 누락되면
///   (예: 직접 URL 진입, deep link, hot reload) `/spec-select` 로 redirect.
/// - `/camera`, `/gallery` 는 `state.extra` 로 `PhotoPreset` 을 받는다. 누락 시
///   규격 선택 화면으로 되돌려 보낸다.
///   go_router 14.x 기준 extra 는 Object? 이며 맹목 캐스팅은 TypeError →
///   pattern match 로 방어한다.
///   ref. https://pub.dev/packages/go_router
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const HomeScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (_, __) => const AuthScreen(),
      ),
      GoRoute(
        path: '/spec-select',
        builder: (_, __) => const SpecSelectScreen(),
      ),
      GoRoute(
        path: '/camera',
        redirect: (context, state) =>
            state.extra is PhotoPreset ? null : '/spec-select',
        builder: (context, state) {
          final preset = state.extra as PhotoPreset;
          return CameraScreen(preset: preset);
        },
      ),
      GoRoute(
        path: '/gallery',
        redirect: (context, state) =>
            state.extra is PhotoPreset ? null : '/spec-select',
        builder: (context, state) {
          final preset = state.extra as PhotoPreset;
          return GalleryPickerScreen(preset: preset);
        },
      ),
      GoRoute(
        path: '/editor',
        redirect: (context, state) {
          // extra 가 EditorSource 가 아니면 사진 선택부터 다시.
          return state.extra is EditorSource ? null : '/spec-select';
        },
        builder: (context, state) {
          final source = state.extra as EditorSource;
          return EditorScreen(source: source);
        },
      ),
      GoRoute(
        path: '/result',
        builder: (_, __) => const ResultScreen(),
      ),
    ],
  );
});
