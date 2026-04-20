import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/tokens.dart';
import 'controllers/auth_controller.dart';
import 'models/auth_failure.dart';
import 'models/auth_user.dart';
import 'services/auth_service.dart';
import 'widgets/auth_header.dart';
import 'widgets/legal_notice.dart';
import 'widgets/social_button.dart';

/// 로케일/플랫폼 분기 소셜 로그인 화면 (ADR-003, Pencil "8. Login").
///
/// - ko  : [카카오, Apple(iOS), Google]
/// - ja  : [LINE, Apple(iOS), Google]
/// - 그 외: [Apple(iOS), Google]
///
/// 상태기계/에러처리/성공 이동 로직은 [AuthController] 에 위임하며, 본 위젯은
/// **Pencil 디자인 시스템**에 따른 렌더링만 담당한다.
class AuthScreen extends ConsumerWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = Localizations.localeOf(context);
    final providers = ref
        .watch(authServiceProvider)
        .availableProviders(locale.languageCode);
    final state = ref.watch(authControllerProvider);

    // 에러 상태 → SnackBar 로 통지 (취소는 조용히 무시).
    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (next is AuthError && next.failure is! AuthCancelled) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(next.failure.message)));
      }
    });

    return Scaffold(
      backgroundColor: AppColors.surfacePrimary,
      body: SafeArea(
        child: Padding(
          // Pencil Content: padding(top 40, h 32, bottom 32)
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xxxl,
            40,
            AppSpacing.xxxl,
            AppSpacing.xxxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const AuthHeader(),
              const Spacer(),
              _ProviderList(providers: providers, state: state, ref: ref),
              const SizedBox(height: AppSpacing.xxxl),
              const LegalNotice(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderList extends StatelessWidget {
  const _ProviderList({
    required this.providers,
    required this.state,
    required this.ref,
  });

  final List<AuthProvider> providers;
  final AuthState state;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final localState = state;
    final AuthProvider? loadingProvider =
        localState is AuthLoading ? localState.provider : null;
    final isAnyLoading = loadingProvider != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < providers.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md), // Pencil gap 12
          SocialButton(
            provider: providers[i],
            isLoading: loadingProvider == providers[i],
            disabled: isAnyLoading,
            onPressed: () => ref
                .read(authControllerProvider.notifier)
                .signInWith(providers[i]),
          ),
        ],
      ],
    );
  }
}
