import 'package:flutter/material.dart';

// TODO(T): tokens.dart 완성되면 AppColors 로 치환.
const _accentPrimary = Color(0xFF0066FF);
const _foregroundPrimary = Color(0xFF1A1A1A);
const _foregroundSecondary = Color(0xFF666666);
const _surfacePrimary = Color(0xFFFFFFFF);

/// Home / Spec Selection 에서 공용으로 쓰는 하단 탭바.
///
/// Pencil 디자인 ref `R4l2E` 의 tabBar 를 Material 3 NavigationBar 로 매핑한다.
/// Material 3 의 NavigationBar 가 BottomNavigationBar 대신 권장되며 M3 테마 및
/// 접근성 (Semantics) 통합이 더 자연스럽다.
/// ref. https://api.flutter.dev/flutter/material/NavigationBar-class.html
class HomeBottomTabBar extends StatelessWidget {
  const HomeBottomTabBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  /// 0 = 홈, 1 = 갤러리, 2 = 설정.
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _surfacePrimary,
        border: Border(
          top: BorderSide(color: Color(0x14000000)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: _surfacePrimary,
            indicatorColor: _accentPrimary,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? _accentPrimary : _foregroundSecondary,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 22,
                color: selected ? Colors.white : _foregroundSecondary,
              );
            }),
          ),
          child: NavigationBar(
            height: 64,
            selectedIndex: currentIndex,
            onDestinationSelected: onTap,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined, color: _foregroundSecondary),
                selectedIcon: Icon(Icons.home, color: Colors.white),
                label: '홈',
                tooltip: '홈 화면으로 이동',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.photo_library_outlined,
                  color: _foregroundSecondary,
                ),
                selectedIcon: Icon(Icons.photo_library, color: Colors.white),
                label: '갤러리',
                tooltip: '갤러리 열기',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.settings_outlined,
                  color: _foregroundSecondary,
                ),
                selectedIcon: Icon(Icons.settings, color: Colors.white),
                label: '설정',
                tooltip: '설정 열기',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 공용 상수 (다른 화면에서도 재사용 가능).
class HomeDesignTokens {
  HomeDesignTokens._();

  static const accentPrimary = _accentPrimary;
  static const foregroundPrimary = _foregroundPrimary;
  static const foregroundSecondary = _foregroundSecondary;
  static const foregroundMuted = Color(0xFF999999);
  static const surfacePrimary = _surfacePrimary;
  static const surfaceSecondary = Color(0xFFF7F7F7);
}
