import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import 'widgets/home_tab_bar.dart';
import 'widgets/recent_edit_card.dart';

/// EditHistoryDao.listActive() 를 한 번 읽어 최근 편집 목록 제공.
///
/// 스트림(watchActive)이 아니라 Future 로 가는 이유:
/// Home 화면 첫 렌더에만 노출되는 "최근 편집" 섹션이므로 진입 시 1회 읽기만 해도
/// 디자인상의 3칸을 채우기에 충분하다. 새 편집이 끝나고 홈으로 돌아올 때는
/// Screen rebuild 가 일어나므로 자연스럽게 갱신된다.
final _recentEditsProvider = FutureProvider<List<EditHistoryData>>((ref) async {
  final dao = ref.watch(editHistoryDaoProvider);
  return dao.listActive();
});

/// PhotoID 홈. Pencil frame `993hc` ("1. Home") 대응.
///
/// 구조:
/// - heroSection: "PhotoID" 타이틀 + tagline
/// - ctaBtn: 파란 pill 버튼 → /spec-select
/// - recentSection: 최근 편집 3개 카드
/// - bottomNavigationBar: HomeBottomTabBar
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final recentsAsync = ref.watch(_recentEditsProvider);

    return Scaffold(
      backgroundColor: HomeDesignTokens.surfacePrimary,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _HeroSection(),
              const SizedBox(height: 28),
              _CtaButton(onTap: () => context.go('/spec-select')),
              const SizedBox(height: 28),
              _RecentSection(
                recentsAsync: recentsAsync,
                onRetry: () => ref.invalidate(_recentEditsProvider),
              ),
              const SizedBox(height: 12),
              // 로그인 진입점. 디자인에는 별도 버튼이 없으나 기존 라우팅 흐름
              // (go('/auth')) 을 보존하기 위해 카드 영역 아래에 subtle TextButton
              // 으로 유지한다.
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.go('/auth'),
                  child: const Text(
                    '로그인',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: HomeDesignTokens.foregroundSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: HomeBottomTabBar(
        currentIndex: _tabIndex,
        onTap: (i) {
          setState(() => _tabIndex = i);
          // 현재는 홈 내부에서 탭만 시각적으로 전환. 갤러리/설정 라우트는
          // 인증·진입 요구사항이 달라 다른 에이전트 화면과 통합 후 연결한다.
          // (디자인상 tabBar 는 home/spec 에 공통으로 존재한다.)
        },
      ),
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PhotoID',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: HomeDesignTokens.foregroundPrimary,
            height: 1.1,
          ),
        ),
        SizedBox(height: 8),
        Text(
          'AI 증명사진, 3초 완성',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: HomeDesignTokens.foregroundSecondary,
          ),
        ),
      ],
    );
  }
}

class _CtaButton extends StatelessWidget {
  const _CtaButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '새 사진 만들기',
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: FilledButton.icon(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: HomeDesignTokens.accentPrimary,
            foregroundColor: Colors.white,
            shape: const StadiumBorder(),
            textStyle: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          icon: const Icon(Icons.camera_alt_outlined, size: 20),
          label: const Text('새 사진 만들기'),
        ),
      ),
    );
  }
}

class _RecentSection extends StatelessWidget {
  const _RecentSection({
    required this.recentsAsync,
    required this.onRetry,
  });

  final AsyncValue<List<EditHistoryData>> recentsAsync;
  final VoidCallback onRetry;

  // 디자인 card1/card2/card3 에 대응하는 배경 틴트.
  static const _tints = [
    Color(0xFFE8E8E8),
    Color(0xFFE0E4EA),
    Color(0xFFE4E0E8),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '최근 편집',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: HomeDesignTokens.foregroundPrimary,
          ),
        ),
        const SizedBox(height: 14),
        recentsAsync.when(
          data: (rows) => _buildCardRow(rows),
          loading: () => _buildSkeletonRow(),
          error: (_, __) => _buildEmptyState(
            message: '최근 편집을 불러오지 못했습니다',
            actionLabel: '다시 시도',
            onAction: onRetry,
          ),
        ),
      ],
    );
  }

  Widget _buildCardRow(List<EditHistoryData> rows) {
    if (rows.isEmpty) {
      return _buildEmptyState(
        message: '아직 편집한 사진이 없어요',
      );
    }
    final top = rows.take(3).toList();
    final children = <Widget>[];
    for (var i = 0; i < top.length; i++) {
      final e = top[i];
      children.add(
        Expanded(
          child: RecentEditCard(
            label: _labelFor(e.preset),
            date: _formatDate(e.createdAt),
            backgroundTint: _tints[i % _tints.length],
            thumbnailPath: e.thumbnailPath,
          ),
        ),
      );
      if (i != top.length - 1) {
        children.add(const SizedBox(width: 12));
      }
    }
    // 카드 수가 3개 미만이면 남은 자리를 투명 Expanded 로 채워 디자인의
    // 3-column 레이아웃을 유지한다.
    while (children.length < 5) {
      if (children.isNotEmpty) children.add(const SizedBox(width: 12));
      children.add(const Expanded(child: SizedBox.shrink()));
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildSkeletonRow() {
    final children = <Widget>[];
    for (var i = 0; i < 3; i++) {
      children.add(
        Expanded(
          child: Container(
            height: 180,
            decoration: BoxDecoration(
              color: HomeDesignTokens.surfaceSecondary,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      );
      if (i != 2) children.add(const SizedBox(width: 12));
    }
    return Row(children: children);
  }

  Widget _buildEmptyState({
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      width: double.infinity,
      height: 140,
      decoration: BoxDecoration(
        color: HomeDesignTokens.surfaceSecondary,
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.photo_outlined,
            size: 32,
            color: HomeDesignTokens.foregroundMuted,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: HomeDesignTokens.foregroundSecondary,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 4),
            TextButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ],
      ),
    );
  }

  String _labelFor(String presetKey) {
    switch (presetKey) {
      case 'kr_passport':
      case 'jp_passport':
        return '여권사진';
      case 'kr_id':
        return '주민등록증';
      case 'kr_half':
        return '반명함';
      case 'kr_businesscard':
      case 'jp_businesscard':
        return '명함사진';
      case 'jp_visa':
        return '비자사진';
      case 'jp_mynumber':
        return '마이넘버';
      case 'jp_resume':
        return '이력서사진';
      default:
        return '증명사진';
    }
  }

  String _formatDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.month)}.${two(dt.day)}';
  }
}
