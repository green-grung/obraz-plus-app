import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Цвета сняты пипеткой с макетов.
class AppColors {
  static const bg = Color(0xFFF4F0E5); // бежевый фон
  static const cream = Color(0xFFFFFCF3); // карточки
  static const creamAlt = Color(0xFFFEFAF1); // фон экранов добавления
  static const pink = Color(0xFFF8CED8);
  static const pinkSoft = Color(0xFFFCE3E7); // поле фото
  static const pinkCircle = Color(0xFFF8D5DD);
  static const pinkBlob = Color(0xFFEFBDC8);
  static const rose = Color(0xFFCF7483);
  static const wine = Color(0xFF86394B);
  static const wineBright = Color(0xFF9C4153);
  static const wineText = Color(0xFF6F2B3B);
  static const ink = Color(0xFF1F2329);
  static const text = Color(0xFF2B2A2A);
  static const muted = Color(0xFF5E5955);
  static const line = Color(0xFFE0DCD1);
  static const border = Color(0xFFE9DDD5);
  static const disabled = Color(0xFFEADDD7);
  static const successBg = Color(0xFFE2EADB);
  static const success = Color(0xFF3F5A3C);
}

class AppText {
  static TextStyle base({double size = 14, FontWeight weight = FontWeight.w400, Color color = AppColors.text, double? height}) =>
      GoogleFonts.comfortaa(fontSize: size, fontWeight: weight, color: color, height: height);

  static TextStyle script({double size = 28, Color color = AppColors.rose}) =>
      GoogleFonts.marckScript(fontSize: size, color: color);
}

ThemeData buildTheme() {
  final textTheme = GoogleFonts.comfortaaTextTheme().apply(bodyColor: AppColors.text, displayColor: AppColors.ink);
  return ThemeData(
    useMaterial3: true,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _ScreenTransition(),
      TargetPlatform.iOS: _ScreenTransition(),
      TargetPlatform.macOS: _ScreenTransition(),
      TargetPlatform.windows: _ScreenTransition(),
      TargetPlatform.linux: _ScreenTransition(),
      TargetPlatform.fuchsia: _ScreenTransition(),
    }),
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.rose,
      primary: AppColors.wine,
      secondary: AppColors.rose,
      surface: AppColors.cream,
    ),
    textTheme: textTheme,
    fontFamily: GoogleFonts.comfortaa().fontFamily,
    splashFactory: InkSparkle.splashFactory,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.rose,
      selectionColor: AppColors.pink,
      selectionHandleColor: AppColors.rose,
    ),
  );
}

class _ScreenTransition extends PageTransitionsBuilder {
  const _ScreenTransition();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 260);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
      child: child,
    );
  }
}
