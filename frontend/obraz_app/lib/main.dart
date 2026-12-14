import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'data/api_repository.dart';
import 'data/mock_repository.dart';
import 'data/repository.dart';
import 'screens/shell.dart';
import 'state/app_state.dart';
import 'theme.dart';

void main() {
  final ObrazRepository repo = AppConfig.useMock
      ? MockRepository()
      : ApiRepository(baseUrl: AppConfig.apiBaseUrl, token: AppConfig.apiToken);
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(repo)..bootstrap(),
      child: const ObrazApp(),
    ),
  );
}

class ObrazApp extends StatelessWidget {
  const ObrazApp({super.key});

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
        home: const MainShell(),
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
