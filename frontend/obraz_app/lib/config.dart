/// Настройки сборки. Задаются через --dart-define:
///
///   flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
class AppConfig {
  static const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000/api/v1');

  /// Токен для отладки, пока нет экранов входа.
  static const apiToken = String.fromEnvironment('API_TOKEN');

  /// Сразу открыть главный экран без онбординга и входа
  /// (`--dart-define=SKIP_AUTH=true` или заданный API_TOKEN).
  static const skipAuth = bool.fromEnvironment('SKIP_AUTH') || apiToken != '';

  /// Mock: имитировать ошибку удаления фона, чтобы посмотреть экран ошибки.
  static const mockFailBackground = bool.fromEnvironment('MOCK_FAIL_BG');
}
