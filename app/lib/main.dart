import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_line_sdk/flutter_line_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
// kakao_flutter_sdk_user → auth → common 으로 KakaoSdk 가 re-export 된다.
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';

import 'src/app/router.dart';
import 'src/app/theme.dart';
import 'src/core/auth/device_id_service.dart';

// ──────────────────────────────────────────────────────────────────────
// 환경 변수 주입 (컴파일 타임 상수).
//
// 권장: 루트의 `env.json` 파일을 `--dart-define-from-file` 로 주입한다.
//   cp env.json.example env.json       # 실제 키로 편집 (gitignore 되어 있음)
//   flutter run --dart-define-from-file=env.json
//   flutter build apk --dart-define-from-file=env.json
//
// 개별 키 주입도 가능:
//   flutter run \
//     --dart-define=KAKAO_NATIVE_APP_KEY=xxx \
//     --dart-define=LINE_CHANNEL_ID=yyy
//
// 기본값은 placeholder — 실제 로그인 시 런타임 에러 발생한다.
// ──────────────────────────────────────────────────────────────────────

/// 카카오 네이티브 앱키.
const String _kakaoNativeAppKey = String.fromEnvironment(
  'KAKAO_NATIVE_APP_KEY',
  defaultValue: 'KAKAO_NATIVE_APP_KEY_HERE',
);

/// LINE 채널 ID.
const String _lineChannelId = String.fromEnvironment(
  'LINE_CHANNEL_ID',
  defaultValue: 'LINE_CHANNEL_ID_HERE',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // google_fonts 런타임 페치 비활성화.
  //
  // 기본값은 true 라서 네트워크가 없거나 느리면 첫 프레임이 지연되거나
  // 폰트 로드 실패 로그가 쏟아진다. 프로덕션은 assets 번들(아직 미포함)
  // 이거나 시스템 폰트 폴백을 우선한다.
  //   - 번들 폰트가 있으면 그것을 사용.
  //   - 없으면 시스템 폰트로 폴백 (크래시 없음, 단지 Inter 가 아닐 뿐).
  // ref. https://pub.dev/packages/google_fonts#bundling-fonts-when-releasing
  GoogleFonts.config.allowRuntimeFetching = false;

  // SDK 초기화는 프로바이더에 앞서 실행되어야 한다.
  // (auth_provider들이 ref.watch 시점에 SDK가 준비돼 있음을 가정)
  // kakao_flutter_sdk_user 2.x 부터 init 은 Future 반환.
  await KakaoSdk.init(nativeAppKey: _kakaoNativeAppKey);
  try {
    await LineSDK.instance.setup(_lineChannelId);
  } catch (e, st) {
    // 플레이스홀더 channelId 로도 앱이 뜨도록 방어.
    debugPrint('[main] LineSDK.setup 실패 (플레이스홀더일 수 있음): $e\n$st');
  }

  final container = ProviderContainer();
  // device id 를 앱 시작과 동시에 워밍 — API 클라이언트가 첫 요청 전에 해소되도록.
  // 실패해도 앱 부팅은 막지 않는다 (secure storage 권한 이슈 등).
  unawaited(container.read(deviceIdProvider.future));

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const PhotoIdApp(),
    ),
  );
}

class PhotoIdApp extends ConsumerWidget {
  const PhotoIdApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'PhotoID',
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: ThemeMode.system,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ko'),
        Locale('ja'),
        Locale('en'),
      ],
    );
  }
}
