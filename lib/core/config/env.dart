/// Production API — default for all builds (debug + release).
///
/// Override only for local backend development:
/// `flutter run --dart-define-from-file=.env.local`
const String productionApiBaseUrl = 'https://api.1stopmandi.com';

/// Compile-time override; wins over [productionApiBaseUrl] when non-empty.
const String _apiBaseUrlFromEnv = String.fromEnvironment('API_BASE_URL');

/// Base URL for the HTTP API — production unless [API_BASE_URL] is passed at build time.
String get apiBaseUrl {
  if (_apiBaseUrlFromEnv.isNotEmpty) return _apiBaseUrlFromEnv;
  return productionApiBaseUrl;
}

/// True when using the deployed API (not a local override).
bool get isProductionApi =>
    apiBaseUrl == productionApiBaseUrl ||
    apiBaseUrl.contains('api.1stopmandi.com') ||
    apiBaseUrl.contains('.ecs.') ||
    apiBaseUrl.contains('.on.aws');
