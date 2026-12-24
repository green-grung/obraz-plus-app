import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'data/api_repository.dart';
import 'data/mock_repository.dart';
import 'data/onboarding_storage.dart';
import 'data/repository.dart';
import 'screens/auth_screens.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final onboardingSeen = !AppConfig.showDemoOnboarding && await OnboardingStorage.isSeen();
  final signIn = kIsWeb ? Uri.base.queryParameters['signin'] : null;
  final String? signInMessage = switch (signIn) {
    'email' => 'Войди с почтой и паролем, которые указала при регистрации.',
    'link-error' => 'Не удалось открыть ссылку из письма. Если почта уже подтверждена, войди.',
    _ => null,
  };
  final ObrazRepository repo = AppConfig.useMock
      ? MockRepository()
      : ApiRepository(baseUrl: AppConfig.apiBaseUrl, token: AppConfig.skipAuth ? AppConfig.apiToken : null);
  var openProfile = AppConfig.skipAuth;
  if (!openProfile && !AppConfig.showDemoOnboarding && repo is ApiRepository) {
    try {
      openProfile = await repo.restoreSession();
    } catch (_) {
      // The login screen remains available when the server is down.
    }
  }
  runApp(
    ChangeNotifierProvider(
      // без токена данные грузятся после входа/регистрации (AppState.login/register)
      create: (_) {
        final state = AppState(repo);
        if (openProfile) state.bootstrap();
        return state;
      },
      child: ObrazApp(onboardingSeen: onboardingSeen, openProfile: openProfile, signInMessage: signInMessage),
    ),
  );
}

class ObrazApp extends StatelessWidget {
  const ObrazApp({super.key, this.onboardingSeen = false, this.openProfile = false, this.signInMessage});

  /// Онбординг уже показывали — сразу открываем регистрацию.
  final bool onboardingSeen;
  final bool openProfile;
  final String? signInMessage;

  Widget get _home {
    if (openProfile) return const MainShell();
    if (signInMessage != null) return LoginScreen(message: signInMessage);
    return onboardingSeen ? const RegisterScreen() : const OnboardingScreen();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Образ+',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: const Locale('ru'),
        // в вебе/на десктопе ленты и PageView листаются и мышью
        scrollBehavior: const MaterialScrollBehavior().copyWith(
          dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad, PointerDeviceKind.stylus},
        ),
        builder: (context, child) => PhoneFrame(child: child!),
        home: _home,
      );
}

/// В вебе/на десктопе показывает приложение в «телефоне» 393 pt шириной.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;

  static const width = 393.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= width + 40) return child;
    return ColoredBox(
      color: const Color(0xFFE9E3D6),
      child: Center(
        child: Container(
          width: width,
          height: mq.size.height.clamp(0, 852).toDouble(),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(36),
            boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 30, offset: Offset(0, 10))],
          ),
          clipBehavior: Clip.antiAlias,
          child: MediaQuery(
            data: mq.copyWith(size: Size(width, mq.size.height.clamp(0, 852).toDouble())),
            child: child,
          ),
        ),
      ),
    );
  }
}
