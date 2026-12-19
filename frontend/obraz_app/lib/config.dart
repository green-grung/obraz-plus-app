/// Настройки сборки. Задаются через --dart-define:
///
///   flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
class AppConfig {
  static const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000/api/v1');

  /// Токен для отладки, пока нет экранов входа.
  static const apiToken = String.fromEnvironment('API_TOKEN');
  static const appearanceAnalysisEnabled =
      bool.fromEnvironment('ENABLE_APPEARANCE_ANALYSIS', defaultValue: true);

  /// Сразу открыть главный экран без онбординга и входа
  /// (`--dart-define=SKIP_AUTH=true` или заданный API_TOKEN).
  static const _skipAuth = bool.fromEnvironment('SKIP_AUTH') || apiToken != '';
  static const _demoOnboarding = bool.fromEnvironment('DEMO_ONBOARDING');
  static bool get showDemoOnboarding => _demoOnboarding && Uri.base.queryParameters['onboarding'] == '1';
  static bool get skipAuth => _skipAuth && !showDemoOnboarding;

  /// Mock: имитировать ошибку удаления фона, чтобы посмотреть экран ошибки.
  static const mockFailBackground = bool.fromEnvironment('MOCK_FAIL_BG');
}
