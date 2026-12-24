import 'package:shared_preferences/shared_preferences.dart';

/// Локальный флаг «онбординг уже пройден» (SharedPreferences / localStorage в вебе).
class OnboardingStorage {
  static const _key = 'onboarding_seen';

  static Future<bool> isSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_key) ?? false;
    } catch (_) {
      // хранилище недоступно — просто покажем онбординг ещё раз
      return false;
    }
  }

  static Future<void> markSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, true);
    } catch (_) {}
  }
}
